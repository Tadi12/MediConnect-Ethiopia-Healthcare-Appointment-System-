import crypto from 'node:crypto';
import {
  AppointmentRepository,
  AppointmentStatus,
  VisitType,
} from '../repositories/appointment.repository';
import { hashSha256 } from '../utils/crypto';
import { AppError } from './auth.service';

export class AppointmentService {
  constructor(private readonly repo: AppointmentRepository) {}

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

    try {
      return await this.repo.bookAtomically(
        {
          patientId,
          doctorId: input.doctorId,
          facilityId: input.facilityId,
          slotId: input.slotId,
          idempotencyKey: input.idempotencyKey,
          visitType: input.visitType,
          reasonForVisit: input.reasonForVisit,
        },
        ({ approvalPolicy }) => {
          const referenceCode = `MC-${crypto
            .randomBytes(4)
            .toString('hex')
            .toUpperCase()}`;
          const isAuto = approvalPolicy === 'AUTO_CONFIRM';
          return {
            status: isAuto ? 'Confirmed' : 'Pending',
            slotStatus: isAuto ? 'BOOKED' : 'RESERVED',
            referenceCode,
            qrTokenHash: isAuto ? hashSha256(`${referenceCode}:${input.slotId}`) : null,
          };
        }
      );
    } catch (err) {
      if (err instanceof Error) {
        if (err.message === 'SLOT_NOT_FOUND') {
          throw new AppError(404, 'Appointment slot not found', 'SLOT_NOT_FOUND');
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
      }
      throw err;
    }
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

  async listStaffQueue(input: {
    userId: string;
    role: 'DOCTOR' | 'FACILITY_ADMIN';
  }) {
    if (!this.repo.listStaffQueue) return [];
    return this.repo.listStaffQueue(input);
  }

  async updateStatus(input: {
    appointmentId: string;
    nextStatus: 'Confirmed' | 'Rejected' | 'Completed' | 'Missed';
    rejectionReason?: string;
    actorUserId: string;
  }) {
    const existing = await this.repo.findById(input.appointmentId);
    if (!existing) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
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
      'Checked-In': ['Completed'],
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

    return this.repo.updateStatus({
      appointmentId: input.appointmentId,
      status: input.nextStatus,
      rejectionReason: input.rejectionReason,
      releaseSlot: input.nextStatus === 'Rejected',
      qrTokenHash,
      actorUserId: input.actorUserId,
    });
  }

  async cancelAppointment(appointmentId: string, actorUserId: string) {
    const existing = await this.repo.findById(appointmentId);
    if (!existing) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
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

  async rescheduleAppointment(
    appointmentId: string,
    newSlotId: string,
    actorUserId: string
  ) {
    const existing = await this.repo.findById(appointmentId);
    if (!existing) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }
    if (existing.status !== 'Confirmed') {
      throw new AppError(
        400,
        'Only Confirmed appointments can be rescheduled',
        'INVALID_STATE_TRANSITION'
      );
    }

    try {
      return await this.repo.rescheduleAtomically({
        appointmentId,
        newSlotId,
        newReferenceQrHash: hashSha256(`${existing.referenceCode}:${newSlotId}`),
        actorUserId,
      });
    } catch (err) {
      if (err instanceof Error && err.message === 'SLOT_UNAVAILABLE') {
        throw new AppError(409, 'New slot is not available', 'SLOT_CONFLICT');
      }
      throw err;
    }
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
