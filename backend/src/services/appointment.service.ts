import crypto from 'node:crypto';
import {
  AppointmentRecord,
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
    consultationMode?: 'IN_PERSON' | 'VIDEO';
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
          consultationMode: input.consultationMode ?? 'IN_PERSON',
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

    if (!result.deduplicated) {
      const receptionistUserIds = this.repo.findFacilityReceptionistUserIds
        ? await this.repo.findFacilityReceptionistUserIds(input.facilityId)
        : [];
      for (const receptionistUserId of receptionistUserIds) {
        await this.notifySafely({
          userId: receptionistUserId,
          titleEn: 'New appointment request',
          titleAm: 'አዲስ የቀጠሮ ጥያቄ',
          bodyEn: `Appointment ${result.appointment.referenceCode} is awaiting reception review.`,
          bodyAm: `ቀጠሮ ${result.appointment.referenceCode} የመቀበያ ክፍል ግምገማ እየጠበቀ ነው።`,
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

  async listPendingReceptionAppointments(staffFacilityId: string) {
    if (!this.repo.listReceptionAppointments) return [];
    const result = await this.repo.listReceptionAppointments({
      facilityId: staffFacilityId,
      status: 'Pending',
      page: 1,
      limit: 100,
    });
    return result.items;
  }

  async listReceptionAppointments(input: {
    staffFacilityId: string;
    status?: AppointmentStatus;
    date?: string;
    q?: string;
    page?: number;
    limit?: number;
  }) {
    if (!this.repo.listReceptionAppointments) {
      return { page: input.page ?? 1, limit: input.limit ?? 20, total: 0, items: [] };
    }
    const page = input.page ?? 1;
    const limit = input.limit ?? 20;
    const result = await this.repo.listReceptionAppointments({
      facilityId: input.staffFacilityId,
      status: input.status,
      date: input.date,
      q: input.q,
      page,
      limit,
    });
    return { page, limit, total: result.total, items: result.items };
  }

  async getReceptionAppointment(appointmentId: string, staffFacilityId: string) {
    const existing = await this.repo.findById(appointmentId);
    if (!existing) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }
    if (existing.facilityId !== staffFacilityId) {
      throw new AppError(
        403,
        'You can only access appointments for your assigned facility',
        'FORBIDDEN_FACILITY'
      );
    }
    return existing;
  }

  async approveAppointment(input: {
    appointmentId: string;
    staffUserId: string;
    staffFacilityId: string;
  }) {
    const existing = await this.getReceptionAppointment(
      input.appointmentId,
      input.staffFacilityId
    );
    if (existing.status !== 'Pending') {
      throw new AppError(
        400,
        `Cannot approve an appointment in ${existing.status} status`,
        'INVALID_STATE_TRANSITION'
      );
    }

    // If the facility does not require a consultation deposit (or the doctor
    // has no fee), approval confirms the appointment directly so it can be
    // checked in without a payment that would be rejected as unnecessary.
    let prepaymentRequired = true;
    if (this.paymentRepo) {
      const requirement = await this.paymentRepo.getDepositRequirement({
        facilityId: existing.facilityId,
        doctorId: existing.doctorId,
      });
      prepaymentRequired =
        requirement.depositRequired && requirement.amountEtb > 0;
    }
    const nextStatus = prepaymentRequired ? 'Approved' : 'Confirmed';

    const updated = await this.repo.updateStatus({
      appointmentId: input.appointmentId,
      status: nextStatus,
      releaseSlot: false,
      actorUserId: input.staffUserId,
    });

    if (updated && this.repo.findPatientUserIdByPatientId) {
      const patientUserId = await this.repo.findPatientUserIdByPatientId(
        existing.patientId
      );
      if (patientUserId) {
        await this.notifySafely({
          userId: patientUserId,
          titleEn: 'Appointment approved',
          titleAm: 'ቀጠሮዎ ጸድቋል',
          bodyEn: prepaymentRequired
            ? `Your appointment ${existing.referenceCode} has been approved by reception.`
            : `Your appointment ${existing.referenceCode} has been approved and confirmed by reception.`,
          bodyAm: prepaymentRequired
            ? `ቀጠሮዎ ${existing.referenceCode} በመቀበያ ክፍል ጸድቋል።`
            : `ቀጠሮዎ ${existing.referenceCode} በመቀበያ ክፍል ጸድቆ ተረጋግጧል።`,
        });
        if (updated.qrTokenHash) {
          await this.notifySafely({
            userId: patientUserId,
            titleEn: 'Appointment QR code ready',
            titleAm: 'የQR ኮድ ዝግጁ ነው',
            bodyEn: `Your QR appointment card for appointment ${existing.referenceCode} is ready.`,
            bodyAm: `የቀጠሮ ${existing.referenceCode} የQR ካርድዎ ዝግጁ ነው።`,
          });
        }
      }
    }
    const doctorUserId = await this.repo.findDoctorUserIdByDoctorId?.(
      existing.doctorId
    );
    if (doctorUserId) {
      await this.notifySafely({
        userId: doctorUserId,
        titleEn: 'Appointment approved',
        titleAm: 'ቀጠሮ ጸድቋል',
        bodyEn: `Appointment ${existing.referenceCode} on ${existing.appointmentDate} ${existing.startTime} was approved by reception.`,
        bodyAm: `ቀጠሮ ${existing.referenceCode} በ${existing.appointmentDate} ${existing.startTime} በመቀበያ ክፍል ጸድቋል።`,
        doctorPreference: 'appointmentRequests',
      });
    }
    return updated;
  }

  async rejectAppointment(input: {
    appointmentId: string;
    staffUserId: string;
    staffFacilityId: string;
    rejectionReason: string;
  }) {
    if (!input.rejectionReason?.trim()) {
      throw new AppError(
        400,
        'Rejection reason is required when rejecting an appointment',
        'REJECTION_REASON_REQUIRED'
      );
    }
    const existing = await this.getReceptionAppointment(
      input.appointmentId,
      input.staffFacilityId
    );
    if (existing.status !== 'Pending' && existing.status !== 'Approved') {
      throw new AppError(
        400,
        `Cannot reject an appointment in ${existing.status} status`,
        'INVALID_STATE_TRANSITION'
      );
    }

    const updated = await this.repo.updateStatus({
      appointmentId: input.appointmentId,
      status: 'Rejected',
      rejectionReason: input.rejectionReason.trim(),
      releaseSlot: true,
      actorUserId: input.staffUserId,
    });

    if (updated && this.repo.findPatientUserIdByPatientId) {
      const patientUserId = await this.repo.findPatientUserIdByPatientId(
        existing.patientId
      );
      if (patientUserId) {
        await this.notifySafely({
          userId: patientUserId,
          titleEn: 'Appointment declined',
          titleAm: 'ቀጠሮ አልተቀበለም',
          bodyEn: `Appointment ${existing.referenceCode} was declined: ${input.rejectionReason.trim()}`,
          bodyAm: `ቀጠሮ ${existing.referenceCode} ተቀባይነት አላገኘም: ${input.rejectionReason.trim()}`,
        });
      }
    }
    return updated;
  }

  async updateStatus(input: {
    appointmentId: string;
    nextStatus: 'Confirmed' | 'Rejected' | 'In-Consultation' | 'Completed' | 'Missed';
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
      'Checked-In': ['In-Consultation', 'Completed', 'Missed'],
      'In-Consultation': ['Completed'],
    };

    const allowed = validTransitions[existing.status] ?? [];
    if (!allowed.includes(input.nextStatus)) {
      throw new AppError(
        400,
        `Cannot transition appointment from ${existing.status} to ${input.nextStatus}`,
        'INVALID_STATE_TRANSITION'
      );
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
        } else if (input.nextStatus === 'Completed') {
          await this.notifySafely({
            userId: patientUserId,
            titleEn: 'Consultation completed',
            titleAm: 'ምክክር ተጠናቋል',
            bodyEn: `Your consultation for appointment ${existing.referenceCode} is complete.`,
            bodyAm: `የቀጠሮ ${existing.referenceCode} ምክክርዎ ተጠናቋል።`,
          });
        } else if (input.nextStatus === 'Missed') {
          await this.notifySafely({
            userId: patientUserId,
            titleEn: 'Appointment missed',
            titleAm: 'ቀጠሮ አምልጧል',
            bodyEn: `Appointment ${existing.referenceCode} was marked as missed.`,
            bodyAm: `ቀጠሮ ${existing.referenceCode} እንደተሳሳተ ተመዝግቧል።`,
          });
        }
      }
    }
    return updated;
  }

  async cancelAppointment(input: {
    appointmentId: string;
    actorUserId: string;
    actorRole: 'PATIENT' | 'FACILITY_ADMIN' | 'CHECK_IN_STAFF';
    actorFacilityId?: string | null;
    reason?: string | null;
  }) {
    const existing = await this.repo.findById(input.appointmentId);
    if (!existing) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }

    const isPatient = input.actorRole === 'PATIENT';
    const reason = input.reason?.trim() || null;

    if (isPatient) {
      const actorPatientId =
        (await this.repo.findPatientIdByUserId(input.actorUserId)) ??
        input.actorUserId;
      if (
        existing.patientId !== actorPatientId &&
        existing.patientId !== input.actorUserId
      ) {
        throw new AppError(
          403,
          'You can only cancel your own appointments',
          'FORBIDDEN_APPOINTMENT'
        );
      }
    } else {
      if (
        !input.actorFacilityId ||
        existing.facilityId !== input.actorFacilityId
      ) {
        throw new AppError(
          403,
          'You can only cancel appointments for your assigned facility',
          'FORBIDDEN_FACILITY'
        );
      }
      if (!reason || reason.length < 3) {
        throw new AppError(
          400,
          'Cancellation reason is required',
          'CANCELLATION_REASON_REQUIRED'
        );
      }
    }

    if (!['Pending', 'Approved', 'Confirmed'].includes(existing.status)) {
      throw new AppError(
        400,
        `Cannot cancel an appointment in ${existing.status} status`,
        'INVALID_STATE_TRANSITION'
      );
    }

    if (isPatient) {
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
    }

    // A cancelled Confirmed slot is offered to the next waitlisted patient
    // for this doctor instead of going straight back on open sale. The
    // repository performs cancel + offer in one transaction and keeps the
    // slot BOOKED (held) while the offer is live.
    let updated: AppointmentRecord | null = null;
    if (existing.status === 'Confirmed' && this.waitlistRepo) {
      try {
        const { appointment, offer } =
          await this.waitlistRepo.cancelConfirmedAndOfferNext({
            appointmentId: input.appointmentId,
            actorUserId: input.actorUserId,
            reason,
            offerTtlMinutes: this.waitlistOfferTtlMinutes,
          });
        if (offer) {
          await this.notifyWaitlistOffer(offer);
        }
        updated = appointment;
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

    if (!updated) {
      updated = await this.repo.updateStatus({
        appointmentId: input.appointmentId,
        status: 'Cancelled',
        cancellationReason: reason,
        releaseSlot: true,
        qrTokenHash: null,
        actorUserId: input.actorUserId,
      });
    }

    if (updated) {
      await this.notifyCancellation({
        existing,
        actorRole: input.actorRole,
        reason,
      });
    }
    return updated;
  }

  private async notifyCancellation(input: {
    existing: AppointmentRecord;
    actorRole: 'PATIENT' | 'FACILITY_ADMIN' | 'CHECK_IN_STAFF';
    reason: string | null;
  }): Promise<void> {
    const { existing, actorRole, reason } = input;
    const byStaff = actorRole !== 'PATIENT';
    const when = `${existing.appointmentDate} ${existing.startTime}`;
    const reasonEn = reason ? ` Reason: ${reason}` : '';
    const reasonAm = reason ? ` ምክንያት: ${reason}` : '';

    if (this.repo.findPatientUserIdByPatientId) {
      const patientUserId = await this.repo.findPatientUserIdByPatientId(
        existing.patientId
      );
      if (patientUserId) {
        await this.notifySafely({
          userId: patientUserId,
          titleEn: 'Appointment cancelled',
          titleAm: 'ቀጠሮ ተሰርዟል',
          bodyEn: byStaff
            ? `Appointment ${existing.referenceCode} on ${when} was cancelled by your health facility.${reasonEn}`
            : `Appointment ${existing.referenceCode} on ${when} was cancelled as you requested.${reasonEn}`,
          bodyAm: byStaff
            ? `ቀጠሮ ${existing.referenceCode} በ${when} በጤና ተቋምዎ ተሰርዟል።${reasonAm}`
            : `ቀጠሮ ${existing.referenceCode} በ${when} በጥያቄዎ መሰረት ተሰርዟል።${reasonAm}`,
        });
      }
    }

    const doctorUserId = await this.repo.findDoctorUserIdByDoctorId?.(
      existing.doctorId
    );
    if (doctorUserId) {
      await this.notifySafely({
        userId: doctorUserId,
        titleEn: 'Appointment cancelled',
        titleAm: 'ቀጠሮ ተሰርዟል',
        bodyEn: byStaff
          ? `Appointment ${existing.referenceCode} on ${when} was cancelled by the facility.${reasonEn}`
          : `Appointment ${existing.referenceCode} on ${when} was cancelled by the patient.${reasonEn}`,
        bodyAm: byStaff
          ? `ቀጠሮ ${existing.referenceCode} በ${when} በተቋሙ ተሰርዟል።${reasonAm}`
          : `ቀጠሮ ${existing.referenceCode} በ${when} በታካሚው ተሰርዟል።${reasonAm}`,
        doctorPreference: 'appointmentRequests',
      });
    }

    if (!byStaff) {
      const receptionistUserIds = this.repo.findFacilityReceptionistUserIds
        ? await this.repo.findFacilityReceptionistUserIds(existing.facilityId)
        : [];
      for (const receptionistUserId of receptionistUserIds) {
        await this.notifySafely({
          userId: receptionistUserId,
          titleEn: 'Appointment cancelled',
          titleAm: 'ቀጠሮ ተሰርዟል',
          bodyEn: `Appointment ${existing.referenceCode} on ${when} was cancelled by the patient.${reasonEn}`,
          bodyAm: `ቀጠሮ ${existing.referenceCode} በ${when} በታካሚው ተሰርዟል።${reasonAm}`,
        });
      }
    }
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
      bodyEn: `Your waitlist appointment request (${appointment.referenceCode}) for ${appointment.appointmentDate} at ${appointment.startTime} has been received and is awaiting reception review.`,
      bodyAm: `የwaitlist የቀጠሮ ጥያቄዎ (${appointment.referenceCode}) ለ${appointment.appointmentDate} ${appointment.startTime} ተቀብሏል እና የመቀበያ ክፍል ግምገማ እየጠበቀ ነው።`,
    });

    const receptionistUserIds = this.repo.findFacilityReceptionistUserIds
      ? await this.repo.findFacilityReceptionistUserIds(appointment.facilityId)
      : [];
    for (const receptionistUserId of receptionistUserIds) {
      await this.notifySafely({
        userId: receptionistUserId,
        titleEn: 'New appointment request',
        titleAm: 'አዲስ የቀጠሮ ጥያቄ',
        bodyEn: `Appointment ${appointment.referenceCode} on ${appointment.appointmentDate} ${appointment.startTime} is awaiting reception review.`,
        bodyAm: `ቀጠሮ ${appointment.referenceCode} በ${appointment.appointmentDate} ${appointment.startTime} የመቀበያ ክፍል ግምገማ እየጠበቀ ነው።`,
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
    patientUserId: string,
    reason?: string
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
    if (
      existing.status !== 'Confirmed' &&
      existing.status !== 'Approved' &&
      existing.status !== 'Pending'
    ) {
      throw new AppError(
        400,
        'Only Pending, Approved, or Confirmed appointments can be rescheduled',
        'INVALID_STATE_TRANSITION'
      );
    }

    const rescheduleWindowHours = this.repo.getFacilityRescheduleWindowHours
      ? await this.repo.getFacilityRescheduleWindowHours(existing.facilityId)
      : await this.repo.getFacilityCancelWindowHours(existing.facilityId);
    const slotStartMs = new Date(
      `${existing.appointmentDate}T${existing.startTime}:00+03:00`
    ).getTime();

    if (slotStartMs - Date.now() < rescheduleWindowHours * 3600_000) {
      throw new AppError(
        400,
        `Rescheduling must be requested at least ${rescheduleWindowHours} hours before the appointment`,
        'RESCHEDULE_WINDOW_PASSED'
      );
    }

    const currentUsed = this.repo.countSubmittedRescheduleRequests
      ? await this.repo.countSubmittedRescheduleRequests(appointmentId)
      : 0;
    if (currentUsed >= 2) {
      throw new AppError(
        409,
        'You have reached the maximum of 2 rescheduling requests for this appointment. Please contact your health facility for assistance.',
        'RESCHEDULE_LIMIT_REACHED'
      );
    }

    let request;
    try {
      request = await this.repo.createRescheduleRequest({
        appointmentId,
        oldSlotId: existing.slotId,
        newSlotId,
        reason: reason?.trim() || null,
        requestedBy: patientUserId,
      });
    } catch (err) {
      if (err instanceof Error && err.message === 'RESCHEDULE_LIMIT_REACHED') {
        throw new AppError(
          409,
          'You have reached the maximum of 2 rescheduling requests for this appointment. Please contact your health facility for assistance.',
          'RESCHEDULE_LIMIT_REACHED'
        );
      }
      if (err instanceof Error && (err as { code?: string }).code === '23505') {
        throw new AppError(
          409,
          'A reschedule request is already pending for this appointment',
          'RESCHEDULE_REQUEST_EXISTS'
        );
      }
      throw err;
    }

    const used = Math.min(2, currentUsed + 1);
    const allowance = { used, max: 2, remaining: Math.max(0, 2 - used) };
    const patientNotifyUserId =
      (this.repo.findPatientUserIdByPatientId
        ? await this.repo.findPatientUserIdByPatientId(existing.patientId)
        : null) ?? patientUserId;

    // AUTO_CONFIRM facilities apply the reschedule instantly. The request
    // still counts toward the 2-request limit and keeps the existing payment.
    if ((existing.approvalPolicy ?? 'MANUAL') === 'AUTO_CONFIRM') {
      const alreadyPaid = this.paymentRepo
        ? await this.paymentRepo.hasSucceededPayment(existing.appointmentId)
        : false;
      const nextStatus =
        alreadyPaid &&
        (existing.status === 'Pending' || existing.status === 'Approved')
          ? 'Confirmed'
          : existing.status;
      let updated;
      try {
        updated = await this.repo.rescheduleAtomically({
          appointmentId,
          newSlotId,
          actorUserId: patientUserId,
          nextStatus,
        });
      } catch (err) {
        if (err instanceof Error && err.message === 'SLOT_UNAVAILABLE') {
          await this.repo
            .rejectRescheduleRequest(
              request.requestId,
              patientUserId,
              'The requested new time slot is no longer available.'
            )
            .catch(() => undefined);
          throw new AppError(
            409,
            'The requested new time slot is no longer available.',
            'SLOT_UNAVAILABLE'
          );
        }
        throw err;
      }
      const approved = await this.repo.approveRescheduleRequest(
        request.requestId,
        patientUserId
      );
      if (patientNotifyUserId) {
        await this.notifySafely({
          userId: patientNotifyUserId,
          titleEn: 'Appointment rescheduled',
          titleAm: 'ቀጠሮ ተቀይሯል',
          bodyEn: `Appointment ${existing.referenceCode} was moved to ${updated.appointmentDate} ${updated.startTime}. Your payment is kept and no new payment is needed.`,
          bodyAm: `ቀጠሮ ${existing.referenceCode} ወደ ${updated.appointmentDate} ${updated.startTime} ተቀይሯል። ክፍያዎ እንዲሁ ይቆያል፤ እንደገና መክፈል አያስፈልግም።`,
        });
      }
      const doctorUserId = await this.repo.findDoctorUserIdByDoctorId?.(
        existing.doctorId
      );
      if (doctorUserId) {
        await this.notifySafely({
          userId: doctorUserId,
          titleEn: 'Appointment rescheduled',
          titleAm: 'ቀጠሮ ተቀይሯል',
          bodyEn: `Appointment ${existing.referenceCode} was moved to ${updated.appointmentDate} ${updated.startTime}.`,
          bodyAm: `ቀጠሮ ${existing.referenceCode} ወደ ${updated.appointmentDate} ${updated.startTime} ተቀይሯል።`,
          doctorPreference: 'appointmentRequests',
        });
      }
      return {
        ...approved,
        appointment: updated,
        instant: true,
        allowance,
      };
    }

    const receptionistUserIds = this.repo.findFacilityReceptionistUserIds
      ? await this.repo.findFacilityReceptionistUserIds(existing.facilityId)
      : [];
    for (const receptionistUserId of receptionistUserIds) {
      await this.notifySafely({
        userId: receptionistUserId,
        titleEn: 'Reschedule request received',
        titleAm: 'የቀጠሮ ቀይር ጥያቄ',
        bodyEn: `Appointment ${existing.referenceCode} has a reschedule request awaiting reception review.`,
        bodyAm: `ቀጠሮ ${existing.referenceCode} የቀጠሮ መቀየሪያ ጥያቄ የመቀበያ ክፍል ግምገማ እየጠበቀ ነው።`,
      });
    }
    if (patientNotifyUserId) {
      await this.notifySafely({
        userId: patientNotifyUserId,
        titleEn: 'Reschedule request submitted',
        titleAm: 'የቀጠሮ ቀይር ጥያቄ ተልኳል',
        bodyEn: `Your reschedule request for appointment ${existing.referenceCode} was submitted and is awaiting reception review.`,
        bodyAm: `የቀጠሮ ${existing.referenceCode} የቀይር ጥያቄዎ ተልኮ የመቀበያ ክፍል ግምገማ እየጠበቀ ነው።`,
      });
    }
    return {
      ...request,
      instant: false,
      allowance,
    };
  }

  async cancelRescheduleRequest(
    appointmentId: string,
    requestId: string,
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
        'You can only cancel your own reschedule requests',
        'FORBIDDEN_APPOINTMENT'
      );
    }
    if (!this.repo.cancelRescheduleRequest) {
      throw new AppError(501, 'Reschedule cancellation is not configured', 'NOT_CONFIGURED');
    }
    try {
      const cancelled = await this.repo.cancelRescheduleRequest(
        requestId,
        appointmentId,
        patientUserId
      );
      const used = this.repo.countSubmittedRescheduleRequests
        ? await this.repo.countSubmittedRescheduleRequests(appointmentId)
        : 0;
      return {
        ...cancelled,
        allowance: { used, max: 2, remaining: Math.max(0, 2 - used) },
      };
    } catch (err) {
      if (err instanceof Error && err.message === 'RESCHEDULE_REQUEST_NOT_FOUND') {
        throw new AppError(404, 'Reschedule request not found', 'RESCHEDULE_REQUEST_NOT_FOUND');
      }
      if (err instanceof Error && err.message === 'RESCHEDULE_REQUEST_ALREADY_RESPONDED') {
        throw new AppError(400, 'Reschedule request can no longer be cancelled', 'RESCHEDULE_REQUEST_ALREADY_RESPONDED');
      }
      throw err;
    }
  }

  async listRescheduleRequestsForFacility(
    staffFacilityId: string,
    status?: 'Pending' | 'Approved' | 'Rejected' | 'Cancelled'
  ) {
    if (!this.repo.listRescheduleRequestsForFacility) return [];
    return this.repo.listRescheduleRequestsForFacility(staffFacilityId, status);
  }

  async decideRescheduleRequest(input: {
    requestId: string;
    decision: 'Approved' | 'Rejected';
    staffUserId: string;
    staffFacilityId: string;
    rejectionReason?: string;
  }) {
    const request = await this.repo.getRescheduleRequest(input.requestId);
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
    const existing = await this.getReceptionAppointment(
      request.appointmentId,
      input.staffFacilityId
    );

    if (input.decision === 'Approved') {
      // A paid appointment keeps its payment. Confirm it if payment already
      // succeeded but the status was still Approved, so no second payment is
      // ever required after rescheduling.
      const alreadyPaid = this.paymentRepo
        ? await this.paymentRepo.hasSucceededPayment(existing.appointmentId)
        : false;
      const nextStatus =
        alreadyPaid &&
        (existing.status === 'Pending' || existing.status === 'Approved')
          ? 'Confirmed'
          : existing.status;
      let updated;
      try {
        updated = await this.repo.rescheduleAtomically({
          appointmentId: existing.appointmentId,
          newSlotId: request.newSlotId,
          actorUserId: input.staffUserId,
          nextStatus,
        });
      } catch (err) {
        if (err instanceof Error && err.message === 'SLOT_UNAVAILABLE') {
          throw new AppError(
            409,
            'The requested new time slot is no longer available.',
            'SLOT_UNAVAILABLE'
          );
        }
        throw err;
      }
      const approved = await this.repo.approveRescheduleRequest(
        input.requestId,
        input.staffUserId
      );
      if (this.repo.findPatientUserIdByPatientId) {
        const patientUserId = await this.repo.findPatientUserIdByPatientId(
          existing.patientId
        );
        if (patientUserId) {
          await this.notifySafely({
            userId: patientUserId,
            titleEn: 'Reschedule approved',
            titleAm: 'የቀጠሮ ቀይር ተረጋግጧል',
            bodyEn: `Your reschedule request for appointment ${existing.referenceCode} was approved. New time: ${updated.appointmentDate} ${updated.startTime}. Your payment is kept and no new payment is needed.`,
            bodyAm: `የቀጠሮ ${existing.referenceCode} የቀይር ጥያቄው ተረጋግጧል። አዲስ ሰዓት: ${updated.appointmentDate} ${updated.startTime}. ክፍያዎ እንዲሁ ይቆያል፤ እንደገና መክፈል አያስፈልግም።`,
          });
        }
      }
      const doctorUserId = await this.repo.findDoctorUserIdByDoctorId?.(
        existing.doctorId
      );
      if (doctorUserId) {
        await this.notifySafely({
          userId: doctorUserId,
          titleEn: 'Appointment rescheduled',
          titleAm: 'ቀጠሮ ተቀይሯል',
          bodyEn: `Appointment ${existing.referenceCode} was moved to ${updated.appointmentDate} ${updated.startTime} after reception approval.`,
          bodyAm: `ቀጠሮ ${existing.referenceCode} በመቀበያ ክፍል ማረጋገጫ ወደ ${updated.appointmentDate} ${updated.startTime} ተቀይሯል።`,
          doctorPreference: 'appointmentRequests',
        });
      }
      return { appointment: updated, request: approved };
    }

    if (!input.rejectionReason?.trim()) {
      throw new AppError(
        400,
        'Rejection reason is required when rejecting a reschedule request',
        'REJECTION_REASON_REQUIRED'
      );
    }
    const rejected = await this.repo.rejectRescheduleRequest(
      input.requestId,
      input.staffUserId,
      input.rejectionReason.trim()
    );
    if (this.repo.findPatientUserIdByPatientId) {
      const patientUserId = await this.repo.findPatientUserIdByPatientId(
        existing.patientId
      );
      if (patientUserId) {
        await this.notifySafely({
          userId: patientUserId,
          titleEn: 'Reschedule declined',
          titleAm: 'የቀጠሮ ቀይር ተቀባይነት',
          bodyEn: `Your reschedule request for appointment ${existing.referenceCode} was declined: ${input.rejectionReason.trim()}`,
          bodyAm: `የቀጠሮ ${existing.referenceCode} የቀይር ጥያቄው ተቀባይነት አላገኘም: ${input.rejectionReason.trim()}`,
        });
      }
    }
    return { appointment: existing, request: rejected };
  }

  async directReschedule(input: {
    appointmentId: string;
    newSlotId: string;
    reason: string;
    staffUserId: string;
    staffFacilityId: string;
  }) {
    const existing = await this.getReceptionAppointment(
      input.appointmentId,
      input.staffFacilityId
    );
    if (!['Pending', 'Approved', 'Confirmed'].includes(existing.status)) {
      throw new AppError(
        400,
        `Cannot reschedule an appointment in ${existing.status} status`,
        'INVALID_STATE_TRANSITION'
      );
    }
    if (this.repo.getFacilityDirectRescheduleEnabled) {
      const enabled = await this.repo.getFacilityDirectRescheduleEnabled(
        existing.facilityId
      );
      if (!enabled) {
        throw new AppError(
          403,
          'Direct rescheduling is disabled for this facility',
          'DIRECT_RESCHEDULE_DISABLED'
        );
      }
    }
    const alreadyPaid = this.paymentRepo
      ? await this.paymentRepo.hasSucceededPayment(existing.appointmentId)
      : false;
    const nextStatus =
      alreadyPaid &&
      (existing.status === 'Pending' || existing.status === 'Approved')
        ? 'Confirmed'
        : existing.status;
    let updated;
    try {
      updated = await this.repo.rescheduleAtomically({
        appointmentId: existing.appointmentId,
        newSlotId: input.newSlotId,
        actorUserId: input.staffUserId,
        nextStatus,
      });
    } catch (err) {
      if (err instanceof Error && err.message === 'SLOT_UNAVAILABLE') {
        throw new AppError(
          409,
          'The requested new time slot is no longer available.',
          'SLOT_UNAVAILABLE'
        );
      }
      throw err;
    }
    if (this.repo.findPatientUserIdByPatientId) {
      const patientUserId = await this.repo.findPatientUserIdByPatientId(
        existing.patientId
      );
      if (patientUserId) {
        await this.notifySafely({
          userId: patientUserId,
          titleEn: 'Appointment rescheduled',
          titleAm: 'ቀጠሮዎ ተቀይሯል',
          bodyEn: `Appointment ${existing.referenceCode} was moved to ${updated.appointmentDate} ${updated.startTime}. Reason: ${input.reason.trim()}`,
          bodyAm: `ቀጠሮዎ ${existing.referenceCode} ወደ ${updated.appointmentDate} ${updated.startTime} ተቀይሯል።`,
        });
      }
    }
    const doctorUserId = await this.repo.findDoctorUserIdByDoctorId?.(
      existing.doctorId
    );
    if (doctorUserId) {
      await this.notifySafely({
        userId: doctorUserId,
        titleEn: 'Appointment rescheduled',
        titleAm: 'ቀጠሮ ተቀይሯል',
        bodyEn: `Appointment ${existing.referenceCode} was moved to ${updated.appointmentDate} ${updated.startTime} by reception. Reason: ${input.reason.trim()}`,
        bodyAm: `ቀጠሮ ${existing.referenceCode} በመቀበያ ክፍል ወደ ${updated.appointmentDate} ${updated.startTime} ተቀይሯል።`,
        doctorPreference: 'appointmentRequests',
      });
    }
    return updated;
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
