import { Pool } from 'pg';
import { AppointmentRecord } from './appointment.repository';

export type QrStatus = 'ACTIVE' | 'USED' | 'REVOKED' | 'EXPIRED';
export type CheckInMethod = 'QR_SCAN' | 'MANUAL_FALLBACK';

export interface QrVerificationRecord {
  qrId: string;
  appointmentId: string;
  verifiedBy: string | null;
  tokenHash: string;
  signatureHmac: string;
  status: QrStatus;
  expiresAt: Date;
  usedAt: Date | null;
}

export interface CheckInRecord {
  checkInId: string;
  appointmentId: string;
  facilityId: string;
  staffId: string;
  checkInMethod: CheckInMethod;
  checkedInAt: Date;
}

export interface QrRepository {
  findAppointmentWithQr(appointmentId: string): Promise<{
    appointment: AppointmentRecord;
    qr: QrVerificationRecord | null;
  } | null>;
  findAppointmentByReference?(referenceCode: string): Promise<{
    appointment: AppointmentRecord;
    qr: QrVerificationRecord | null;
  } | null>;
  getPaymentEligibility?(appointmentId: string): Promise<{
    depositRequired: boolean;
    depositPaid: boolean;
  }>;
  createQrRecord(input: {
    appointmentId: string;
    tokenHash: string;
    signatureHmac: string;
    expiresAt: Date;
  }): Promise<QrVerificationRecord>;
  executeCheckInTx(input: {
    appointmentId: string;
    facilityId: string;
    staffId: string;
    method: CheckInMethod;
    qrId?: string;
  }): Promise<CheckInRecord>;
  listDailyQueue(
    facilityId: string,
    dateYmd: string
  ): Promise<AppointmentRecord[]>;
  logSecurityAudit(input: {
    actorUserId: string;
    action: string;
    entityId: string;
    metadata: Record<string, unknown>;
  }): Promise<void>;
}

export class PostgresQrRepository implements QrRepository {
  constructor(private readonly pool: Pool) {}

  private mapAppointment(row: Record<string, unknown>): AppointmentRecord {
    return {
      appointmentId: String(row.appointment_id),
      patientId: String(row.patient_id),
      doctorId: String(row.doctor_id),
      facilityId: String(row.facility_id),
      slotId: String(row.slot_id),
      referenceCode: String(row.reference_code),
      idempotencyKey: String(row.idempotency_key),
      appointmentDate: String(row.appointment_date).slice(0, 10),
      startTime: String(row.start_time).slice(0, 5),
      endTime: String(row.end_time).slice(0, 5),
      visitType: row.visit_type as AppointmentRecord['visitType'],
      consultationMode:
        (row.consultation_mode as AppointmentRecord['consultationMode']) ??
        'IN_PERSON',
      reasonForVisit: row.reason_for_visit ? String(row.reason_for_visit) : null,
      rejectionReason: row.rejection_reason ? String(row.rejection_reason) : null,
      status: row.status as AppointmentRecord['status'],
      qrTokenHash: row.qr_token_hash ? String(row.qr_token_hash) : null,
      doctorName: row.doctor_name ? String(row.doctor_name) : null,
      facilityName: row.facility_name ? String(row.facility_name) : null,
      patientName: row.patient_name ? String(row.patient_name) : null,
      patientGender: row.patient_gender ? String(row.patient_gender) : null,
      departmentName: row.department_name ? String(row.department_name) : null,
      checkedInAt: row.checked_in_at
        ? new Date(String(row.checked_in_at)).toISOString()
        : null,
      createdAt: new Date(String(row.created_at)),
    };
  }

  async findAppointmentByReference(referenceCode: string) {
    const apptRes = await this.pool.query(
      `SELECT a.appointment_id FROM appointments a
       WHERE UPPER(a.reference_code) = UPPER($1) LIMIT 1`,
      [referenceCode.trim()]
    );
    if (!apptRes.rowCount) return null;
    return this.findAppointmentWithQr(String(apptRes.rows[0].appointment_id));
  }

  async getPaymentEligibility(appointmentId: string) {
    const res = await this.pool.query<{
      deposit_required: boolean;
      deposit_paid: boolean;
    }>(
      `SELECT f.deposit_required,
              EXISTS (
                SELECT 1 FROM payments p
                WHERE p.appointment_id = a.appointment_id AND p.status = 'SUCCEEDED'
              ) AS deposit_paid
       FROM appointments a
       JOIN healthcare_facilities f ON f.facility_id = a.facility_id
       WHERE a.appointment_id = $1
       LIMIT 1`,
      [appointmentId]
    );
    if (!res.rowCount) return { depositRequired: false, depositPaid: false };
    return {
      depositRequired: Boolean(res.rows[0].deposit_required),
      depositPaid: Boolean(res.rows[0].deposit_paid),
    };
  }

