import { Pool, PoolClient } from 'pg';
import {
  AppointmentRecord,
  VisitType,
} from './appointment.repository';

export type WaitlistStatus =
  | 'Waiting'
  | 'Offered'
  | 'Accepted'
  | 'Declined'
  | 'Expired'
  | 'Cancelled';

export interface WaitlistEntryRecord {
  waitlistId: string;
  doctorId: string;
  facilityId: string;
  patientId: string;
  status: WaitlistStatus;
  visitType: VisitType;
  reasonForVisit: string | null;
  slotId: string | null;
  appointmentId: string | null;
  offeredAt: Date | null;
  offerExpiresAt: Date | null;
  respondedAt: Date | null;
  createdAt: Date;
  updatedAt: Date;
}

export interface WaitlistEntryDetail extends WaitlistEntryRecord {
  patientUserId: string | null;
  doctorName: string | null;
  facilityName: string | null;
  slotStartUtc: Date | null;
  slotEndUtc: Date | null;
}

export interface WaitlistOffer {
  entry: WaitlistEntryRecord;
  patientId: string;
  patientUserId: string;
  doctorId: string;
  facilityId: string;
  slotId: string;
  slotStartUtc: Date;
  slotEndUtc: Date;
  doctorName: string | null;
  facilityName: string | null;
  expiresAt: Date;
}

export interface CancelAndOfferResult {
  appointment: AppointmentRecord;
  offer: WaitlistOffer | null;
}

export interface OfferTransitionResult {
  entry: WaitlistEntryRecord;
  nextOffer: WaitlistOffer | null;
}

export interface AcceptOfferResult {
  entry: WaitlistEntryRecord;
  appointment: AppointmentRecord;
}

/** Default time a freed slot is held for the offered patient. */
export const WAITLIST_OFFER_TTL_MINUTES = 30;

/** Offers never run closer than this to the slot start. */
const OFFER_BUFFER_MS = 15 * 60_000;

