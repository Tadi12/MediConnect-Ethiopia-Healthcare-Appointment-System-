import crypto from 'node:crypto';
import {
  AppointmentRepository,
  AppointmentStatus,
  VisitType,
} from '../repositories/appointment.repository';
import { hashSha256 } from '../utils/crypto';
import { DoctorRepository } from '../repositories/doctor.repository';
import { DependentRepository } from '../repositories/dependent.repository';
import {
  WAITLIST_OFFER_TTL_MINUTES,
  WaitlistOffer,
  WaitlistRepository,
} from '../repositories/waitlist.repository';
import { AppError } from './auth.service';
import { NotificationService } from './notification.service';
import type { PaymentRepository } from './payment.service';

/** Default look-back window for the no-show cooldown when a facility sets
 * a threshold without an explicit window (30 days). */
export const DEFAULT_NO_SHOW_COOLDOWN_WINDOW_HOURS = 720;

export class AppointmentService {
  constructor(
    private readonly repo: AppointmentRepository,
    private readonly notificationService?: NotificationService,
    private readonly doctorRepo?: DoctorRepository,
    private readonly paymentRepo?: PaymentRepository,
    private readonly waitlistRepo?: WaitlistRepository,
    private readonly waitlistOfferTtlMinutes: number = WAITLIST_OFFER_TTL_MINUTES,
    private readonly dependentRepo?: DependentRepository
  ) {}

  private async notifySafely(input: {
    userId: string;
    titleEn: string;
    titleAm: string;
    bodyEn: string;
    bodyAm: string;
    doctorPreference?: 'appointmentRequests' | 'patientCheckinAlerts';
  }) {
    if (!this.notificationService) return;
    try {
      if (input.doctorPreference && this.doctorRepo?.getDoctorNotificationPreferences) {
        const preferences = await this.doctorRepo.getDoctorNotificationPreferences(input.userId);
        if (!preferences[input.doctorPreference]) return;
      }
      await this.notificationService.dispatch({
        recipientUserId: input.userId,
        titleEn: input.titleEn,
        titleAm: input.titleAm,
        bodyEn: input.bodyEn,
        bodyAm: input.bodyAm,
      });
    } catch {
      // Notification failures should not block core transactional booking state
    }
  }

