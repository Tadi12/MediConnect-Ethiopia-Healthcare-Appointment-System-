import type { AppointmentRecord } from '../repositories/appointment.repository';
import { CheckInMethod, QrRepository } from '../repositories/qr.repository';
import { QrPayload, verifyQrSignature } from '../utils/qr';
import { AppError } from './auth.service';
import { NotificationService } from './notification.service';
import { DoctorRepository } from '../repositories/doctor.repository';

/** Current calendar date in Ethiopia (UTC+3), formatted as YYYY-MM-DD. */
function eatTodayYmd(now: Date = new Date()): string {
  return new Date(now.getTime() + 3 * 3600_000).toISOString().slice(0, 10);
}

export class QrService {
  constructor(
    private readonly repo: QrRepository,
    private readonly notificationService?: NotificationService,
    private readonly doctorRepo?: DoctorRepository
  ) {}

  private async evaluateAndFormatEligibility(input: {
    appointment: AppointmentRecord;
    staffUserId: string;
    staffFacilityId?: string;
    requireActiveQr?: boolean;
    qrStatus?: string | null;
    method: 'QR_SCAN' | 'MANUAL_FALLBACK';
  }) {
    const { appointment, staffUserId, staffFacilityId } = input;

    if (staffFacilityId && appointment.facilityId !== staffFacilityId) {
      await this.repo.logSecurityAudit({
        actorUserId: staffUserId,
        action:
          input.method === 'QR_SCAN'
            ? 'QR_VERIFY_WRONG_FACILITY'
            : 'REF_VERIFY_WRONG_FACILITY',
        entityId: appointment.appointmentId,
        metadata: { appointmentFacility: appointment.facilityId, staffFacility: staffFacilityId },
      });
      throw new AppError(
        403,
        'Appointment belongs to a different healthcare facility',
        input.method === 'QR_SCAN' ? 'QR_WRONG_FACILITY' : 'WRONG_FACILITY'
      );
    }

    const todayEat = eatTodayYmd();
    if (appointment.appointmentDate !== todayEat) {
      await this.repo.logSecurityAudit({
        actorUserId: staffUserId,
        action:
          input.method === 'QR_SCAN'
            ? 'QR_VERIFY_WRONG_DATE'
            : 'REF_VERIFY_WRONG_DATE',
        entityId: appointment.appointmentId,
        metadata: {
          appointmentDate: appointment.appointmentDate,
          todayEat,
          method: input.method,
        },
      });
      throw new AppError(
        400,
        `Appointment is scheduled for ${appointment.appointmentDate}, not today (${todayEat})`,
        'APPOINTMENT_DATE_MISMATCH'
      );
    }

    if (appointment.status === 'Checked-In') {
      await this.repo.logSecurityAudit({
        actorUserId: staffUserId,
        action: 'VERIFY_ALREADY_CHECKED_IN',
        entityId: appointment.appointmentId,
        metadata: { method: input.method },
      });
      throw new AppError(
        400,
        'Appointment has already been checked in',
        'ALREADY_CHECKED_IN'
      );
    }

    if (appointment.status !== 'Confirmed') {
      await this.repo.logSecurityAudit({
        actorUserId: staffUserId,
        action: 'QR_VERIFY_INVALID_STATE',
        entityId: appointment.appointmentId,
        metadata: { status: appointment.status, method: input.method },
      });
      throw new AppError(
        400,
        `Appointment is ${appointment.status}, not Confirmed`,
        'APPOINTMENT_NOT_CONFIRMED'
      );
    }

    if (input.requireActiveQr && input.qrStatus && input.qrStatus !== 'ACTIVE') {
      await this.repo.logSecurityAudit({
        actorUserId: staffUserId,
        action: 'QR_VERIFY_REPLAY_OR_REVOKED',
        entityId: appointment.appointmentId,
        metadata: { qrStatus: input.qrStatus },
      });
      throw new AppError(
        400,
        `QR token is already ${input.qrStatus}`,
        'QR_NOT_ACTIVE'
      );
    }

    const payment = this.repo.getPaymentEligibility
      ? await this.repo.getPaymentEligibility(appointment.appointmentId)
      : { depositRequired: false, depositPaid: false };

    if (payment.depositRequired && !payment.depositPaid) {
      throw new AppError(
        400,
        'Consultation prepayment is required before check-in',
        'PAYMENT_REQUIRED'
      );
    }

    return {
      valid: true,
      method: input.method,
      payment: {
        required: payment.depositRequired,
        paid: payment.depositPaid,
        status: payment.depositPaid
          ? 'PAID'
          : payment.depositRequired
            ? 'UNPAID'
            : 'NOT_REQUIRED',
      },
      appointment: {
        appointmentId: appointment.appointmentId,
        referenceCode: appointment.referenceCode,
        patientId: appointment.patientId,
        doctorId: appointment.doctorId,
        facilityId: appointment.facilityId,
        facilityName: appointment.facilityName,
        patientName: appointment.patientName,
        doctorName: appointment.doctorName,
        departmentName: appointment.departmentName,
        appointmentDate: appointment.appointmentDate,
        startTime: appointment.startTime,
        endTime: appointment.endTime,
        status: appointment.status,
      },
    };
  }