  async findAppointmentWithQr(appointmentId: string) {
    const apptRes = await this.pool.query(
      `SELECT a.*, d.full_name AS doctor_name, f.name AS facility_name,
              p.full_name AS patient_name, dep.name AS department_name
       FROM appointments a
       JOIN doctors d ON d.doctor_id = a.doctor_id
       JOIN healthcare_facilities f ON f.facility_id = a.facility_id
       JOIN patients p ON p.patient_id = a.patient_id
       LEFT JOIN departments dep ON dep.department_id = d.department_id
       WHERE a.appointment_id = $1 LIMIT 1`,
      [appointmentId]
    );
    if (!apptRes.rowCount) return null;

    const qrRes = await this.pool.query(
      `SELECT * FROM qr_verification_records
       WHERE appointment_id = $1
       ORDER BY created_at DESC LIMIT 1`,
      [appointmentId]
    );

    const qrRow = qrRes.rowCount ? qrRes.rows[0] : null;
    return {
      appointment: this.mapAppointment(apptRes.rows[0]),
      qr: qrRow
        ? {
            qrId: String(qrRow.qr_id),
            appointmentId: String(qrRow.appointment_id),
            verifiedBy: qrRow.verified_by ? String(qrRow.verified_by) : null,
            tokenHash: String(qrRow.token_hash),
            signatureHmac: String(qrRow.signature_hmac),
            status: qrRow.status as QrStatus,
            expiresAt: new Date(String(qrRow.expires_at)),
            usedAt: qrRow.used_at ? new Date(String(qrRow.used_at)) : null,
          }
        : null,
    };
  }

  async createQrRecord(input: {
    appointmentId: string;
    tokenHash: string;
    signatureHmac: string;
    expiresAt: Date;
  }): Promise<QrVerificationRecord> {
    const res = await this.pool.query(
      `INSERT INTO qr_verification_records (appointment_id, token_hash, signature_hmac, expires_at)
       VALUES ($1, $2, $3, $4)
       RETURNING *`,
      [input.appointmentId, input.tokenHash, input.signatureHmac, input.expiresAt]
    );
    const r = res.rows[0];
    return {
      qrId: String(r.qr_id),
      appointmentId: String(r.appointment_id),
      verifiedBy: null,
      tokenHash: String(r.token_hash),
      signatureHmac: String(r.signature_hmac),
      status: r.status as QrStatus,
      expiresAt: new Date(String(r.expires_at)),
      usedAt: null,
    };
  }

  async executeCheckInTx(input: {
    appointmentId: string;
    facilityId: string;
    staffId: string;
    method: CheckInMethod;
    qrId?: string;
  }): Promise<CheckInRecord> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');

      if (input.qrId) {
        await client.query(
          `UPDATE qr_verification_records
           SET status = 'USED', verified_by = $2, used_at = NOW()
           WHERE qr_id = $1`,
          [input.qrId, input.staffId]
        );
      }

      const checkInRes = await client.query(
        `INSERT INTO check_in_records (appointment_id, facility_id, staff_id, check_in_method)
         VALUES ($1, $2, $3, $4)
         RETURNING *`,
        [input.appointmentId, input.facilityId, input.staffId, input.method]
      );

      await client.query(
        `UPDATE appointments SET status = 'Checked-In', updated_at = NOW() WHERE appointment_id = $1`,
        [input.appointmentId]
      );

      await client.query(
        `INSERT INTO appointment_status_history (appointment_id, from_status, to_status, changed_by, reason)
         VALUES ($1, 'Confirmed', 'Checked-In', $2, $3)`,
        [input.appointmentId, input.staffId, `Check-in via ${input.method}`]
      );

      await client.query(
        `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
         VALUES ($1, 'APPOINTMENT_CHECK_IN', 'APPOINTMENT', $2, $3)`,
        [
          input.staffId,
          input.appointmentId,
          JSON.stringify({ method: input.method }),
        ]
      );

      await client.query('COMMIT');
      const r = checkInRes.rows[0];
      return {
        checkInId: String(r.check_in_id),
        appointmentId: String(r.appointment_id),
        facilityId: String(r.facility_id),
        staffId: String(r.staff_id),
        checkInMethod: r.check_in_method as CheckInMethod,
        checkedInAt: new Date(String(r.checked_in_at)),
      };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async listDailyQueue(
    facilityId: string,
    dateYmd: string
  ): Promise<AppointmentRecord[]> {
    const res = await this.pool.query(
      `SELECT a.*, d.full_name AS doctor_name, f.name AS facility_name,
              p.full_name AS patient_name, p.gender AS patient_gender,
              dep.name AS department_name, ci.checked_in_at
       FROM appointments a
       JOIN doctors d ON d.doctor_id = a.doctor_id
       JOIN healthcare_facilities f ON f.facility_id = a.facility_id
       JOIN patients p ON p.patient_id = a.patient_id
       LEFT JOIN departments dep ON dep.department_id = d.department_id
       LEFT JOIN check_in_records ci ON ci.appointment_id = a.appointment_id
       WHERE a.facility_id = $1
         AND a.appointment_date = $2
         AND a.status IN ('Confirmed', 'Checked-In')
       ORDER BY a.start_time ASC`,
      [facilityId, dateYmd]
    );
    return res.rows.map((row) => ({
      ...this.mapAppointment(row),
      departmentName: row.department_name ? String(row.department_name) : null,
      checkedInAt: row.checked_in_at ? new Date(String(row.checked_in_at)).toISOString() : null,
    }));
  }

  async logSecurityAudit(input: {
    actorUserId: string;
    action: string;
    entityId: string;
    metadata: Record<string, unknown>;
  }): Promise<void> {
    await this.pool.query(
      `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
       VALUES ($1, $2, 'QR_VERIFICATION', $3, $4)`,
      [input.actorUserId, input.action, input.entityId, JSON.stringify(input.metadata)]
    );
  }
}
