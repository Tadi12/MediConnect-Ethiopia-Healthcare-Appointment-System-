import { CheckInMethod, QrRepository } from '../repositories/qr.repository';
import { QrPayload, verifyQrSignature } from '../utils/qr';
import { AppError } from './auth.service';

export class QrService {
  constructor(private readonly repo: QrRepository) {}

  async verifyQr(input: {
    payload: QrPayload;
    hmac: string;
    staffUserId: string;
    staffFacilityId?: string;
  }) {
    const { payload, hmac, staffUserId, staffFacilityId } = input;

    if (!verifyQrSignature(payload, hmac)) {
      await this.repo.logSecurityAudit({
        actorUserId: staffUserId,
        action: 'QR_VERIFY_FORGED_SIGNATURE',
        entityId: payload.appointmentId,
        metadata: { reason: 'Invalid HMAC-SHA256 signature' },
      });
      throw new AppError(400, 'Invalid or tampered QR signature', 'QR_INVALID_SIGNATURE');
    }

    if (payload.exp * 1000 <= Date.now()) {
      await this.repo.logSecurityAudit({
        actorUserId: staffUserId,
        action: 'QR_VERIFY_EXPIRED',
        entityId: payload.appointmentId,
        metadata: { exp: payload.exp },
      });
      throw new AppError(400, 'QR code has expired', 'QR_EXPIRED');
    }

    if (staffFacilityId && payload.facilityId !== staffFacilityId) {
      await this.repo.logSecurityAudit({
        actorUserId: staffUserId,
        action: 'QR_VERIFY_WRONG_FACILITY',
        entityId: payload.appointmentId,
        metadata: { qrFacility: payload.facilityId, staffFacility: staffFacilityId },
      });
      throw new AppError(
        403,
        'QR code belongs to a different healthcare facility',
        'QR_WRONG_FACILITY'
      );
    }

    const record = await this.repo.findAppointmentWithQr(payload.appointmentId);
    if (!record) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }

    const { appointment, qr } = record;
    if (appointment.status !== 'Confirmed') {
      await this.repo.logSecurityAudit({
        actorUserId: staffUserId,
        action: 'QR_VERIFY_INVALID_STATE',
        entityId: appointment.appointmentId,
        metadata: { status: appointment.status },
      });
      throw new AppError(
        400,
        `Appointment is ${appointment.status}, not Confirmed`,
        'APPOINTMENT_NOT_CONFIRMED'
      );
    }

    if (qr && qr.status !== 'ACTIVE') {
      await this.repo.logSecurityAudit({
        actorUserId: staffUserId,
        action: 'QR_VERIFY_REPLAY_OR_REVOKED',
        entityId: appointment.appointmentId,
        metadata: { qrStatus: qr.status },
      });
      throw new AppError(
        400,
        `QR token is already ${qr.status}`,
        'QR_NOT_ACTIVE'
      );
    }

    return {
      valid: true,
      appointment: {
        appointmentId: appointment.appointmentId,
        referenceCode: appointment.referenceCode,
        patientId: appointment.patientId,
        doctorId: appointment.doctorId,
        facilityId: appointment.facilityId,
        appointmentDate: appointment.appointmentDate,
        startTime: appointment.startTime,
        endTime: appointment.endTime,
        status: appointment.status,
      },
    };
  }

  async checkIn(input: {
    appointmentId: string;
    method: CheckInMethod;
    staffUserId: string;
    staffFacilityId?: string;
  }) {
    const record = await this.repo.findAppointmentWithQr(input.appointmentId);
    if (!record) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }

    const { appointment, qr } = record;
    if (
      input.staffFacilityId &&
      appointment.facilityId !== input.staffFacilityId
    ) {
      throw new AppError(
        403,
        'Cannot check in appointment from another facility',
        'WRONG_FACILITY'
      );
    }

    if (appointment.status !== 'Confirmed') {
      throw new AppError(
        400,
        `Check-in prohibited: appointment status is ${appointment.status}`,
        'CHECK_IN_PROHIBITED'
      );
    }

    if (input.method === 'QR_SCAN' && qr && qr.status !== 'ACTIVE') {
      throw new AppError(400, `QR token is ${qr.status}`, 'QR_NOT_ACTIVE');
    }

    return this.repo.executeCheckInTx({
      appointmentId: appointment.appointmentId,
      facilityId: appointment.facilityId,
      staffId: input.staffUserId,
      method: input.method,
      qrId: qr?.qrId,
    });
  }

  async getDailyQueue(facilityId: string, dateYmd: string) {
    return this.repo.listDailyQueue(facilityId, dateYmd);
  }
}