  async bookAppointment(input: {
    userId: string;
    doctorId: string;
    facilityId: string;
    slotId: string;
    idempotencyKey: string;
    visitType: VisitType;
    reasonForVisit?: string;
    dependentId?: string;
  }) {
    const patientId =
      (await this.repo.findPatientIdByUserId(input.userId)) ?? input.userId;

    let dependentName: string | null = null;
    let dependentRelationship: string | null = null;
    if (input.dependentId) {
      if (!this.dependentRepo) {
        throw new AppError(
          501,
          'Dependents are not configured',
          'DEPENDENTS_NOT_CONFIGURED'
        );
      }
      const dep = await this.dependentRepo.findByIdForPatient(
        input.dependentId,
        patientId
      );
      if (!dep) {
        throw new AppError(404, 'Dependent not found', 'DEPENDENT_NOT_FOUND');
      }
      dependentName = dep.fullName;
      dependentRelationship = dep.relationship;
    }

    // OQ-03: repeat no-shows can trigger a temporary booking cooldown at
    // this facility (opt-in via noShowCooldownThreshold; NULL disables).
    const noShowPolicy = await this.repo.getFacilityNoShowPolicy(
      input.facilityId
    );
    if (noShowPolicy.threshold != null) {
      const windowHours =
        noShowPolicy.windowHours ??
        DEFAULT_NO_SHOW_COOLDOWN_WINDOW_HOURS;
      const cooldownUntil = await this.repo.findNoShowCooldownUntil({
        patientId,
        facilityId: input.facilityId,
        windowHours,
        threshold: noShowPolicy.threshold,
      });
      if (cooldownUntil) {
        throw new AppError(
          403,
          `Booking is temporarily restricted due to missed appointments. You can book again after ${cooldownUntil.toISOString()}`,
          'NO_SHOW_COOLDOWN'
        );
      }
    }

    let result: { appointment: Awaited<ReturnType<AppointmentRepository['bookAtomically']>>['appointment']; deduplicated: boolean };
    try {
      result = await this.repo.bookAtomically(
        {
          patientId,
          doctorId: input.doctorId,
          facilityId: input.facilityId,
          slotId: input.slotId,
          idempotencyKey: input.idempotencyKey,
          visitType: input.visitType,
          reasonForVisit: input.reasonForVisit,
          dependentId: input.dependentId ?? null,
        },
        () => {
          const referenceCode = `MC-${crypto
            .randomBytes(4)
            .toString('hex')
            .toUpperCase()}`;
          return {
            status: 'Pending',
            slotStatus: 'RESERVED',
            referenceCode,
            qrTokenHash: null,
          };
        }
      );
    } catch (err) {
      if (err instanceof Error) {
        if (err.message === 'SLOT_NOT_FOUND') {
          throw new AppError(404, 'Appointment slot not found', 'SLOT_NOT_FOUND');
        }
        if (err.message === 'DOCTOR_FACILITY_MISMATCH') {
          throw new AppError(
            400,
            'Selected doctor does not belong to the selected facility',
            'DOCTOR_FACILITY_MISMATCH'
          );
        }
        if (err.message === 'SLOT_UNAVAILABLE') {
          throw new AppError(
            409,
            'Selected time slot is no longer available',
            'SLOT_CONFLICT'
          );
        }
        if (err.message === 'SLOT_IN_PAST') {
          throw new AppError(400, 'Cannot book a slot in the past', 'PAST_SLOT');
        }
        if (err.message === 'DEPARTMENT_INACTIVE') {
          throw new AppError(409, 'This department is not currently accepting appointments', 'DEPARTMENT_UNAVAILABLE');
        }
      }
      throw err;
    }

    if (!result.deduplicated && this.repo.findDoctorUserIdByDoctorId) {
      const doctorUserId = await this.repo.findDoctorUserIdByDoctorId(
        input.doctorId
      );
      if (doctorUserId) {
        await this.notifySafely({
          userId: doctorUserId,
          titleEn: 'New appointment request',
          titleAm: 'አዲስ የቀጠሮ ጥያቄ',
          bodyEn: `Appointment ${result.appointment.referenceCode} is awaiting your approval.`,
          doctorPreference: 'appointmentRequests',
          bodyAm: `ቀጠሮ ${result.appointment.referenceCode} የእርስዎን ማረጋገጫ እየጠበቀ ነው።`,
        });
      }
    }
    if (this.paymentRepo) {
      const requirement = await this.paymentRepo.getDepositRequirement({
        facilityId: result.appointment.facilityId,
        doctorId: result.appointment.doctorId,
      });
      result.appointment.depositRequired = requirement.depositRequired;
      result.appointment.depositAmountEtb = requirement.amountEtb;
      result.appointment.depositPaid = await this.paymentRepo.hasSucceededPayment(
        result.appointment.appointmentId
      );
    }
    if (dependentName) {
      result.appointment.dependentName = dependentName;
      result.appointment.dependentRelationship = dependentRelationship;
    }
    return result;
  }

  async listMy(input: {
    userId: string;
    role: 'PATIENT' | 'DOCTOR';
    status?: AppointmentStatus;
    page: number;
    limit: number;
  }) {
    return this.repo.listMyAppointments(input);
  }