export interface WaitlistRepository {
  join(input: {
    patientId: string;
    doctorId: string;
    facilityId: string;
    visitType: VisitType;
    reasonForVisit?: string | null;
  }): Promise<WaitlistEntryRecord>;
  findActiveByPatientAndDoctor(
    patientId: string,
    doctorId: string
  ): Promise<WaitlistEntryRecord | null>;
  listByPatient(patientId: string): Promise<WaitlistEntryDetail[]>;
  getById(waitlistId: string): Promise<WaitlistEntryDetail | null>;
  cancelConfirmedAndOfferNext(input: {
    appointmentId: string;
    actorUserId: string;
    reason?: string | null;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<CancelAndOfferResult>;
  declineOffer(input: {
    waitlistId: string;
    patientId: string;
    actorUserId: string;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<OfferTransitionResult>;
  leaveWaitlist(input: {
    waitlistId: string;
    patientId: string;
    actorUserId: string;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<OfferTransitionResult>;
  listExpiredOffers(
    now: Date,
    limit?: number
  ): Promise<WaitlistEntryRecord[]>;
  expireOfferAndOfferNext(input: {
    waitlistId: string;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<OfferTransitionResult | null>;
  acceptOffer(input: {
    waitlistId: string;
    patientId: string;
    actorUserId: string;
    referenceCode: string;
    idempotencyKey: string;
    now?: Date;
  }): Promise<AcceptOfferResult>;
}

function mapEntry(row: Record<string, unknown>): WaitlistEntryRecord {
  const dateOrNull = (v: unknown) =>
    v == null ? null : new Date(String(v));
  return {
    waitlistId: String(row.waitlist_id),
    doctorId: String(row.doctor_id),
    facilityId: String(row.facility_id),
    patientId: String(row.patient_id),
    status: row.status as WaitlistStatus,
    visitType: row.visit_type as VisitType,
    reasonForVisit: row.reason_for_visit
      ? String(row.reason_for_visit)
      : null,
    slotId: row.slot_id ? String(row.slot_id) : null,
    appointmentId: row.appointment_id ? String(row.appointment_id) : null,
    offeredAt: dateOrNull(row.offered_at),
    offerExpiresAt: dateOrNull(row.offer_expires_at),
    respondedAt: dateOrNull(row.responded_at),
    createdAt: new Date(String(row.created_at)),
    updatedAt: new Date(String(row.updated_at)),
  };
}

function mapDetail(row: Record<string, unknown>): WaitlistEntryDetail {
  return {
    ...mapEntry(row),
    patientUserId: row.patient_user_id ? String(row.patient_user_id) : null,
    doctorName: row.doctor_name ? String(row.doctor_name) : null,
    facilityName: row.facility_name ? String(row.facility_name) : null,
    slotStartUtc: row.slot_start_utc
      ? new Date(String(row.slot_start_utc))
      : null,
    slotEndUtc: row.slot_end_utc ? new Date(String(row.slot_end_utc)) : null,
  };
}

/** Mirrors PostgresAppointmentRepository.mapAppointment for RETURNING * rows. */
function mapAppointment(row: Record<string, unknown>): AppointmentRecord {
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
    consultationMode:
      (row.consultation_mode as AppointmentRecord['consultationMode']) ??
      'IN_PERSON',
    reasonForVisit: row.reason_for_visit ? String(row.reason_for_visit) : null,
    consultationSummary: row.consultation_summary
      ? String(row.consultation_summary)
      : null,
    followUpRecommendation: row.follow_up_recommendation
      ? (String(row.follow_up_recommendation) as
          | 'NONE'
          | '2_WEEKS'
          | '1_MONTH')
      : null,
    rejectionReason: row.rejection_reason
      ? String(row.rejection_reason)
      : null,
    status: row.status as AppointmentRecord['status'],
    qrTokenHash: row.qr_token_hash ? String(row.qr_token_hash) : null,
    doctorName: row.doctor_name ? String(row.doctor_name) : null,
    facilityName: row.facility_name ? String(row.facility_name) : null,
    patientName: row.patient_name ? String(row.patient_name) : null,
    patientPhone: row.patient_phone ? String(row.patient_phone) : null,
    patientGender: row.patient_gender ? String(row.patient_gender) : null,
    patientAge: row.patient_age == null ? null : Number(row.patient_age),
    departmentName: row.department_name ? String(row.department_name) : null,
    checkedInAt: row.checked_in_at
      ? new Date(String(row.checked_in_at)).toISOString()
      : null,
    cancelledBy: row.cancelled_by ? String(row.cancelled_by) : null,
    cancelledAt: row.cancelled_at
      ? new Date(String(row.cancelled_at)).toISOString()
      : null,
    cancellationReason: row.cancellation_reason
      ? String(row.cancellation_reason)
      : null,
    createdAt: new Date(String(row.created_at)),
  };
}

function offerExpiry(
  now: Date,
  slotStartUtc: Date,
  offerTtlMinutes: number
): Date | null {
  const ttlMs = Math.max(1, Math.trunc(offerTtlMinutes)) * 60_000;
  const expiry = new Date(
    Math.min(now.getTime() + ttlMs, slotStartUtc.getTime() - OFFER_BUFFER_MS)
  );
  return expiry.getTime() > now.getTime() ? expiry : null;
}

const DETAIL_SELECT = `
  SELECT w.*, pat.user_id AS patient_user_id,
         d.full_name AS doctor_name, f.name AS facility_name,
         s.slot_start_utc, s.slot_end_utc
  FROM waitlist_entries w
  JOIN patients pat ON pat.patient_id = w.patient_id
  JOIN doctors d ON d.doctor_id = w.doctor_id
  JOIN healthcare_facilities f ON f.facility_id = w.facility_id
  LEFT JOIN appointment_slots s ON s.slot_id = w.slot_id
`;

export class PostgresWaitlistRepository implements WaitlistRepository {
  constructor(private readonly pool: Pool) {}

  async join(input: {
    patientId: string;
    doctorId: string;
    facilityId: string;
    visitType: VisitType;
    reasonForVisit?: string | null;
  }): Promise<WaitlistEntryRecord> {
    const doctorRes = await this.pool.query(
      `SELECT d.doctor_id
       FROM doctors d
       JOIN healthcare_facilities f ON f.facility_id = d.facility_id
       WHERE d.doctor_id = $1 AND d.facility_id = $2 AND d.is_active = TRUE
         AND f.is_active = TRUE
       LIMIT 1`,
      [input.doctorId, input.facilityId]
    );
    if (!doctorRes.rowCount) {
      throw new Error('DOCTOR_NOT_FOUND');
    }
    const res = await this.pool.query(
      `INSERT INTO waitlist_entries
         (doctor_id, facility_id, patient_id, status, visit_type, reason_for_visit)
       VALUES ($1, $2, $3, 'Waiting', $4, $5)
       RETURNING *`,
      [
        input.doctorId,
        input.facilityId,
        input.patientId,
        input.visitType,
        input.reasonForVisit || null,
      ]
    );
    return mapEntry(res.rows[0]);
  }

  async findActiveByPatientAndDoctor(
    patientId: string,
    doctorId: string
  ): Promise<WaitlistEntryRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM waitlist_entries
       WHERE patient_id = $1 AND doctor_id = $2
         AND status IN ('Waiting', 'Offered')
       ORDER BY created_at ASC
       LIMIT 1`,
      [patientId, doctorId]
    );
    return res.rowCount ? mapEntry(res.rows[0]) : null;
  }

  async listByPatient(patientId: string): Promise<WaitlistEntryDetail[]> {
    const res = await this.pool.query(
      `${DETAIL_SELECT}
       WHERE w.patient_id = $1
       ORDER BY CASE WHEN w.status = 'Offered' THEN 0 ELSE 1 END,
                w.created_at DESC`,
      [patientId]
    );
    return res.rows.map((r) => mapDetail(r));
  }

  async getById(waitlistId: string): Promise<WaitlistEntryDetail | null> {
    const res = await this.pool.query(
      `${DETAIL_SELECT} WHERE w.waitlist_id = $1 LIMIT 1`,
      [waitlistId]
    );
    return res.rowCount ? mapDetail(res.rows[0]) : null;
  }

  private async offerNextInTx(
    client: PoolClient,
    args: {
      doctorId: string;
      facilityId: string;
      slotId: string;
      slotStartUtc: Date;
      slotEndUtc: Date;
      doctorName: string | null;
      facilityName: string | null;
      excludedPatientId?: string | null;
      now: Date;
      offerTtlMinutes: number;
    }
  ): Promise<WaitlistOffer | null> {
    const expiresAt = offerExpiry(
      args.now,
      args.slotStartUtc,
      args.offerTtlMinutes
    );
    if (!expiresAt) return null;

    const res = await client.query(
      `SELECT w.*, pat.user_id AS patient_user_id
       FROM waitlist_entries w
       JOIN patients pat ON pat.patient_id = w.patient_id
       WHERE w.doctor_id = $1 AND w.facility_id = $2
         AND w.status = 'Waiting'
         AND ($3::uuid IS NULL OR w.patient_id <> $3)
         AND NOT EXISTS (
           SELECT 1 FROM appointments a
           JOIN appointment_slots s ON s.slot_id = a.slot_id
           WHERE a.patient_id = w.patient_id
             AND a.doctor_id = w.doctor_id
             AND a.status IN ('Pending', 'Approved', 'Confirmed', 'Checked-In')
             AND s.slot_start_utc > $4
         )
       ORDER BY w.created_at ASC, w.waitlist_id ASC
       LIMIT 1
       FOR UPDATE OF w SKIP LOCKED`,
      [
        args.doctorId,
        args.facilityId,
        args.excludedPatientId ?? null,
        args.now,
      ]
    );
    if (!res.rowCount) return null;

    const updatedRes = await client.query(
      `UPDATE waitlist_entries
       SET status = 'Offered', slot_id = $2, offered_at = $3,
           offer_expires_at = $4, updated_at = $3
       WHERE waitlist_id = $1
       RETURNING *`,
      [res.rows[0].waitlist_id, args.slotId, args.now, expiresAt]
    );
    return {
      entry: mapEntry(updatedRes.rows[0]),
      patientId: String(res.rows[0].patient_id),
      patientUserId: String(res.rows[0].patient_user_id),
      doctorId: args.doctorId,
      facilityId: args.facilityId,
      slotId: args.slotId,
      slotStartUtc: args.slotStartUtc,
      slotEndUtc: args.slotEndUtc,
      doctorName: args.doctorName,
      facilityName: args.facilityName,
      expiresAt,
    };
  }

  private async releaseSlotInTx(
    client: PoolClient,
    slotId: string
  ): Promise<void> {
    await client.query(
      `UPDATE appointment_slots
       SET status = 'AVAILABLE', version = version + 1
       WHERE slot_id = $1`,
      [slotId]
    );
  }

  private async transitionOfferInTx(
    client: PoolClient,
    entry: WaitlistEntryRecord,
    terminalStatus: 'Declined' | 'Expired' | 'Cancelled',
    now: Date,
    offerTtlMinutes: number
  ): Promise<OfferTransitionResult> {
    const updatedRes = await client.query(
      `UPDATE waitlist_entries
       SET status = $2, responded_at = $3, updated_at = $3
       WHERE waitlist_id = $1
       RETURNING *`,
      [entry.waitlistId, terminalStatus, now]
    );
    const updated = mapEntry(updatedRes.rows[0]);

    let nextOffer: WaitlistOffer | null = null;
    if (entry.slotId) {
      const slotRes = await client.query(
        `SELECT s.*, d.full_name AS doctor_name, f.name AS facility_name
         FROM appointment_slots s
         JOIN doctors d ON d.doctor_id = s.doctor_id
         JOIN healthcare_facilities f ON f.facility_id = d.facility_id
         WHERE s.slot_id = $1
         FOR UPDATE OF s`,
        [entry.slotId]
      );
      if (slotRes.rowCount) {
        const slot = slotRes.rows[0];
        nextOffer = await this.offerNextInTx(client, {
          doctorId: entry.doctorId,
          facilityId: entry.facilityId,
          slotId: entry.slotId,
          slotStartUtc: new Date(String(slot.slot_start_utc)),
          slotEndUtc: new Date(String(slot.slot_end_utc)),
          doctorName: slot.doctor_name ? String(slot.doctor_name) : null,
          facilityName: slot.facility_name
            ? String(slot.facility_name)
            : null,
          excludedPatientId: entry.patientId,
          now,
          offerTtlMinutes,
        });
        if (!nextOffer) {
          await this.releaseSlotInTx(client, entry.slotId);
        }
      }
    }
    return { entry: updated, nextOffer };
  }

  private async auditInTx(
    client: PoolClient,
    args: {
      actorUserId: string | null;
      action: string;
      entityType: string;
      entityId: string;
      metadata: Record<string, unknown>;
    }
  ): Promise<void> {
    await client.query(
      `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
       VALUES ($1, $2, $3, $4, $5)`,
      [
        args.actorUserId,
        args.action,
        args.entityType,
        args.entityId,
        JSON.stringify(args.metadata),
      ]
    );
  }

  async cancelConfirmedAndOfferNext(input: {
    appointmentId: string;
    actorUserId: string;
    reason?: string | null;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<CancelAndOfferResult> {
    const now = input.now ?? new Date();
    const offerTtlMinutes =
      input.offerTtlMinutes ?? WAITLIST_OFFER_TTL_MINUTES;
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const apptRes = await client.query(
        `SELECT * FROM appointments WHERE appointment_id = $1 FOR UPDATE`,
        [input.appointmentId]
      );
      if (!apptRes.rowCount) throw new Error('APPOINTMENT_NOT_FOUND');
      const appt = mapAppointment(apptRes.rows[0]);
      if (appt.status !== 'Confirmed') {
        throw new Error('WAITLIST_REQUIRES_CONFIRMED');
      }

      const updatedRes = await client.query(
        `UPDATE appointments
         SET status = 'Cancelled', qr_token_hash = NULL,
             cancelled_by = $2, cancelled_at = NOW(),
             cancellation_reason = $3, updated_at = NOW()
         WHERE appointment_id = $1
         RETURNING *`,
        [input.appointmentId, input.actorUserId, input.reason ?? null]
      );
      await client.query(
        `UPDATE qr_verification_records SET status = 'REVOKED'
         WHERE appointment_id = $1 AND status = 'ACTIVE'`,
        [input.appointmentId]
      );
      await client.query(
        `INSERT INTO appointment_status_history (appointment_id, from_status, to_status, changed_by, reason)
         VALUES ($1, $2::appointment_status, 'Cancelled'::appointment_status, $3, $4)`,
        [input.appointmentId, appt.status, input.actorUserId, input.reason ?? null]
      );
      await client.query(
        `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
         VALUES ($1, 'APPOINTMENT_CANCELLED', 'APPOINTMENT', $2, $3)`,
        [
          input.actorUserId,
          input.appointmentId,
          JSON.stringify({
            status: 'Cancelled',
            ...(input.reason ? { cancellationReason: input.reason } : {}),
          }),
        ]
      );

      const slotRes = await client.query(
        `SELECT s.*, d.full_name AS doctor_name, f.name AS facility_name
         FROM appointment_slots s
         JOIN doctors d ON d.doctor_id = s.doctor_id
         JOIN healthcare_facilities f ON f.facility_id = d.facility_id
         WHERE s.slot_id = $1
         FOR UPDATE OF s`,
        [appt.slotId]
      );
      let offer: WaitlistOffer | null = null;
      if (slotRes.rowCount) {
        const slot = slotRes.rows[0];
        offer = await this.offerNextInTx(client, {
          doctorId: appt.doctorId,
          facilityId: appt.facilityId,
          slotId: appt.slotId,
          slotStartUtc: new Date(String(slot.slot_start_utc)),
          slotEndUtc: new Date(String(slot.slot_end_utc)),
          doctorName: slot.doctor_name ? String(slot.doctor_name) : null,
          facilityName: slot.facility_name
            ? String(slot.facility_name)
            : null,
          excludedPatientId: appt.patientId,
          now,
          offerTtlMinutes,
        });
        if (!offer) {
          await this.releaseSlotInTx(client, appt.slotId);
        }
      }

      await this.auditInTx(client, {
        actorUserId: input.actorUserId,
        action: 'APPOINTMENT_CANCELLED',
        entityType: 'APPOINTMENT',
        entityId: appt.appointmentId,
        metadata: {
          status: 'Cancelled',
          waitlistOffered: offer !== null,
          waitlistId: offer?.entry.waitlistId ?? null,
        },
      });
      if (offer) {
        await this.auditInTx(client, {
          actorUserId: input.actorUserId,
          action: 'WAITLIST_OFFERED',
          entityType: 'WAITLIST_ENTRY',
          entityId: offer.entry.waitlistId,
          metadata: {
            slotId: offer.slotId,
            appointmentId: appt.appointmentId,
            expiresAt: offer.expiresAt.toISOString(),
          },
        });
      }

      await client.query('COMMIT');
      return {
        appointment: mapAppointment(updatedRes.rows[0]),
        offer,
      };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async declineOffer(input: {
    waitlistId: string;
    patientId: string;
    actorUserId: string;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<OfferTransitionResult> {
    const now = input.now ?? new Date();
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const entry = await this.lockEntry(client, input.waitlistId);
      if (entry.patientId !== input.patientId) {
        throw new Error('WAITLIST_FORBIDDEN');
      }
      if (entry.status !== 'Offered') {
        throw new Error('WAITLIST_OFFER_NOT_ACTIVE');
      }
      const result = await this.transitionOfferInTx(
        client,
        entry,
        'Declined',
        now,
        input.offerTtlMinutes ?? WAITLIST_OFFER_TTL_MINUTES
      );
      await this.auditInTx(client, {
        actorUserId: input.actorUserId,
        action: 'WAITLIST_DECLINED',
        entityType: 'WAITLIST_ENTRY',
        entityId: entry.waitlistId,
        metadata: {
          nextWaitlistId: result.nextOffer?.entry.waitlistId ?? null,
        },
      });
      await client.query('COMMIT');
      return result;
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async leaveWaitlist(input: {
    waitlistId: string;
    patientId: string;
    actorUserId: string;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<OfferTransitionResult> {
    const now = input.now ?? new Date();
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const entry = await this.lockEntry(client, input.waitlistId);
      if (entry.patientId !== input.patientId) {
        throw new Error('WAITLIST_FORBIDDEN');
      }
      if (entry.status !== 'Waiting' && entry.status !== 'Offered') {
        throw new Error('WAITLIST_NOT_ACTIVE');
      }
      let result: OfferTransitionResult;
      if (entry.status === 'Offered') {
        result = await this.transitionOfferInTx(
          client,
          entry,
          'Cancelled',
          now,
          input.offerTtlMinutes ?? WAITLIST_OFFER_TTL_MINUTES
        );
      } else {
        const updatedRes = await client.query(
          `UPDATE waitlist_entries
           SET status = 'Cancelled', responded_at = $2, updated_at = $2
           WHERE waitlist_id = $1
           RETURNING *`,
          [entry.waitlistId, now]
        );
        result = { entry: mapEntry(updatedRes.rows[0]), nextOffer: null };
      }
      await this.auditInTx(client, {
        actorUserId: input.actorUserId,
        action: 'WAITLIST_LEFT',
        entityType: 'WAITLIST_ENTRY',
        entityId: entry.waitlistId,
        metadata: {
          nextWaitlistId: result.nextOffer?.entry.waitlistId ?? null,
        },
      });
      await client.query('COMMIT');
      return result;
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async listExpiredOffers(
    now: Date,
    limit = 100
  ): Promise<WaitlistEntryRecord[]> {
    const res = await this.pool.query(
      `SELECT * FROM waitlist_entries
       WHERE status = 'Offered' AND offer_expires_at IS NOT NULL
         AND offer_expires_at <= $1
       ORDER BY offer_expires_at ASC
       LIMIT $2`,
      [now, Math.max(1, Math.trunc(limit))]
    );
    return res.rows.map((r) => mapEntry(r));
  }

  async expireOfferAndOfferNext(input: {
    waitlistId: string;
    offerTtlMinutes?: number;
    now?: Date;
  }): Promise<OfferTransitionResult | null> {
    const now = input.now ?? new Date();
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const res = await client.query(
        `SELECT * FROM waitlist_entries WHERE waitlist_id = $1 FOR UPDATE`,
        [input.waitlistId]
      );
      if (!res.rowCount) {
        await client.query('ROLLBACK');
        return null;
      }
      const entry = mapEntry(res.rows[0]);
      if (
        entry.status !== 'Offered' ||
        !entry.offerExpiresAt ||
        entry.offerExpiresAt.getTime() > now.getTime()
      ) {
        await client.query('ROLLBACK');
        return null;
      }
      const result = await this.transitionOfferInTx(
        client,
        entry,
        'Expired',
        now,
        input.offerTtlMinutes ?? WAITLIST_OFFER_TTL_MINUTES
      );
      await this.auditInTx(client, {
        actorUserId: null,
        action: 'WAITLIST_EXPIRED',
        entityType: 'WAITLIST_ENTRY',
        entityId: entry.waitlistId,
        metadata: {
          nextWaitlistId: result.nextOffer?.entry.waitlistId ?? null,
        },
      });
      await client.query('COMMIT');
      return result;
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async acceptOffer(input: {
    waitlistId: string;
    patientId: string;
    actorUserId: string;
    referenceCode: string;
    idempotencyKey: string;
    now?: Date;
  }): Promise<AcceptOfferResult> {
    const now = input.now ?? new Date();
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const entry = await this.lockEntry(client, input.waitlistId);
      if (entry.patientId !== input.patientId) {
        throw new Error('WAITLIST_FORBIDDEN');
      }
      if (entry.status !== 'Offered') {
        throw new Error('WAITLIST_OFFER_NOT_ACTIVE');
      }
      if (
        !entry.offerExpiresAt ||
        entry.offerExpiresAt.getTime() <= now.getTime()
      ) {
        throw new Error('WAITLIST_OFFER_EXPIRED');
      }
      if (!entry.slotId) throw new Error('SLOT_NOT_FOUND');

      const slotRes = await client.query(
        `SELECT s.*, d.is_active AS doctor_active,
                dep.is_active AS department_active
         FROM appointment_slots s
         JOIN doctors d ON d.doctor_id = s.doctor_id
         JOIN departments dep ON dep.department_id = d.department_id
         WHERE s.slot_id = $1
         FOR UPDATE OF s`,
        [entry.slotId]
      );
      if (!slotRes.rowCount) throw new Error('SLOT_NOT_FOUND');
      const slot = slotRes.rows[0];
      // The slot stays BOOKED while held for the offer; anything else means
      // the hold was released underneath us.
      if (String(slot.status) !== 'BOOKED') {
        throw new Error('SLOT_UNAVAILABLE');
      }
      if (!slot.doctor_active) throw new Error('DOCTOR_INACTIVE');
      if (!slot.department_active) {
        throw new Error('DEPARTMENT_INACTIVE');
      }

      const slotStartUtc = new Date(String(slot.slot_start_utc));
      const slotEndUtc = new Date(String(slot.slot_end_utc));
      const eatDate = new Date(slotStartUtc.getTime() + 3 * 3600_000)
        .toISOString()
        .slice(0, 10);
      const startTimeEat = new Date(slotStartUtc.getTime() + 3 * 3600_000)
        .toISOString()
        .slice(11, 16);
      const endTimeEat = new Date(slotEndUtc.getTime() + 3 * 3600_000)
        .toISOString()
        .slice(11, 16);

      const apptRes = await client.query(
        `INSERT INTO appointments (
           patient_id, doctor_id, facility_id, slot_id, reference_code,
           idempotency_key, appointment_date, start_time, end_time,
           visit_type, reason_for_visit, status, qr_token_hash
         ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, 'Pending', NULL)
         RETURNING *`,
        [
          entry.patientId,
          entry.doctorId,
          entry.facilityId,
          entry.slotId,
          input.referenceCode,
          input.idempotencyKey,
          eatDate,
          startTimeEat,
          endTimeEat,
          entry.visitType,
          entry.reasonForVisit,
        ]
      );

      const updatedRes = await client.query(
        `UPDATE waitlist_entries
         SET status = 'Accepted', appointment_id = $2,
             responded_at = $3, updated_at = $3
         WHERE waitlist_id = $1
         RETURNING *`,
        [entry.waitlistId, apptRes.rows[0].appointment_id, now]
      );

      await this.auditInTx(client, {
        actorUserId: input.actorUserId,
        action: 'WAITLIST_ACCEPTED',
        entityType: 'WAITLIST_ENTRY',
        entityId: entry.waitlistId,
        metadata: { appointmentId: String(apptRes.rows[0].appointment_id) },
      });

      await client.query('COMMIT');
      return {
        entry: mapEntry(updatedRes.rows[0]),
        appointment: mapAppointment(apptRes.rows[0]),
      };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  private async lockEntry(
    client: PoolClient,
    waitlistId: string
  ): Promise<WaitlistEntryRecord> {
    const res = await client.query(
      `SELECT * FROM waitlist_entries WHERE waitlist_id = $1 FOR UPDATE`,
      [waitlistId]
    );
    if (!res.rowCount) throw new Error('WAITLIST_ENTRY_NOT_FOUND');
    return mapEntry(res.rows[0]);
  }
}
