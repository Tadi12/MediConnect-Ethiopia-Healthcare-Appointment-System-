import crypto from 'node:crypto';
import { Pool } from 'pg';
import { QrPayload, signQrPayload } from '../utils/qr';

export type SignedQrPayload = QrPayload & { hmac: string };

export type AppointmentStatus =
  | 'Pending'
  | 'Approved'
  | 'Confirmed'
  | 'Rejected'
  | 'Cancelled'
  | 'Checked-In'
  | 'Completed'
  | 'Missed'
  | 'Expired';

export type VisitType = 'INITIAL' | 'FOLLOW_UP';

export interface AppointmentRecord {
  appointmentId: string;
  patientId: string;
  doctorId: string;
  facilityId: string;
  slotId: string;
  referenceCode: string;
  idempotencyKey: string;
  appointmentDate: string;
  startTime: string;
  endTime: string;
  visitType: VisitType;
  reasonForVisit: string | null;
  rejectionReason: string | null;
  status: AppointmentStatus;
  qrTokenHash: string | null;
  qrPayload?: SignedQrPayload | null;
  createdAt: Date;
}

export interface ReviewRecord {
  reviewId: string;
  appointmentId: string;
  patientId: string;
  facilityId: string;
  doctorId: string;
  rating: number;
  comment: string | null;
  createdAt: Date;
}

export interface BookAppointmentInput {
  patientId: string;
  doctorId: string;
  facilityId: string;
  slotId: string;
  idempotencyKey: string;
  visitType: VisitType;
  reasonForVisit?: string;
}

export interface AppointmentRepository {
  findById(appointmentId: string): Promise<AppointmentRecord | null>;
  findByIdempotencyKey(key: string): Promise<AppointmentRecord | null>;
  findPatientIdByUserId(userId: string): Promise<string | null>;
  listMyAppointments(input: {
    userId: string;
    role: 'PATIENT' | 'DOCTOR';
    status?: AppointmentStatus;
    page: number;
    limit: number;
  }): Promise<{ items: AppointmentRecord[]; total: number }>;
  listStaffQueue?(input: {
    userId: string;
    role: 'DOCTOR' | 'FACILITY_ADMIN';
  }): Promise<AppointmentRecord[]>;
  bookAtomically(
    input: BookAppointmentInput,
    resolveOutcome: (ctx: {
      approvalPolicy: 'MANUAL' | 'AUTO_CONFIRM';
      slotStartUtc: Date;
      slotEndUtc: Date;
    }) => {
      status: 'Pending' | 'Confirmed';
      slotStatus: 'RESERVED' | 'BOOKED';
      referenceCode: string;
      qrTokenHash: string | null;
    }
  ): Promise<{ appointment: AppointmentRecord; deduplicated: boolean }>;
  updateStatus(input: {
    appointmentId: string;
    status: AppointmentStatus;
    rejectionReason?: string | null;
    releaseSlot?: boolean;
    qrTokenHash?: string | null;
    actorUserId: string;
  }): Promise<AppointmentRecord | null>;
  rescheduleAtomically(input: {
    appointmentId: string;
    newSlotId: string;
    newReferenceQrHash: string | null;
    actorUserId: string;
  }): Promise<AppointmentRecord>;
  expirePendingBefore(cutoffDate: Date): Promise<number>;
  createReview(input: {
    appointmentId: string;
    patientId: string;
    facilityId: string;
    doctorId: string;
    rating: number;
    comment?: string;
  }): Promise<ReviewRecord>;
  getFacilityCancelWindowHours(facilityId: string): Promise<number>;
}