  async getQueueStatus(input: { appointmentId: string; userId: string }) {
    const appt = await this.repo.findById(input.appointmentId);
    if (!appt) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }
    const patientId =
      (await this.repo.findPatientIdByUserId(input.userId)) ?? input.userId;
    if (appt.patientId !== patientId) {
      throw new AppError(
        403,
        'You can only view queue status for your own appointment',
        'FORBIDDEN'
      );
    }
    if (this.repo.getQueueStatus) {
      const status = await this.repo.getQueueStatus(input.appointmentId);
      if (status) return status;
    }
    const active = appt.status === 'Checked-In' || appt.status === 'Confirmed';
    return {
      appointmentId: appt.appointmentId,
      status: appt.status,
      queuePosition: active ? 1 : null,
      checkedInAhead: 0,
      avgConsultationMinutes: 20,
      estimatedWaitMinutes: 0,
      checkedInAt: appt.checkedInAt ?? null,
    };
  }

  async listPendingRescheduleRequestsForDoctor(doctorUserId: string) {
    return this.repo.listPendingRescheduleRequestsForDoctor(doctorUserId);
  }

  async listStaffQueue(input: {
    userId: string;
    role: 'DOCTOR' | 'FACILITY_ADMIN';
  }) {
    if (!this.repo.listStaffQueue) return [];
    return this.repo.listStaffQueue(input);
  }

  async listDoctorQueue(input: {
    userId: string;
    status?: AppointmentStatus;
    date?: string;
    visitType?: VisitType;
    q?: string;
  }) {
    if (this.repo.expirePendingNow) {
      await this.repo.expirePendingNow();
    }
    if (!this.repo.listDoctorQueue) return [];
    return this.repo.listDoctorQueue(input);
  }

  async listFacilityMonitor(input: {
    adminUserId: string;
    doctorId?: string;
    departmentId?: string;
    date?: string;
    status?: AppointmentStatus;
    q?: string;
  }) {
    if (this.repo.expirePendingNow) {
      await this.repo.expirePendingNow();
    }
    if (!this.repo.listFacilityMonitor) {
      return { counts: {}, items: [] };
    }
    return this.repo.listFacilityMonitor(input);
  }

  async updateStatus(input: {
    appointmentId: string;
    nextStatus: 'Confirmed' | 'Rejected' | 'Completed' | 'Missed';
    rejectionReason?: string;
    consultationSummary?: string;
    followUpRecommendation?: 'NONE' | '2_WEEKS' | '1_MONTH';
    actorUserId: string;
  }) {
    if (input.nextStatus === 'Completed' && !input.consultationSummary?.trim()) {
      throw new AppError(
        400,
        'Consultation summary is required to complete an appointment',
        'CONSULTATION_SUMMARY_REQUIRED'
      );
    }
    if (
      input.nextStatus !== 'Completed' &&
      (input.consultationSummary !== undefined ||
        input.followUpRecommendation !== undefined)
    ) {
      throw new AppError(
        400,
        'Consultation details can only be saved when completing an appointment',
        'INVALID_CONSULTATION_UPDATE'
      );
    }

    const existing = await this.repo.findById(input.appointmentId);
    if (!existing) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }

    if (this.repo.findDoctorUserIdByDoctorId) {
      const assignedDoctorUserId = await this.repo.findDoctorUserIdByDoctorId(
        existing.doctorId
      );
      if (assignedDoctorUserId && assignedDoctorUserId !== input.actorUserId) {
        throw new AppError(
          403,
          'You can only manage appointments assigned to you',
          'FORBIDDEN_APPOINTMENT'
        );
      }
    }

    if (input.nextStatus === 'Rejected' && !input.rejectionReason?.trim()) {
      throw new AppError(
        400,
        'Rejection reason is required when rejecting an appointment',
        'REJECTION_REASON_REQUIRED'
      );
    }

    const validTransitions: Record<string, AppointmentStatus[]> = {
      Pending: ['Confirmed', 'Rejected'],
      Approved: ['Confirmed', 'Rejected'],
      Confirmed: ['Missed'],
      'Checked-In': ['Completed', 'Missed'],
    };

    const allowed = validTransitions[existing.status] ?? [];
    if (!allowed.includes(input.nextStatus)) {
      throw new AppError(
        400,
        `Cannot transition appointment from ${existing.status} to ${input.nextStatus}`,
        'INVALID_STATE_TRANSITION'
      );
    }

    if (
      input.nextStatus === 'Confirmed' &&
      this.paymentRepo
    ) {
      const requirement = await this.paymentRepo.getDepositRequirement({
        facilityId: existing.facilityId,
        doctorId: existing.doctorId,
      });
      if (requirement.depositRequired && requirement.amountEtb > 0) {
        const paid = await this.paymentRepo.hasSucceededPayment(
          existing.appointmentId
        );
        if (!paid) {
          throw new AppError(
            409,
            'Consultation deposit must be paid before this appointment can be confirmed',
            'PAYMENT_REQUIRED'
          );
        }
      }
    }

    const qrTokenHash =
      input.nextStatus === 'Confirmed'
        ? hashSha256(`${existing.referenceCode}:${existing.slotId}`)
        : null;
    const updated = await this.repo.updateStatus({
      appointmentId: input.appointmentId,
      status: input.nextStatus,
      rejectionReason: input.rejectionReason,
      releaseSlot: input.nextStatus === 'Rejected',
      qrTokenHash,
      consultationSummary: input.consultationSummary,
      followUpRecommendation: input.followUpRecommendation,
      actorUserId: input.actorUserId,
    });

    if (updated && this.repo.findPatientUserIdByPatientId) {
      const patientUserId = await this.repo.findPatientUserIdByPatientId(
        existing.patientId
      );
      if (patientUserId) {
        if (input.nextStatus === 'Confirmed') {
          await this.notifySafely({
            userId: patientUserId,
            titleEn: 'Appointment confirmed',
            titleAm: 'ቀጠሮ ተረጋግጧል',
            bodyEn: `Your appointment ${existing.referenceCode} is confirmed. Your QR ticket is ready.`,
            bodyAm: `ቀጠሮዎ ${existing.referenceCode} ተረጋግጧል። የQR ቲኬትዎ ዝግጁ ነው።`,
          });
        } else if (input.nextStatus === 'Rejected') {
          await this.notifySafely({
            userId: patientUserId,
            titleEn: 'Appointment declined',
            titleAm: 'ቀጠሮ አልተቀበለም',
            bodyEn: `Appointment ${existing.referenceCode} was declined: ${input.rejectionReason ?? ''}`,
            bodyAm: `ቀጠሮ ${existing.referenceCode} ተቀባይነት አላገኘም: ${input.rejectionReason ?? ''}`,
          });
        }
      }
    }
    return updated;
  }

  async cancelAppointment(appointmentId: string, actorUserId: string) {
    const existing = await this.repo.findById(appointmentId);
    if (!existing) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }

    const actorPatientId =
      (await this.repo.findPatientIdByUserId(actorUserId)) ?? actorUserId;
    if (
      existing.patientId !== actorPatientId &&
      existing.patientId !== actorUserId
    ) {
      throw new AppError(
        403,
        'You can only cancel your own appointments',
        'FORBIDDEN_APPOINTMENT'
      );
    }

    if (!['Pending', 'Approved', 'Confirmed'].includes(existing.status)) {
      throw new AppError(
        400,
        `Cannot cancel an appointment in ${existing.status} status`,
        'INVALID_STATE_TRANSITION'
      );
    }

    const cancelWindowHours = await this.repo.getFacilityCancelWindowHours(
      existing.facilityId
    );
    const slotStartMs = new Date(
      `${existing.appointmentDate}T${existing.startTime}:00+03:00`
    ).getTime();

    if (slotStartMs - Date.now() < cancelWindowHours * 3600_000) {
      throw new AppError(
        400,
        `Cancellation must be requested at least ${cancelWindowHours} hours before the appointment`,
        'CANCEL_WINDOW_PASSED'
      );
    }

    // A cancelled Confirmed slot is offered to the next waitlisted patient
    // for this doctor instead of going straight back on open sale. The
    // repository performs cancel + offer in one transaction and keeps the
    // slot BOOKED (held) while the offer is live.
    if (existing.status === 'Confirmed' && this.waitlistRepo) {
      try {
        const { appointment, offer } =
          await this.waitlistRepo.cancelConfirmedAndOfferNext({
            appointmentId,
            actorUserId,
            offerTtlMinutes: this.waitlistOfferTtlMinutes,
          });
        if (offer) {
          await this.notifyWaitlistOffer(offer);
        }
        return appointment;
      } catch (err) {
        if (
          !(err instanceof Error) ||
          err.message !== 'WAITLIST_REQUIRES_CONFIRMED'
        ) {
          throw err;
        }
        // Status changed under us; fall through to the plain cancellation.
      }
    }

    return this.repo.updateStatus({
      appointmentId,
      status: 'Cancelled',
      releaseSlot: true,
      qrTokenHash: null,
      actorUserId,
    });
  }

  private requireWaitlistRepo(): WaitlistRepository {
    if (!this.waitlistRepo) {
      throw new AppError(501, 'Waitlist is not configured', 'WAITLIST_NOT_CONFIGURED');
    }
    return this.waitlistRepo;
  }

  private async resolvePatientId(userId: string): Promise<string> {
    return (await this.repo.findPatientIdByUserId(userId)) ?? userId;
  }

  private formatSlotEat(slotStartUtc: Date): string {
    const eat = new Date(slotStartUtc.getTime() + 3 * 3600_000);
    const month = eat.toLocaleString('en-US', { month: 'short', timeZone: 'UTC' });
    const hour = eat.getUTCHours();
    const suffix = hour >= 12 ? 'PM' : 'AM';
    const shown = hour % 12 === 0 ? 12 : hour % 12;
    const minutes = String(eat.getUTCMinutes()).padStart(2, '0');
    return `${month} ${eat.getUTCDate()}, ${shown}:${minutes} ${suffix}`;
  }

  private async notifyWaitlistOffer(offer: WaitlistOffer): Promise<void> {
    const when = this.formatSlotEat(offer.slotStartUtc);
    const doctor = offer.doctorName ?? 'your doctor';
    const facility = offer.facilityName ?? 'the facility';
    const minutes = Math.max(
      1,
      Math.round((offer.expiresAt.getTime() - Date.now()) / 60_000)
    );
    await this.notifySafely({
      userId: offer.patientUserId,
      titleEn: 'Appointment slot available',
      titleAm: 'የቀጠሮ ቦታ አለ',
      bodyEn: `Good news: a slot with ${doctor} at ${facility} opened on ${when} EAT. Reply within ${minutes} minutes to book it from your waitlist.`,
      bodyAm: `ደስታ ዜና፦ ከ${doctor} ጋር በ${facility} ${when} EAT ላይ የቀጠሮ ቦታ ተፈትቷል። ቦታውን ለመያዝ ከ${minutes} ደቂቃ ውስጥ ከwaitlist ይመልሱ።`,
    });
  }

  private async loadOwnedWaitlistEntry(input: {
    waitlistId: string;
    userId: string;
  }) {
    const waitlistRepo = this.requireWaitlistRepo();
    const detail = await waitlistRepo.getById(input.waitlistId);
    if (!detail) {
      throw new AppError(404, 'Waitlist entry not found', 'WAITLIST_NOT_FOUND');
    }
    const patientId = await this.resolvePatientId(input.userId);
    if (detail.patientId !== patientId && detail.patientId !== input.userId) {
      throw new AppError(
        403,
        'This waitlist entry belongs to another patient',
        'WAITLIST_FORBIDDEN'
      );
    }
    return { detail, patientId };
  }

  async joinWaitlist(input: {
    userId: string;
    doctorId: string;
    facilityId: string;
    visitType?: VisitType;
    reasonForVisit?: string;
  }) {
    const waitlistRepo = this.requireWaitlistRepo();
    const patientId = await this.resolvePatientId(input.userId);

    const existing = await waitlistRepo.findActiveByPatientAndDoctor(
      patientId,
      input.doctorId
    );
    if (existing) return existing;

    try {
      const entry = await waitlistRepo.join({
        patientId,
        doctorId: input.doctorId,
        facilityId: input.facilityId,
        visitType: input.visitType ?? 'INITIAL',
        reasonForVisit: input.reasonForVisit ?? null,
      });
      return entry;
    } catch (err) {
      if (err instanceof Error && err.message === 'DOCTOR_NOT_FOUND') {
        throw new AppError(404, 'Doctor not found', 'DOCTOR_NOT_FOUND');
      }
      if ((err as { code?: unknown } | null)?.code === '23505') {
        const raced = await waitlistRepo.findActiveByPatientAndDoctor(
          patientId,
          input.doctorId
        );
        if (raced) return raced;
      }
      throw err;
    }
  }

  async listMyWaitlist(userId: string) {
    const waitlistRepo = this.requireWaitlistRepo();
    const patientId = await this.resolvePatientId(userId);
    return waitlistRepo.listByPatient(patientId);
  }

  async acceptWaitlistOffer(input: { waitlistId: string; userId: string }) {
    const waitlistRepo = this.requireWaitlistRepo();
    const { detail, patientId } = await this.loadOwnedWaitlistEntry(input);
    if (detail.status !== 'Offered') {
      throw new AppError(
        409,
        'This waitlist offer is no longer active',
        'WAITLIST_OFFER_NOT_ACTIVE'
      );
    }

    // Same no-show cooldown gate as a direct booking (OQ-03).
    const noShowPolicy = await this.repo.getFacilityNoShowPolicy(
      detail.facilityId
    );
    if (noShowPolicy.threshold != null) {
      const windowHours =
        noShowPolicy.windowHours ?? DEFAULT_NO_SHOW_COOLDOWN_WINDOW_HOURS;
      const cooldownUntil = await this.repo.findNoShowCooldownUntil({
        patientId,
        facilityId: detail.facilityId,
        windowHours,
        threshold: noShowPolicy.threshold,
      });
      if (cooldownUntil) {
        throw new AppError(
          403,
          `Booking is temporarily restricted due to missed appointments. You can book again after ${cooldownUntil.toISOString()}`,
          'NO_SHOW_COOLDOWN'
        );
      }
    }

    let result: Awaited<ReturnType<WaitlistRepository['acceptOffer']>>;
    try {
      result = await waitlistRepo.acceptOffer({
        waitlistId: input.waitlistId,
        patientId,
        actorUserId: input.userId,
        referenceCode: `MC-${crypto
          .randomBytes(4)
          .toString('hex')
          .toUpperCase()}`,
        idempotencyKey: crypto.randomUUID(),
      });
    } catch (err) {
      const message = err instanceof Error ? err.message : '';
      const code = (err as { code?: unknown } | null)?.code;
      if (message === 'WAITLIST_OFFER_EXPIRED') {
        const transition = await waitlistRepo.expireOfferAndOfferNext({
          waitlistId: input.waitlistId,
          offerTtlMinutes: this.waitlistOfferTtlMinutes,
        });
        if (transition?.nextOffer) {
          await this.notifyWaitlistOffer(transition.nextOffer);
        }
        throw new AppError(
          409,
          'This waitlist offer has expired',
          'WAITLIST_OFFER_EXPIRED'
        );
      }
      if (message === 'WAITLIST_OFFER_NOT_ACTIVE') {
        throw new AppError(
          409,
          'This waitlist offer is no longer active',
          'WAITLIST_OFFER_NOT_ACTIVE'
        );
      }
      if (message === 'SLOT_UNAVAILABLE' || code === '23505') {
        throw new AppError(
          409,
          'This slot is no longer available',
          'SLOT_UNAVAILABLE'
        );
      }
      if (message === 'DOCTOR_INACTIVE' || message === 'DEPARTMENT_INACTIVE') {
        throw new AppError(
          409,
          'This doctor is not currently accepting appointments',
          'DOCTOR_UNAVAILABLE'
        );
      }
      throw err;
    }

    const appointment = result.appointment;
    await this.notifySafely({
      userId: input.userId,
      titleEn: 'Appointment requested',
      titleAm: 'የቀጠሮ ጥያቄ ተቀብሏል',
      bodyEn: `Your waitlist appointment request (${appointment.referenceCode}) for ${appointment.appointmentDate} at ${appointment.startTime} has been received and is awaiting confirmation.`,
      bodyAm: `የwaitlist የቀጠሮ ጥያቄዎ (${appointment.referenceCode}) ለ${appointment.appointmentDate} ${appointment.startTime} ተቀብሏል እና ለማረጋገጥ በመጠባበቅ ላይ ነው።`,
    });

    const doctorUserId = await this.repo.findDoctorUserIdByDoctorId?.(
      appointment.doctorId
    );
    if (doctorUserId) {
      await this.notifySafely({
        userId: doctorUserId,
        titleEn: 'Appointment request received',
        titleAm: 'አዲስ የቀጠሮ ጥያቄ',
        bodyEn: `A waitlisted patient accepted the ${appointment.appointmentDate} ${appointment.startTime} slot. Appointment ${appointment.referenceCode} is awaiting your confirmation.`,
        bodyAm: `በwaitlist ላይ የነበረ ታካሚ የ${appointment.appointmentDate} ${appointment.startTime} ቦታን ተቀብሏል። ቀጠሮ ${appointment.referenceCode} ለማረጋገጥዎ በመጠባበቅ ላይ ነው።`,
        doctorPreference: 'appointmentRequests',
      });
    }

    return { entry: result.entry, appointment };
  }

  async declineWaitlistOffer(input: { waitlistId: string; userId: string }) {
    const waitlistRepo = this.requireWaitlistRepo();
    const { detail, patientId } = await this.loadOwnedWaitlistEntry(input);
    if (detail.status !== 'Offered') {
      throw new AppError(
        409,
        'This waitlist offer is no longer active',
        'WAITLIST_OFFER_NOT_ACTIVE'
      );
    }
    let result: Awaited<ReturnType<WaitlistRepository['declineOffer']>>;
    try {
      result = await waitlistRepo.declineOffer({
        waitlistId: input.waitlistId,
        patientId,
        actorUserId: input.userId,
        offerTtlMinutes: this.waitlistOfferTtlMinutes,
      });
    } catch (err) {
      if (err instanceof Error && err.message === 'WAITLIST_OFFER_NOT_ACTIVE') {
        throw new AppError(
          409,
          'This waitlist offer is no longer active',
          'WAITLIST_OFFER_NOT_ACTIVE'
        );
      }
      throw err;
    }
    if (result.nextOffer) {
      await this.notifyWaitlistOffer(result.nextOffer);
    }
    return result.entry;
  }

  async leaveWaitlist(input: { waitlistId: string; userId: string }) {
    const waitlistRepo = this.requireWaitlistRepo();
    const { detail, patientId } = await this.loadOwnedWaitlistEntry(input);
    if (detail.status !== 'Waiting' && detail.status !== 'Offered') {
      throw new AppError(
        409,
        'This waitlist entry is no longer active',
        'WAITLIST_NOT_ACTIVE'
      );
    }
    let result: Awaited<ReturnType<WaitlistRepository['leaveWaitlist']>>;
    try {
      result = await waitlistRepo.leaveWaitlist({
        waitlistId: input.waitlistId,
        patientId,
        actorUserId: input.userId,
        offerTtlMinutes: this.waitlistOfferTtlMinutes,
      });
    } catch (err) {
      if (err instanceof Error && err.message === 'WAITLIST_NOT_ACTIVE') {
        throw new AppError(
          409,
          'This waitlist entry is no longer active',
          'WAITLIST_NOT_ACTIVE'
        );
      }
      throw err;
    }
    if (result.nextOffer) {
      await this.notifyWaitlistOffer(result.nextOffer);
    }
    return result.entry;
  }

  async requestReschedule(
    appointmentId: string,
    newSlotId: string,
    patientUserId: string
  ) {
    const existing = await this.repo.findById(appointmentId);
    if (!existing) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }
    const actorPatientId =
      (await this.repo.findPatientIdByUserId(patientUserId)) ?? patientUserId;
    if (
      existing.patientId !== actorPatientId &&
      existing.patientId !== patientUserId
    ) {
      throw new AppError(
        403,
        'You can only reschedule your own appointments',
        'FORBIDDEN_APPOINTMENT'
      );
    }
    if (existing.status !== 'Confirmed') {
      throw new AppError(
        400,
        'Only Confirmed appointments can be rescheduled',
        'INVALID_STATE_TRANSITION'
      );
    }

    const cancelWindowHours = await this.repo.getFacilityCancelWindowHours(
      existing.facilityId
    );
    const slotStartMs = new Date(
      `${existing.appointmentDate}T${existing.startTime}:00+03:00`
    ).getTime();

    if (slotStartMs - Date.now() < cancelWindowHours * 3600_000) {
      throw new AppError(
        400,
        `Rescheduling must be requested at least ${cancelWindowHours} hours before the appointment`,
        'RESCHEDULE_WINDOW_PASSED'
      );
    }

    let request;
    try {
      request = await this.repo.createRescheduleRequest({
        appointmentId,
        oldSlotId: existing.slotId,
        newSlotId,
      });
    } catch (err) {
      if (err instanceof Error && (err as any).code === '23505') {
        throw new AppError(
          409,
          'A reschedule request is already pending for this appointment',
          'RESCHEDULE_REQUEST_EXISTS'
        );
      }
      throw err;
    }

    if (this.repo.findDoctorUserIdByDoctorId) {
      const doctorUserId = await this.repo.findDoctorUserIdByDoctorId(
        existing.doctorId
      );
      if (doctorUserId) {
        await this.notifySafely({
          userId: doctorUserId,
          titleEn: 'Reschedule request received',
          titleAm: 'የቀጠሮ ቀይር ጥያቄ',
          bodyEn: `Appointment ${existing.referenceCode} has a reschedule request to a new time slot.`,
          bodyAm: `ቀጠሮ ${existing.referenceCode} ን ወደ አዲስ የቀጠሮ ሰዓት ለመቀይር ጥያቄ ተቀበል።`,
          doctorPreference: 'appointmentRequests',
        });
      }
    }

    return request;
  }

  async approveRescheduleRequest(
    requestId: string,
    doctorUserId: string
  ) {
    const request = await this.repo.getRescheduleRequest(requestId);
    if (!request) {
      throw new AppError(404, 'Reschedule request not found', 'RESCHEDULE_REQUEST_NOT_FOUND');
    }
    if (request.status !== 'Pending') {
      throw new AppError(
        400,
        `Reschedule request is already ${request.status}`,
        'RESCHEDULE_REQUEST_ALREADY_RESPONDED'
      );
    }

    const existing = await this.repo.findById(request.appointmentId);
    if (!existing) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }
    const assignedDoctorUserId = await this.repo.findDoctorUserIdByDoctorId?.(
      existing.doctorId
    );
    if (!assignedDoctorUserId || assignedDoctorUserId !== doctorUserId) {
      throw new AppError(
        403,
        'You can only manage appointments assigned to you',
        'FORBIDDEN_APPOINTMENT'
      );
    }

    const updated = await this.repo.rescheduleAtomically({
      appointmentId: existing.appointmentId,
      newSlotId: request.newSlotId,
      newReferenceQrHash: hashSha256(`${existing.referenceCode}:${request.newSlotId}`),
      actorUserId: doctorUserId,
    });

    await this.repo.approveRescheduleRequest(requestId, doctorUserId);

    if (this.repo.findPatientUserIdByPatientId) {
      const patientUserId = await this.repo.findPatientUserIdByPatientId(
        existing.patientId
      );
      if (patientUserId) {
        await this.notifySafely({
          userId: patientUserId,
          titleEn: 'Reschedule approved',
          titleAm: 'የቀጠሮ ቀይር ተረጋግጧል',
          bodyEn: `Your reschedule request for appointment ${existing.referenceCode} was approved. New time: ${updated.appointmentDate} ${updated.startTime}.`,
          bodyAm: `የቀጠሮ ${existing.referenceCode} የቀይር ጥያቄው ተረጋግጧል። አዲስ ሰዓት: ${updated.appointmentDate} ${updated.startTime}.`,
        });
      }
    }

    return { appointment: updated, request };
  }

  async rejectRescheduleRequest(
    requestId: string,
    doctorUserId: string,
    rejectionReason: string | null
  ) {
    const request = await this.repo.getRescheduleRequest(requestId);
    if (!request) {
      throw new AppError(404, 'Reschedule request not found', 'RESCHEDULE_REQUEST_NOT_FOUND');
    }
    if (request.status !== 'Pending') {
      throw new AppError(
        400,
        `Reschedule request is already ${request.status}`,
        'RESCHEDULE_REQUEST_ALREADY_RESPONDED'
      );
    }

    const existing = await this.repo.findById(request.appointmentId);
    if (!existing) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }
    const assignedDoctorUserId = await this.repo.findDoctorUserIdByDoctorId?.(
      existing.doctorId
    );
    if (!assignedDoctorUserId || assignedDoctorUserId !== doctorUserId) {
      throw new AppError(
        403,
        'You can only manage appointments assigned to you',
        'FORBIDDEN_APPOINTMENT'
      );
    }

    if (!rejectionReason?.trim()) {
      throw new AppError(
        400,
        'Rejection reason is required when rejecting a reschedule request',
        'REJECTION_REASON_REQUIRED'
      );
    }

    await this.repo.rejectRescheduleRequest(requestId, doctorUserId, rejectionReason.trim());

    if (this.repo.findPatientUserIdByPatientId) {
      const patientUserId = await this.repo.findPatientUserIdByPatientId(
        existing.patientId
      );
      if (patientUserId) {
        await this.notifySafely({
          userId: patientUserId,
          titleEn: 'Reschedule declined',
          titleAm: 'የቀጠሮ ቀይር ተቀባይነት',
          bodyEn: `Your reschedule request for appointment ${existing.referenceCode} was declined: ${rejectionReason}`,
          bodyAm: `የቀጠሮ ${existing.referenceCode} የቀይር ጥያቄው ተቀባይነት አላገኘም: ${rejectionReason}`,
        });
      }
    }

    return { appointment: existing, request: await this.repo.getRescheduleRequest(requestId) };
  }

  async submitReview(input: {
    appointmentId: string;
    userId: string;
    rating: number;
    comment?: string;
  }) {
    const existing = await this.repo.findById(input.appointmentId);
    if (!existing) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }
    if (existing.status !== 'Completed') {
      throw new AppError(
        400,
        'Reviews can only be submitted for Completed appointments',
        'REVIEW_NOT_ALLOWED'
      );
    }

    const patientId =
      (await this.repo.findPatientIdByUserId(input.userId)) ?? input.userId;
    return this.repo.createReview({
      appointmentId: existing.appointmentId,
      patientId,
      facilityId: existing.facilityId,
      doctorId: existing.doctorId,
      rating: input.rating,
      comment: input.comment,
    });
  }
}
