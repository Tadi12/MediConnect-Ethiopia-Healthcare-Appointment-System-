import crypto from 'node:crypto';
import {
  AppointmentRepository,
  AppointmentStatus,
  VisitType,
} from '../repositories/appointment.repository';
import { hashSha256 } from '../utils/crypto';
import { DoctorRepository } from '../repositories/doctor.repository';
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
    private readonly paymentRepo?: PaymentRepository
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
  }) {
    const patientId =
      (await this.repo.findPatientIdByUserId(input.userId)) ?? input.userId;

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

    return this.repo.updateStatus({
      appointmentId,
      status: 'Cancelled',
      releaseSlot: true,
      qrTokenHash: null,
      actorUserId,
    });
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