export class PostgresAppointmentRepository implements AppointmentRepository {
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
      visitType: row.visit_type as VisitType,
      reasonForVisit: row.reason_for_visit ? String(row.reason_for_visit) : null,
      rejectionReason: row.rejection_reason ? String(row.rejection_reason) : null,
      status: row.status as AppointmentStatus,
      qrTokenHash: row.qr_token_hash ? String(row.qr_token_hash) : null,
      createdAt: new Date(String(row.created_at)),
    };
  }

  async findById(appointmentId: string): Promise<AppointmentRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM appointments WHERE appointment_id = $1 LIMIT 1`,
      [appointmentId]
    );
    return res.rowCount ? this.mapAppointment(res.rows[0]) : null;
  }

  async findByIdempotencyKey(key: string): Promise<AppointmentRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM appointments WHERE idempotency_key = $1 LIMIT 1`,
      [key]
    );
    return res.rowCount ? this.mapAppointment(res.rows[0]) : null;
  }

  async findPatientIdByUserId(userId: string): Promise<string | null> {
    const res = await this.pool.query<{ patient_id: string }>(
      `SELECT patient_id FROM patients WHERE user_id = $1 LIMIT 1`,
      [userId]
    );
    return res.rowCount ? res.rows[0].patient_id : null;
  }

  async listMyAppointments(input: {
    userId: string;
    role: 'PATIENT' | 'DOCTOR';
    status?: AppointmentStatus;
    page: number;
    limit: number;
  }) {
    const joinCol = input.role === 'PATIENT' ? 'p.user_id' : 'd.user_id';
    const joinTable =
      input.role === 'PATIENT'
        ? 'JOIN patients p ON p.patient_id = a.patient_id'
        : 'JOIN doctors d ON d.doctor_id = a.doctor_id';

    const params: unknown[] = [input.userId];
    const conds = [`${joinCol} = $1`];
    if (input.status) {
      params.push(input.status);
      conds.push(`a.status = $${params.length}`);
    }
    const where = conds.join(' AND ');

    const countRes = await this.pool.query<{ count: string }>(
      `SELECT COUNT(*)::text AS count FROM appointments a ${joinTable} WHERE ${where}`,
      params
    );
    const total = Number(countRes.rows[0]?.count ?? 0);

    const offset = (input.page - 1) * input.limit;
    params.push(input.limit, offset);
    const rowsRes = await this.pool.query(
      `SELECT a.*, q.signature_hmac AS qr_hmac, q.expires_at AS qr_expires_at
       FROM appointments a ${joinTable}
       LEFT JOIN qr_verification_records q
         ON q.appointment_id = a.appointment_id AND q.status = 'ACTIVE'
       WHERE ${where}
       ORDER BY a.appointment_date DESC, a.start_time DESC
       LIMIT $${params.length - 1} OFFSET $${params.length}`,
      params
    );
    return {
      items: rowsRes.rows.map((r) => {
        const appt = this.mapAppointment(r);
        if (r.qr_hmac && r.qr_expires_at) {
          appt.qrPayload = {
            appointmentId: appt.appointmentId,
            referenceCode: appt.referenceCode,
            patientId: appt.patientId,
            facilityId: appt.facilityId,
            exp: Math.floor(new Date(String(r.qr_expires_at)).getTime() / 1000),
            hmac: String(r.qr_hmac),
          };
        }
        return appt;
      }),
      total,
    };
  }

  async listStaffQueue(input: {
    userId: string;
    role: 'DOCTOR' | 'FACILITY_ADMIN';
  }): Promise<AppointmentRecord[]> {
    const res =
      input.role === 'DOCTOR'
        ? await this.pool.query(
            `SELECT a.* FROM appointments a
             JOIN doctors d ON d.doctor_id = a.doctor_id
             WHERE d.user_id = $1 AND a.status IN ('Pending', 'Checked-In')
             ORDER BY a.appointment_date ASC, a.start_time ASC`,
            [input.userId]
          )
        : await this.pool.query(
            `SELECT a.* FROM appointments a
             WHERE a.status IN ('Pending', 'Checked-In')
             ORDER BY a.appointment_date ASC, a.start_time ASC
             LIMIT 50`
          );
    return res.rows.map((r) => this.mapAppointment(r));
  }

  async bookAtomically(
    input: BookAppointmentInput,
    resolveOutcome: (ctx: {
      approvalPolicy: 'MANUAL' | 'AUTO_CONFIRM';
      slotStartUtc: Date;
      slotEndUtc: Date;
    }) => {
      status: 'Pending' | 'Confirmed';
      slotStatus: 'RESERVED' | 'BOOKED';
      referenceCode: string;
      qrTokenHash: string | null;
    }
  ): Promise<{ appointment: AppointmentRecord; deduplicated: boolean }> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');

      const dupRes = await client.query(
        `SELECT * FROM appointments WHERE idempotency_key = $1 LIMIT 1`,
        [input.idempotencyKey]
      );
      if (dupRes.rowCount && dupRes.rowCount > 0) {
        await client.query('COMMIT');
        return {
          appointment: this.mapAppointment(dupRes.rows[0]),
          deduplicated: true,
        };
      }

      const slotRes = await client.query(
        `SELECT s.*, f.approval_policy
         FROM appointment_slots s
         JOIN doctors d ON d.doctor_id = s.doctor_id
         JOIN healthcare_facilities f ON f.facility_id = d.facility_id
         WHERE s.slot_id = $1
         FOR UPDATE OF s`,
        [input.slotId]
      );
      if (!slotRes.rowCount) {
        throw new Error('SLOT_NOT_FOUND');
      }

      const slotRow = slotRes.rows[0];
      if (slotRow.status !== 'AVAILABLE') {
        throw new Error('SLOT_UNAVAILABLE');
      }

      const slotStartUtc = new Date(String(slotRow.slot_start_utc));
      const slotEndUtc = new Date(String(slotRow.slot_end_utc));
      if (slotStartUtc.getTime() <= Date.now()) {
        throw new Error('SLOT_IN_PAST');
      }

      const outcome = resolveOutcome({
        approvalPolicy: slotRow.approval_policy as 'MANUAL' | 'AUTO_CONFIRM',
        slotStartUtc,
        slotEndUtc,
      });

      await client.query(
        `UPDATE appointment_slots SET status = $2, version = version + 1 WHERE slot_id = $1`,
        [input.slotId, outcome.slotStatus]
      );

      const eatDate = new Date(slotStartUtc.getTime() + 3 * 3600_000)
        .toISOString()
        .slice(0, 10);
      const startTimeEat = new Date(slotStartUtc.getTime() + 3 * 3600_000)
        .toISOString()
        .slice(11, 16);
      const endTimeEat = new Date(slotEndUtc.getTime() + 3 * 3600_000)
        .toISOString()
        .slice(11, 16);

      const appointmentId = crypto.randomUUID();
      let signedPayload: SignedQrPayload | null = null;
      let qrTokenHash = outcome.qrTokenHash;

      if (outcome.status === 'Confirmed') {
        const exp = Math.floor(slotEndUtc.getTime() / 1000) + 24 * 3600;
        const payload = {
          appointmentId,
          referenceCode: outcome.referenceCode,
          patientId: input.patientId,
          facilityId: input.facilityId,
          exp,
        };
        const signed = signQrPayload(payload);
        qrTokenHash = signed.tokenHash;
        signedPayload = { ...payload, hmac: signed.hmac };
      }

      const apptRes = await client.query(
        `INSERT INTO appointments (
          appointment_id, patient_id, doctor_id, facility_id, slot_id, reference_code,
          idempotency_key, appointment_date, start_time, end_time,
          visit_type, reason_for_visit, status, qr_token_hash
        ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)
        RETURNING *`,
        [
          appointmentId,
          input.patientId,
          input.doctorId,
          input.facilityId,
          input.slotId,
          outcome.referenceCode,
          input.idempotencyKey,
          eatDate,
          startTimeEat,
          endTimeEat,
          input.visitType,
          input.reasonForVisit || null,
          outcome.status,
          qrTokenHash,
        ]
      );

      if (signedPayload && qrTokenHash) {
        await client.query(
          `INSERT INTO qr_verification_records (appointment_id, token_hash, signature_hmac, expires_at)
           VALUES ($1, $2, $3, $4)`,
          [
            appointmentId,
            qrTokenHash,
            signedPayload.hmac,
            new Date(signedPayload.exp * 1000),
          ]
        );
      }

      await client.query('COMMIT');
      const created = this.mapAppointment(apptRes.rows[0]);
      created.qrPayload = signedPayload;
      return {
        appointment: created,
        deduplicated: false,
      };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async updateStatus(input: {
    appointmentId: string;
    status: AppointmentStatus;
    rejectionReason?: string | null;
    releaseSlot?: boolean;
    qrTokenHash?: string | null;
    actorUserId: string;
  }): Promise<AppointmentRecord | null> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const res = await client.query(
        `UPDATE appointments
         SET status = $2,
             rejection_reason = COALESCE($3, rejection_reason),
             qr_token_hash = CASE WHEN $4::text IS NOT NULL THEN $4 ELSE qr_token_hash END,
             updated_at = NOW()
         WHERE appointment_id = $1
         RETURNING *`,
        [
          input.appointmentId,
          input.status,
          input.rejectionReason ?? null,
          input.qrTokenHash ?? null,
        ]
      );
      if (!res.rowCount) {
        await client.query('ROLLBACK');
        return null;
      }

      const appt = this.mapAppointment(res.rows[0]);
      if (input.releaseSlot) {
        await client.query(
          `UPDATE appointment_slots SET status = 'AVAILABLE', version = version + 1 WHERE slot_id = $1`,
          [appt.slotId]
        );
        await client.query(
          `UPDATE qr_verification_records SET status = 'REVOKED' WHERE appointment_id = $1 AND status = 'ACTIVE'`,
          [appt.appointmentId]
        );
      } else if (input.status === 'Confirmed') {
        await client.query(
          `UPDATE appointment_slots SET status = 'BOOKED', version = version + 1 WHERE slot_id = $1`,
          [appt.slotId]
        );
        const exp = Math.floor(Date.now() / 1000) + 48 * 3600;
        const payload = {
          appointmentId: appt.appointmentId,
          referenceCode: appt.referenceCode,
          patientId: appt.patientId,
          facilityId: appt.facilityId,
          exp,
        };
        const signed = signQrPayload(payload);
        await client.query(
          `UPDATE appointments SET qr_token_hash = $2 WHERE appointment_id = $1`,
          [appt.appointmentId, signed.tokenHash]
        );
        await client.query(
          `INSERT INTO qr_verification_records (appointment_id, token_hash, signature_hmac, expires_at)
           VALUES ($1, $2, $3, $4)`,
          [appt.appointmentId, signed.tokenHash, signed.hmac, new Date(exp * 1000)]
        );
        appt.qrTokenHash = signed.tokenHash;
        appt.qrPayload = { ...payload, hmac: signed.hmac };
      }

      await client.query(
        `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
         VALUES ($1, $2, 'APPOINTMENT', $3, $4)`,
        [
          input.actorUserId,
          `APPOINTMENT_${input.status.toUpperCase()}`,
          appt.appointmentId,
          JSON.stringify({ status: input.status }),
        ]
      );

      await client.query('COMMIT');
      return appt;
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async rescheduleAtomically(input: {
    appointmentId: string;
    newSlotId: string;
    newReferenceQrHash: string | null;
    actorUserId: string;
  }): Promise<AppointmentRecord> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const existingRes = await client.query(
        `SELECT * FROM appointments WHERE appointment_id = $1 FOR UPDATE`,
        [input.appointmentId]
      );
      if (!existingRes.rowCount) {
        throw new Error('APPOINTMENT_NOT_FOUND');
      }
      const oldAppt = this.mapAppointment(existingRes.rows[0]);

      const newSlotRes = await client.query(
        `SELECT * FROM appointment_slots WHERE slot_id = $1 FOR UPDATE`,
        [input.newSlotId]
      );
      if (!newSlotRes.rowCount || newSlotRes.rows[0].status !== 'AVAILABLE') {
        throw new Error('SLOT_UNAVAILABLE');
      }

      const newSlotStart = new Date(String(newSlotRes.rows[0].slot_start_utc));
      const newSlotEnd = new Date(String(newSlotRes.rows[0].slot_end_utc));

      await client.query(
        `UPDATE appointment_slots SET status = 'AVAILABLE', version = version + 1 WHERE slot_id = $1`,
        [oldAppt.slotId]
      );
      await client.query(
        `UPDATE appointment_slots SET status = 'BOOKED', version = version + 1 WHERE slot_id = $1`,
        [input.newSlotId]
      );

      const eatDate = new Date(newSlotStart.getTime() + 3 * 3600_000)
        .toISOString()
        .slice(0, 10);
      const startTimeEat = new Date(newSlotStart.getTime() + 3 * 3600_000)
        .toISOString()
        .slice(11, 16);
      const endTimeEat = new Date(newSlotEnd.getTime() + 3 * 3600_000)
        .toISOString()
        .slice(11, 16);

      const updatedRes = await client.query(
        `UPDATE appointments
         SET slot_id = $2, appointment_date = $3, start_time = $4, end_time = $5,
             qr_token_hash = $6, updated_at = NOW()
         WHERE appointment_id = $1
         RETURNING *`,
        [
          input.appointmentId,
          input.newSlotId,
          eatDate,
          startTimeEat,
          endTimeEat,
          input.newReferenceQrHash,
        ]
      );

      await client.query('COMMIT');
      return this.mapAppointment(updatedRes.rows[0]);
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async expirePendingBefore(cutoffDate: Date): Promise<number> {
    const res = await this.pool.query(
      `UPDATE appointments
       SET status = 'Expired', updated_at = NOW()
       WHERE status = 'Pending' AND created_at < $1`,
      [cutoffDate]
    );
    return res.rowCount ?? 0;
  }

  async createReview(input: {
    appointmentId: string;
    patientId: string;
    facilityId: string;
    doctorId: string;
    rating: number;
    comment?: string;
  }): Promise<ReviewRecord> {
    const res = await this.pool.query(
      `INSERT INTO reviews (appointment_id, patient_id, facility_id, doctor_id, rating, comment)
       VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING *`,
      [
        input.appointmentId,
        input.patientId,
        input.facilityId,
        input.doctorId,
        input.rating,
        input.comment || null,
      ]
    );
    const r = res.rows[0];
    return {
      reviewId: String(r.review_id),
      appointmentId: String(r.appointment_id),
      patientId: String(r.patient_id),
      facilityId: String(r.facility_id),
      doctorId: String(r.doctor_id),
      rating: Number(r.rating),
      comment: r.comment ? String(r.comment) : null,
      createdAt: new Date(String(r.created_at)),
    };
  }

  async getFacilityCancelWindowHours(facilityId: string): Promise<number> {
    const res = await this.pool.query<{ cancel_window_hours: number }>(
      `SELECT cancel_window_hours FROM healthcare_facilities WHERE facility_id = $1 LIMIT 1`,
      [facilityId]
    );
    return res.rowCount ? Number(res.rows[0].cancel_window_hours) : 2;
  }
}