  async verifyReference(input: {
    referenceCode: string;
    staffUserId: string;
    staffFacilityId: string;
  }) {
    if (!this.repo.findAppointmentByReference) {
      throw new AppError(501, 'Reference lookup is not configured', 'REFERENCE_LOOKUP_NOT_CONFIGURED');
    }
    const record = await this.repo.findAppointmentByReference(input.referenceCode);
    if (!record) {
      throw new AppError(404, 'No appointment found for this reference number', 'APPOINTMENT_NOT_FOUND');
    }
    return this.evaluateAndFormatEligibility({
      appointment: record.appointment,
      staffUserId: input.staffUserId,
      staffFacilityId: input.staffFacilityId,
      requireActiveQr: false,
      method: 'MANUAL_FALLBACK',
    });
  }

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

    return this.evaluateAndFormatEligibility({
      appointment: record.appointment,
      staffUserId,
      staffFacilityId,
      requireActiveQr: true,
      qrStatus: record.qr?.status ?? null,
      method: 'QR_SCAN',
    });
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

    const todayEat = eatTodayYmd();
    if (appointment.appointmentDate !== todayEat) {
      throw new AppError(
        400,
        `Appointment is scheduled for ${appointment.appointmentDate}, not today (${todayEat})`,
        'APPOINTMENT_DATE_MISMATCH'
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

    const payment = this.repo.getPaymentEligibility
      ? await this.repo.getPaymentEligibility(appointment.appointmentId)
      : { depositRequired: false, depositPaid: false };
    if (payment.depositRequired && !payment.depositPaid) {
      throw new AppError(
        400,
        'Consultation prepayment is required before check-in',
        'PAYMENT_REQUIRED'
      );
    }

    const result = await this.repo.executeCheckInTx({
      appointmentId: appointment.appointmentId,
      facilityId: appointment.facilityId,
      staffId: input.staffUserId,
      method: input.method,
      qrId: qr?.qrId,
    });
    if (this.notificationService && this.doctorRepo?.findDoctorById) {
      try {
        const doctor = await this.doctorRepo.findDoctorById(appointment.doctorId);
        const preferences = doctor
          ? await this.doctorRepo.getDoctorNotificationPreferences?.(doctor.userId)
          : null;
        if (doctor && (preferences?.patientCheckinAlerts ?? true)) {
          await this.notificationService.dispatch({
            recipientUserId: doctor.userId,
            appointmentId: appointment.appointmentId,
            titleEn: 'Patient checked in',
            titleAm: 'ታካሚው ተመዝግቧል',
            bodyEn: `Appointment ${appointment.referenceCode} has checked in at reception.`,
            bodyAm: `ቀጠሮ ${appointment.referenceCode} በመቀበያ ተመዝግቧል።`,
          });
        }
      } catch {
        // A notification failure must not undo a completed check-in.
      }
    }
    return result;
  }

  async getDailyQueue(facilityId: string, dateYmd: string) {
    return this.repo.listDailyQueue(facilityId, dateYmd);
  }
}
