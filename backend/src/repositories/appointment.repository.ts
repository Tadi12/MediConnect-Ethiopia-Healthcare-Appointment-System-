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
  | 'In-Consultation'
  | 'Completed'
  | 'Missed'
  | 'Expired';

export type RescheduleRequestStatus =
  | 'Pending'
  | 'Approved'
  | 'Rejected'
  | 'Cancelled';

export interface RescheduleRequestRecord {
  requestId: string;
  appointmentId: string;
  oldSlotId: string;
  newSlotId: string;
  status: RescheduleRequestStatus;
  reason?: string | null;
  requestedBy?: string | null;
  respondedBy?: string | null;
  requestedAt: Date;
  respondedAt: Date | null;
  cancelledAt?: Date | null;
  rejectionReason: string | null;
  createdAt: Date;
  updatedAt: Date;
}

export interface PendingRescheduleRequest {
  requestId: string;
  appointmentId: string;
  referenceCode: string;
  patientId: string;
  patientName: string | null;
  patientPhone: string | null;
  oldSlotId: string;
  oldSlotStartUtc: Date;
  oldSlotEndUtc: Date;
  newSlotId: string;
  newSlotStartUtc: Date;
  newSlotEndUtc: Date;
  requestedAt: Date;
  status: RescheduleRequestStatus;
  respondedAt: Date | null;
  rejectionReason: string | null;
}

export type VisitType = 'INITIAL' | 'FOLLOW_UP';

export type ConsultationMode = 'IN_PERSON' | 'VIDEO';

export type SupportedLanguage = 'en' | 'am' | 'om' | 'ti';

export interface ReminderAppointmentRecord {
  appointmentId: string;
  referenceCode: string;
  patientUserId: string;
  patientName: string | null;
  preferredLang: SupportedLanguage;
  doctorName: string | null;
  facilityName: string | null;
  slotStartUtc: Date;
}

export type ReminderKind = '24h' | '2h';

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
  consultationMode: ConsultationMode;
  reasonForVisit: string | null;
  consultationSummary?: string | null;
  followUpRecommendation?: 'NONE' | '2_WEEKS' | '1_MONTH' | null;
  rejectionReason: string | null;
  status: AppointmentStatus;
  qrTokenHash: string | null;
  qrPayload?: SignedQrPayload | null;
  doctorName?: string | null;
  facilityName?: string | null;
  patientName?: string | null;
  patientPhone?: string | null;
  patientGender?: string | null;
  patientAge?: number | null;
  departmentName?: string | null;
  depositRequired?: boolean;
  depositAmountEtb?: number;
  depositPaid?: boolean;
  dependentId?: string | null;
  dependentName?: string | null;
  dependentRelationship?: string | null;
  checkedInAt?: string | null;
  approvedBy?: string | null;
  approvedAt?: string | null;
  rejectedBy?: string | null;
  rejectedAt?: string | null;
  cancelledBy?: string | null;
  cancelledAt?: string | null;
  cancellationReason?: string | null;
  consultationStartedAt?: string | null;
  consultationCompletedAt?: string | null;
    rescheduleRequestCount?: number;
  approvalPolicy?: 'MANUAL' | 'AUTO_CONFIRM';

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
  consultationMode?: ConsultationMode;
  reasonForVisit?: string;
  dependentId?: string | null;
}

export interface AppointmentQueueStatus {
  appointmentId: string;
  status: AppointmentStatus;
  queuePosition: number | null;
  checkedInAhead: number;
  avgConsultationMinutes: number;
  estimatedWaitMinutes: number;
  checkedInAt: string | null;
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
  findDoctorUserIdByDoctorId?(doctorId: string): Promise<string | null>;
  findPatientUserIdByPatientId?(patientId: string): Promise<string | null>;
  findFacilityReceptionistUserIds?(facilityId: string): Promise<string[]>;
  listReceptionAppointments?(input: {
    facilityId: string;
    status?: AppointmentStatus;
    date?: string;
    q?: string;
    page?: number;
    limit?: number;
  }): Promise<{ items: AppointmentRecord[]; total: number }>;
  nextReferenceCode?(): Promise<string>;
  listDoctorQueue?(input: {
    userId: string;
    status?: AppointmentStatus;
    date?: string;
    visitType?: VisitType;
    q?: string;
  }): Promise<AppointmentRecord[]>;
  listFacilityMonitor?(input: {
    adminUserId: string;
    doctorId?: string;
    departmentId?: string;
    date?: string;
    status?: AppointmentStatus;
    q?: string;
  }): Promise<{
    counts: Record<string, number>;
    items: AppointmentRecord[];
  }>;
  expirePendingNow?(): Promise<number>;
  getQueueStatus?(appointmentId: string): Promise<AppointmentQueueStatus | null>;
  listDueReminders?(input: {
    fromUtc: Date;
    toUtc: Date;
    kind: ReminderKind;
  }): Promise<ReminderAppointmentRecord[]>;
  markReminderSent?(appointmentId: string, kind: ReminderKind): Promise<void>;
  markConfirmedAsMissed?(graceMinutes: number): Promise<number>;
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
    cancellationReason?: string | null;
    releaseSlot?: boolean;
    qrTokenHash?: string | null;
    consultationSummary?: string | null;
    followUpRecommendation?: 'NONE' | '2_WEEKS' | '1_MONTH' | null;
    actorUserId: string;
  }): Promise<AppointmentRecord | null>;
  rescheduleAtomically(input: {
    appointmentId: string;
    newSlotId: string;
    actorUserId: string;
    nextStatus?: AppointmentStatus;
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
  getFacilityRescheduleWindowHours?(facilityId: string): Promise<number>;
  getFacilityNoShowPolicy(facilityId: string): Promise<{
    threshold: number | null;
    windowHours: number | null;
  }>;
  findNoShowCooldownUntil(input: {
    patientId: string;
    facilityId: string;
    windowHours: number;
    threshold: number;
  }): Promise<Date | null>;
  createRescheduleRequest(input: {
    appointmentId: string;
    oldSlotId: string;
    newSlotId: string;
    reason?: string | null;
    requestedBy?: string | null;
  }): Promise<RescheduleRequestRecord>;
  getRescheduleRequest(requestId: string): Promise<RescheduleRequestRecord | null>;
  countSubmittedRescheduleRequests?(appointmentId: string): Promise<number>;
  cancelRescheduleRequest?(
    requestId: string,
    appointmentId: string,
    actorUserId: string
  ): Promise<RescheduleRequestRecord>;
  listRescheduleRequestsForFacility?(
    facilityId: string,
    status?: RescheduleRequestStatus
  ): Promise<PendingRescheduleRequest[]>;
  getFacilityDirectRescheduleEnabled?(facilityId: string): Promise<boolean>;
  approveRescheduleRequest(requestId: string, actorUserId: string): Promise<RescheduleRequestRecord>;
  rejectRescheduleRequest(requestId: string, actorUserId: string, rejectionReason: string | null): Promise<RescheduleRequestRecord>;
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
      consultationMode:
        (row.consultation_mode as ConsultationMode) ?? 'IN_PERSON',
      reasonForVisit: row.reason_for_visit ? String(row.reason_for_visit) : null,
      consultationSummary: row.consultation_summary
        ? String(row.consultation_summary)
        : null,
      followUpRecommendation: row.follow_up_recommendation
        ? (String(row.follow_up_recommendation) as 'NONE' | '2_WEEKS' | '1_MONTH')
        : null,
      rejectionReason: row.rejection_reason ? String(row.rejection_reason) : null,
      status: row.status as AppointmentStatus,
      qrTokenHash: row.qr_token_hash ? String(row.qr_token_hash) : null,
      doctorName: row.doctor_name ? String(row.doctor_name) : null,
      facilityName: row.facility_name ? String(row.facility_name) : null,
      patientName: row.patient_name ? String(row.patient_name) : null,
      patientPhone: row.patient_phone ? String(row.patient_phone) : null,
      patientGender: row.patient_gender ? String(row.patient_gender) : null,
      patientAge: row.patient_age == null ? null : Number(row.patient_age),
      departmentName: row.department_name ? String(row.department_name) : null,
      depositRequired:
        row.facility_deposit_required == null
          ? undefined
          : Boolean(row.facility_deposit_required),
      depositAmountEtb:
        row.doctor_fee_etb == null ? undefined : Number(row.doctor_fee_etb),
      depositPaid:
        row.deposit_paid == null ? undefined : Boolean(row.deposit_paid),
      dependentId: row.dependent_id ? String(row.dependent_id) : null,
      dependentName: row.dependent_name ? String(row.dependent_name) : null,
      dependentRelationship: row.dependent_relationship
        ? String(row.dependent_relationship)
        : null,
      checkedInAt: row.checked_in_at
        ? new Date(String(row.checked_in_at)).toISOString()
        : null,
      approvedBy: row.approved_by ? String(row.approved_by) : null,
      approvedAt: row.approved_at ? new Date(String(row.approved_at)).toISOString() : null,
      rejectedBy: row.rejected_by ? String(row.rejected_by) : null,
      rejectedAt: row.rejected_at ? new Date(String(row.rejected_at)).toISOString() : null,
      cancelledBy: row.cancelled_by ? String(row.cancelled_by) : null,
      cancelledAt: row.cancelled_at ? new Date(String(row.cancelled_at)).toISOString() : null,
      cancellationReason: row.cancellation_reason
        ? String(row.cancellation_reason)
        : null,
      consultationStartedAt: row.consultation_started_at
        ? new Date(String(row.consultation_started_at)).toISOString()
        : null,
      consultationCompletedAt: row.consultation_completed_at
        ? new Date(String(row.consultation_completed_at)).toISOString()
        : null,
      rescheduleRequestCount:
        row.reschedule_request_count == null
          ? undefined
          : Number(row.reschedule_request_count),
      approvalPolicy:
        (row.approval_policy ?? row.facility_approval_policy)
          ? String(row.approval_policy ?? row.facility_approval_policy) as
              | 'MANUAL'
              | 'AUTO_CONFIRM'
          : undefined,
      createdAt: new Date(String(row.created_at)),
    };
  }

  private mapRescheduleRequest(row: Record<string, unknown>): RescheduleRequestRecord {
    return {
      requestId: String(row.request_id),
      appointmentId: String(row.appointment_id),
      oldSlotId: String(row.old_slot_id),
      newSlotId: String(row.new_slot_id),
      status: row.status as RescheduleRequestStatus,
      requestedAt: new Date(String(row.requested_at)),
      respondedAt: row.responded_at ? new Date(String(row.responded_at)) : null,
      rejectionReason: row.rejection_reason ? String(row.rejection_reason) : null,
      createdAt: new Date(String(row.created_at)),
      updatedAt: new Date(String(row.updated_at)),
    };
  }

  async findById(appointmentId: string): Promise<AppointmentRecord | null> {
    const res = await this.pool.query(
      `SELECT a.*, f.approval_policy, f.deposit_required AS facility_deposit_required FROM appointments a LEFT JOIN healthcare_facilities f ON f.facility_id = a.facility_id WHERE a.appointment_id = $1 LIMIT 1`,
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
      `SELECT a.*, q.signature_hmac AS qr_hmac, q.expires_at AS qr_expires_at,
              fac.name AS facility_name,
              (fac.deposit_required OR fac.approval_policy = 'AUTO_CONFIRM') AS facility_deposit_required,
              fac.approval_policy AS facility_approval_policy,
              doc.full_name AS doctor_name,
              dep.name AS department_name,
              docfee.consultation_fee_etb AS doctor_fee_etb,
              EXISTS (
                SELECT 1 FROM payments pay
                WHERE pay.appointment_id = a.appointment_id AND pay.status = 'SUCCEEDED'
              ) AS deposit_paid,
              pdep.full_name AS dependent_name,
              pdep.relationship AS dependent_relationship
       FROM appointments a ${joinTable}
       LEFT JOIN qr_verification_records q
         ON q.appointment_id = a.appointment_id AND q.status = 'ACTIVE'
       LEFT JOIN healthcare_facilities fac ON fac.facility_id = a.facility_id
       LEFT JOIN doctors doc ON doc.doctor_id = a.doctor_id
       LEFT JOIN departments dep ON dep.department_id = doc.department_id
       LEFT JOIN doctors docfee ON docfee.doctor_id = a.doctor_id
       LEFT JOIN patient_dependents pdep ON pdep.dependent_id = a.dependent_id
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
        `SELECT a.*, f.approval_policy AS facility_approval_policy
         FROM appointments a
         LEFT JOIN healthcare_facilities f ON f.facility_id = a.facility_id
         WHERE a.idempotency_key = $1 LIMIT 1`,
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
        `SELECT s.*, d.facility_id AS doctor_facility_id, dep.is_active AS department_active, f.approval_policy
         FROM appointment_slots s
         JOIN doctors d ON d.doctor_id = s.doctor_id
         JOIN departments dep ON dep.department_id = d.department_id
         JOIN healthcare_facilities f ON f.facility_id = d.facility_id
         WHERE s.slot_id = $1
         FOR UPDATE OF s`,
        [input.slotId]
      );
      if (!slotRes.rowCount) {
        throw new Error('SLOT_NOT_FOUND');
      }

      const slotRow = slotRes.rows[0];
      if (
        String(slotRow.doctor_id) !== input.doctorId ||
        String(slotRow.doctor_facility_id) !== input.facilityId
      ) {
        throw new Error('DOCTOR_FACILITY_MISMATCH');
      }
      if (slotRow.status !== 'AVAILABLE') {
        throw new Error('SLOT_UNAVAILABLE');
      }
      if (!slotRow.department_active) {
        throw new Error('DEPARTMENT_INACTIVE');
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
          visit_type, consultation_mode, reason_for_visit, status, qr_token_hash, dependent_id
        ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16)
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
          input.consultationMode ?? 'IN_PERSON',
          input.reasonForVisit || null,
          outcome.status,
          qrTokenHash,
          input.dependentId ?? null,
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
      created.approvalPolicy =
        (slotRow.approval_policy as 'MANUAL' | 'AUTO_CONFIRM') ??
        created.approvalPolicy;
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
    cancellationReason?: string | null;
    releaseSlot?: boolean;
    qrTokenHash?: string | null;
    consultationSummary?: string | null;
    followUpRecommendation?: 'NONE' | '2_WEEKS' | '1_MONTH' | null;
    actorUserId: string;
  }): Promise<AppointmentRecord | null> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const prevRes = await client.query<{ status: AppointmentStatus }>(
        `SELECT status FROM appointments WHERE appointment_id = $1 FOR UPDATE`,
        [input.appointmentId]
      );
      if (!prevRes.rowCount) {
        await client.query('ROLLBACK');
        return null;
      }
      const fromStatus = prevRes.rows[0].status;

      const res = await client.query(
        `UPDATE appointments
         SET status = $2::appointment_status,
             rejection_reason = COALESCE($3, rejection_reason),
             qr_token_hash = CASE WHEN $4::text IS NOT NULL THEN $4 ELSE qr_token_hash END,
             consultation_summary = COALESCE($5, consultation_summary),
             follow_up_recommendation = COALESCE($6, follow_up_recommendation),
             approved_by = CASE WHEN $2::text = 'Approved' THEN $7::uuid ELSE approved_by END,
             approved_at = CASE WHEN $2::text = 'Approved' THEN NOW() ELSE approved_at END,
             rejected_by = CASE WHEN $2::text = 'Rejected' THEN $7::uuid ELSE rejected_by END,
             rejected_at = CASE WHEN $2::text = 'Rejected' THEN NOW() ELSE rejected_at END,
             cancelled_by = CASE WHEN $2::text = 'Cancelled' THEN $7::uuid ELSE cancelled_by END,
             cancelled_at = CASE WHEN $2::text = 'Cancelled' THEN NOW() ELSE cancelled_at END,
             cancellation_reason = CASE WHEN $2::text = 'Cancelled' THEN COALESCE($8, cancellation_reason) ELSE cancellation_reason END,
             consultation_started_at = CASE WHEN $2::text = 'In-Consultation' THEN NOW() ELSE consultation_started_at END,
             consultation_completed_at = CASE WHEN $2::text = 'Completed' THEN NOW() ELSE consultation_completed_at END,
             updated_at = NOW()
         WHERE appointment_id = $1
         RETURNING *`,
        [
          input.appointmentId,
          input.status,
          input.rejectionReason ?? null,
          input.qrTokenHash ?? null,
          input.consultationSummary ?? null,
          input.followUpRecommendation ?? null,
          input.actorUserId ?? null,
          input.cancellationReason ?? null,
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
      } else if (input.status === 'Approved' || input.status === 'Confirmed') {
        await client.query(
          `UPDATE appointment_slots SET status = 'BOOKED', version = version + 1 WHERE slot_id = $1`,
          [appt.slotId]
        );
        // QR codes are only issued once an appointment is Confirmed, i.e. after
        // verified payment for deposit-required appointments. Approval alone
        // (pending payment) must not mint a QR ticket.
        if (input.status === 'Confirmed') {
          const existingQr = await client.query(
            `SELECT qr_id, token_hash, signature_hmac, expires_at
             FROM qr_verification_records
             WHERE appointment_id = $1 AND status = 'ACTIVE'
             ORDER BY created_at DESC LIMIT 1`,
            [appt.appointmentId]
          );
          if (!existingQr.rowCount) {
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
        }
      }

      await client.query(
        `INSERT INTO appointment_status_history (appointment_id, from_status, to_status, changed_by, reason)
         VALUES ($1, $2::appointment_status, $3::appointment_status, $4, $5)`,
        [
          appt.appointmentId,
          fromStatus,
          input.status,
          input.actorUserId ?? null,
          input.cancellationReason ?? input.rejectionReason ?? null,
        ]
      );

      await client.query(
        `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
         VALUES ($1, $2, 'APPOINTMENT', $3, $4)`,
        [
          input.actorUserId,
          `APPOINTMENT_${input.status.toUpperCase()}`,
          appt.appointmentId,
          JSON.stringify({
            status: input.status,
            ...(input.rejectionReason ? { rejectionReason: input.rejectionReason } : {}),
            ...(input.cancellationReason ? { cancellationReason: input.cancellationReason } : {}),
          }),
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
    actorUserId: string;
    nextStatus?: AppointmentStatus;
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
      const nextStatus = input.nextStatus ?? oldAppt.status;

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

      // Paid appointments keep their payment and status. A confirmed appointment
      // gets a fresh QR record for the new slot; unpaid appointments stay
      // without a QR token until payment confirms them.
      let qrTokenHash: string | null = null;
      let signedPayload: SignedQrPayload | null = null;
      if (nextStatus === 'Confirmed') {
        await client.query(
          `UPDATE qr_verification_records SET status = 'REVOKED'
           WHERE appointment_id = $1 AND status = 'ACTIVE'`,
          [input.appointmentId]
        );
        // Include the reschedule count so re-using a slot produces a new
        // token hash instead of colliding with a revoked QR record.
        const exp =
          Math.floor(newSlotEnd.getTime() / 1000) +
          24 * 3600 +
          (oldAppt.rescheduleRequestCount ?? 0);
        const payload = {
          appointmentId: oldAppt.appointmentId,
          referenceCode: oldAppt.referenceCode,
          patientId: oldAppt.patientId,
          facilityId: oldAppt.facilityId,
          exp,
        };
        const signed = signQrPayload(payload);
        qrTokenHash = signed.tokenHash;
        signedPayload = { ...payload, hmac: signed.hmac };
        await client.query(
          `INSERT INTO qr_verification_records (appointment_id, token_hash, signature_hmac, expires_at)
           VALUES ($1, $2, $3, $4)`,
          [
            input.appointmentId,
            signed.tokenHash,
            signed.hmac,
            new Date(exp * 1000),
          ]
        );
      }

      const updatedRes = await client.query(
        `UPDATE appointments
         SET slot_id = $2, appointment_date = $3, start_time = $4, end_time = $5,
             status = $6::appointment_status, qr_token_hash = $7, updated_at = NOW(),
             reminder_24h_sent_at = NULL, reminder_2h_sent_at = NULL
         WHERE appointment_id = $1
         RETURNING *`,
        [
          input.appointmentId,
          input.newSlotId,
          eatDate,
          startTimeEat,
          endTimeEat,
          nextStatus,
          qrTokenHash,
        ]
      );

      if (nextStatus !== oldAppt.status) {
        await client.query(
          `INSERT INTO appointment_status_history (appointment_id, from_status, to_status, changed_by, reason)
           VALUES ($1, $2::appointment_status, $3::appointment_status, $4, 'Reschedule approved')`,
          [input.appointmentId, oldAppt.status, nextStatus, input.actorUserId]
        );
      }

      await client.query('COMMIT');
      const updated = this.mapAppointment(updatedRes.rows[0]);
      if (signedPayload) {
        updated.qrPayload = signedPayload;
      }
      return updated;
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async createRescheduleRequest(input: {
    appointmentId: string;
    oldSlotId: string;
    newSlotId: string;
    reason?: string | null;
    requestedBy?: string | null;
  }): Promise<RescheduleRequestRecord> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      // Lock the parent appointment row so concurrent submissions cannot
      // bypass the strict lifetime cap of 2 submitted requests.
      const apptRes = await client.query<{ reschedule_request_count: number }>(
        `SELECT reschedule_request_count FROM appointments WHERE appointment_id = $1 FOR UPDATE`,
        [input.appointmentId]
      );
      if (!apptRes.rowCount) {
        throw new Error('APPOINTMENT_NOT_FOUND');
      }
      const used = Number(apptRes.rows[0].reschedule_request_count ?? 0);
      if (used >= 2) {
        throw new Error('RESCHEDULE_LIMIT_REACHED');
      }

      const res = await client.query(
        `INSERT INTO reschedule_requests (
           appointment_id, old_slot_id, new_slot_id, status, reason, requested_by
         )
         VALUES ($1, $2, $3, 'Pending', $4, $5)
         RETURNING *`,
        [
          input.appointmentId,
          input.oldSlotId,
          input.newSlotId,
          input.reason ?? null,
          input.requestedBy ?? null,
        ]
      );
      await client.query(
        `UPDATE appointments
         SET reschedule_request_count = reschedule_request_count + 1, updated_at = NOW()
         WHERE appointment_id = $1`,
        [input.appointmentId]
      );
      await client.query('COMMIT');
      return this.mapRescheduleRequest(res.rows[0]);
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async countSubmittedRescheduleRequests(appointmentId: string): Promise<number> {
    const res = await this.pool.query<{ reschedule_request_count: number }>(
      `SELECT reschedule_request_count FROM appointments WHERE appointment_id = $1 LIMIT 1`,
      [appointmentId]
    );
    return Number(res.rows[0]?.reschedule_request_count ?? 0);
  }

  async cancelRescheduleRequest(
    requestId: string,
    appointmentId: string,
    actorUserId: string
  ): Promise<RescheduleRequestRecord> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const existingRes = await client.query(
        `SELECT * FROM reschedule_requests WHERE request_id = $1 AND appointment_id = $2 FOR UPDATE`,
        [requestId, appointmentId]
      );
      if (!existingRes.rowCount) {
        throw new Error('RESCHEDULE_REQUEST_NOT_FOUND');
      }
      if (existingRes.rows[0].status !== 'Pending') {
        throw new Error('RESCHEDULE_REQUEST_ALREADY_RESPONDED');
      }
      // Note: Do NOT decrement appointments.reschedule_request_count.
      // Submitted requests still count toward the 2-request lifetime cap.
      const updatedRes = await client.query(
        `UPDATE reschedule_requests
         SET status = 'Cancelled', responded_by = $2, cancelled_at = NOW(), updated_at = NOW()
         WHERE request_id = $1
         RETURNING *`,
        [requestId, actorUserId]
      );
      await client.query('COMMIT');
      return this.mapRescheduleRequest(updatedRes.rows[0]);
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async listRescheduleRequestsForFacility(
    facilityId: string,
    status?: RescheduleRequestStatus
  ): Promise<PendingRescheduleRequest[]> {
    const params: unknown[] = [facilityId];
    let statusSql = '';
    if (status) {
      params.push(status);
      statusSql = ` AND rr.status = $${params.length}::reschedule_request_status`;
    }
    const res = await this.pool.query(
      `SELECT rr.request_id, rr.appointment_id, a.reference_code, a.patient_id,
              p.full_name AS patient_name, u.phone_e164 AS patient_phone,
              rr.status, rr.responded_at, rr.rejection_reason,
              rr.old_slot_id, s_old.slot_start_utc AS old_slot_start_utc, s_old.slot_end_utc AS old_slot_end_utc,
              rr.new_slot_id, s_new.slot_start_utc AS new_slot_start_utc, s_new.slot_end_utc AS new_slot_end_utc,
              rr.requested_at
       FROM reschedule_requests rr
       JOIN appointments a ON a.appointment_id = rr.appointment_id
       JOIN patients p ON p.patient_id = a.patient_id
       JOIN users u ON u.user_id = p.user_id
       JOIN appointment_slots s_old ON s_old.slot_id = rr.old_slot_id
       JOIN appointment_slots s_new ON s_new.slot_id = rr.new_slot_id
       WHERE a.facility_id = $1${statusSql}
       ORDER BY rr.requested_at DESC`,
      params
    );
    return res.rows.map((row) => ({
      requestId: String(row.request_id),
      appointmentId: String(row.appointment_id),
      referenceCode: String(row.reference_code),
      patientId: String(row.patient_id),
      patientName: row.patient_name ? String(row.patient_name) : null,
      patientPhone: row.patient_phone ? String(row.patient_phone) : null,
      status: row.status as RescheduleRequestStatus,
      respondedAt: row.responded_at ? new Date(String(row.responded_at)) : null,
      rejectionReason: row.rejection_reason ? String(row.rejection_reason) : null,
      oldSlotId: String(row.old_slot_id),
      oldSlotStartUtc: new Date(String(row.old_slot_start_utc)),
      oldSlotEndUtc: new Date(String(row.old_slot_end_utc)),
      newSlotId: String(row.new_slot_id),
      newSlotStartUtc: new Date(String(row.new_slot_start_utc)),
      newSlotEndUtc: new Date(String(row.new_slot_end_utc)),
      requestedAt: new Date(String(row.requested_at)),
    }));
  }

  async getFacilityDirectRescheduleEnabled(facilityId: string): Promise<boolean> {
    const res = await this.pool.query<{ direct_reschedule_enabled: boolean }>(
      `SELECT direct_reschedule_enabled
       FROM healthcare_facilities
       WHERE facility_id = $1 LIMIT 1`,
      [facilityId]
    );
    if (!res.rowCount) return true;
    return Boolean(res.rows[0].direct_reschedule_enabled);
  }

  async getFacilityRescheduleWindowHours(facilityId: string): Promise<number> {
    const res = await this.pool.query<{
      reschedule_window_hours: number | null;
      cancel_window_hours: number | null;
    }>(
      `SELECT reschedule_window_hours, cancel_window_hours
       FROM healthcare_facilities
       WHERE facility_id = $1 LIMIT 1`,
      [facilityId]
    );
    if (!res.rowCount) return 2;
    const row = res.rows[0];
    return Number(row.reschedule_window_hours ?? row.cancel_window_hours ?? 2);
  }

  async getRescheduleRequest(requestId: string): Promise<RescheduleRequestRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM reschedule_requests WHERE request_id = $1`,
      [requestId]
    );
    if (!res.rowCount) return null;
    return this.mapRescheduleRequest(res.rows[0]);
  }

  async approveRescheduleRequest(requestId: string, actorUserId: string): Promise<RescheduleRequestRecord> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const existingRes = await client.query(
        `SELECT * FROM reschedule_requests WHERE request_id = $1 FOR UPDATE`,
        [requestId]
      );
      if (!existingRes.rowCount) {
        throw new Error('RESCHEDULE_REQUEST_NOT_FOUND');
      }
      const request = existingRes.rows[0];
      if (request.status !== 'Pending') {
        throw new Error('RESCHEDULE_REQUEST_ALREADY_RESPONDED');
      }

      const now = new Date();
      const updatedRes = await client.query(
        `UPDATE reschedule_requests
         SET status = 'Approved', responded_at = $1, responded_by = $3, updated_at = $1
         WHERE request_id = $2
         RETURNING *`,
        [now, requestId, actorUserId]
      );
      await client.query('COMMIT');
      return this.mapRescheduleRequest(updatedRes.rows[0]);
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async rejectRescheduleRequest(requestId: string, actorUserId: string, rejectionReason: string | null): Promise<RescheduleRequestRecord> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const existingRes = await client.query(
        `SELECT * FROM reschedule_requests WHERE request_id = $1 FOR UPDATE`,
        [requestId]
      );
      if (!existingRes.rowCount) {
        throw new Error('RESCHEDULE_REQUEST_NOT_FOUND');
      }
      const request = existingRes.rows[0];
      if (request.status !== 'Pending') {
        throw new Error('RESCHEDULE_REQUEST_ALREADY_RESPONDED');
      }

      const now = new Date();
      const updatedRes = await client.query(
        `UPDATE reschedule_requests
         SET status = 'Rejected', responded_at = $1, responded_by = $4, rejection_reason = $2, updated_at = $1
         WHERE request_id = $3
         RETURNING *`,
        [now, rejectionReason, requestId, actorUserId]
      );
      await client.query('COMMIT');
      return this.mapRescheduleRequest(updatedRes.rows[0]);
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

  async getFacilityNoShowPolicy(facilityId: string): Promise<{
    threshold: number | null;
    windowHours: number | null;
  }> {
    const res = await this.pool.query<{
      no_show_cooldown_threshold: number | null;
      no_show_cooldown_window_hours: number | null;
    }>(
      `SELECT no_show_cooldown_threshold, no_show_cooldown_window_hours
       FROM healthcare_facilities WHERE facility_id = $1 LIMIT 1`,
      [facilityId]
    );
    const row = res.rows[0];
    return {
      threshold: row?.no_show_cooldown_threshold ?? null,
      windowHours: row?.no_show_cooldown_window_hours ?? null,
    };
  }

  async findNoShowCooldownUntil(input: {
    patientId: string;
    facilityId: string;
    windowHours: number;
    threshold: number;
  }): Promise<Date | null> {
    const res = await this.pool.query<{ slot_start_utc: string }>(
      `SELECT s.slot_start_utc
       FROM appointments a
       JOIN appointment_slots s ON s.slot_id = a.slot_id
       WHERE a.patient_id = $1
         AND a.facility_id = $2
         AND a.status = 'Missed'
         AND s.slot_start_utc >= NOW() - ($3 || ' hours')::interval
       ORDER BY s.slot_start_utc DESC
       LIMIT $4`,
      [
        input.patientId,
        input.facilityId,
        String(Math.trunc(input.windowHours)),
        Math.trunc(input.threshold),
      ]
    );
    if (res.rows.length < input.threshold) return null;
    const oldestBlocking = new Date(
      String(res.rows[res.rows.length - 1].slot_start_utc)
    );
    return new Date(
      oldestBlocking.getTime() + input.windowHours * 3600_000
    );
  }

  async findDoctorUserIdByDoctorId(doctorId: string): Promise<string | null> {
    const res = await this.pool.query<{ user_id: string }>(
      `SELECT user_id FROM doctors WHERE doctor_id = $1 LIMIT 1`,
      [doctorId]
    );
    return res.rowCount ? res.rows[0].user_id : null;
  }

  async findPatientUserIdByPatientId(patientId: string): Promise<string | null> {
    const res = await this.pool.query<{ user_id: string }>(
      `SELECT user_id FROM patients WHERE patient_id = $1 LIMIT 1`,
      [patientId]
    );
    return res.rowCount ? res.rows[0].user_id : null;
  }

  async listDoctorQueue(input: {
    userId: string;
    status?: AppointmentStatus;
    date?: string;
    visitType?: VisitType;
    q?: string;
  }): Promise<AppointmentRecord[]> {
    const params: unknown[] = [input.userId];
    const conds = [`d.user_id = $1`];
    if (input.status) {
      params.push(input.status);
      conds.push(`a.status = $${params.length}`);
    }
    if (input.date) {
      params.push(input.date);
      conds.push(`a.appointment_date = $${params.length}`);
    }
    if (input.visitType) {
      params.push(input.visitType);
      conds.push(`a.visit_type = $${params.length}`);
    }
    if (input.q?.trim()) {
      params.push(`%${input.q.trim()}%`);
      conds.push(
        `(p.full_name ILIKE $${params.length} OR a.reference_code ILIKE $${params.length})`
      );
    }
    const res = await this.pool.query(
      `SELECT a.*, d.full_name AS doctor_name, f.name AS facility_name,
              p.full_name AS patient_name, p.gender AS patient_gender,
              EXTRACT(YEAR FROM age(CURRENT_DATE, p.date_of_birth))::int AS patient_age,
              u.phone_e164 AS patient_phone
       FROM appointments a
       JOIN doctors d ON d.doctor_id = a.doctor_id
       JOIN healthcare_facilities f ON f.facility_id = a.facility_id
       JOIN patients p ON p.patient_id = a.patient_id
       JOIN users u ON u.user_id = p.user_id
       WHERE ${conds.join(' AND ')}
       ORDER BY a.appointment_date ASC, a.start_time ASC`,
      params
    );
    return res.rows.map((r) => this.mapAppointment(r));
  }

  async listFacilityMonitor(input: {
    adminUserId: string;
    doctorId?: string;
    departmentId?: string;
    date?: string;
    status?: AppointmentStatus;
    q?: string;
  }): Promise<{
    counts: Record<string, number>;
    items: AppointmentRecord[];
  }> {
    const facRes = await this.pool.query<{ facility_id: string }>(
      `SELECT facility_id FROM facility_staff WHERE user_id = $1 AND is_active = TRUE LIMIT 1`,
      [input.adminUserId]
    );
    if (!facRes.rowCount) {
      return {
        counts: {
          total: 0,
          pending: 0,
          confirmed: 0,
          checkedIn: 0,
          completed: 0,
          cancelled: 0,
          expired: 0,
          missed: 0,
        },
        items: [],
      };
    }
    const facilityId = facRes.rows[0].facility_id;

    const countParams: unknown[] = [facilityId];
    let countDateFilter = '';
    if (input.date) {
      countParams.push(input.date);
      countDateFilter = ` AND appointment_date = $${countParams.length}`;
    }
    const countRes = await this.pool.query<{
      total: string;
      pending: string;
      confirmed: string;
      checked_in: string;
      completed: string;
      cancelled: string;
      expired: string;
      missed: string;
    }>(
      `SELECT COUNT(*)::text AS total,
              COUNT(*) FILTER (WHERE status = 'Pending')::text AS pending,
              COUNT(*) FILTER (WHERE status = 'Confirmed')::text AS confirmed,
              COUNT(*) FILTER (WHERE status = 'Checked-In')::text AS checked_in,
              COUNT(*) FILTER (WHERE status = 'Completed')::text AS completed,
              COUNT(*) FILTER (WHERE status IN ('Cancelled', 'Rejected'))::text AS cancelled,
              COUNT(*) FILTER (WHERE status = 'Expired')::text AS expired,
              COUNT(*) FILTER (WHERE status = 'Missed')::text AS missed
       FROM appointments
       WHERE facility_id = $1${countDateFilter}`,
      countParams
    );

    const params: unknown[] = [facilityId];
    const conds = [`a.facility_id = $1`];
    if (input.doctorId) {
      params.push(input.doctorId);
      conds.push(`a.doctor_id = $${params.length}`);
    }
    if (input.departmentId) {
      params.push(input.departmentId);
      conds.push(`d.department_id = $${params.length}`);
    }
    if (input.date) {
      params.push(input.date);
      conds.push(`a.appointment_date = $${params.length}`);
    }
    if (input.status) {
      params.push(input.status);
      conds.push(`a.status = $${params.length}`);
    }
    if (input.q?.trim()) {
      params.push(`%${input.q.trim()}%`);
      conds.push(`(a.reference_code ILIKE $${params.length} OR p.full_name ILIKE $${params.length} OR pu.phone_e164 ILIKE $${params.length})`);
    }

    const res = await this.pool.query(
      `SELECT a.*, d.full_name AS doctor_name, f.name AS facility_name,
              p.full_name AS patient_name, pu.phone_e164 AS patient_phone,
              dep.name AS department_name
       FROM appointments a
       JOIN doctors d ON d.doctor_id = a.doctor_id
       JOIN healthcare_facilities f ON f.facility_id = a.facility_id
       JOIN patients p ON p.patient_id = a.patient_id
       JOIN users pu ON pu.user_id = p.user_id
       LEFT JOIN departments dep ON dep.department_id = d.department_id
       WHERE ${conds.join(' AND ')}
       ORDER BY a.appointment_date DESC, a.start_time DESC
       LIMIT 100`,
      params
    );

    const c = countRes.rows[0];
    return {
      counts: {
        total: Number(c.total),
        pending: Number(c.pending),
        confirmed: Number(c.confirmed),
        checkedIn: Number(c.checked_in),
        completed: Number(c.completed),
        cancelled: Number(c.cancelled),
        expired: Number(c.expired),
        missed: Number(c.missed),
      },
      items: res.rows.map((r) => this.mapAppointment(r)),
    };
  }

  async expirePendingNow(): Promise<number> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const res = await client.query<{ appointment_id: string; slot_id: string }>(
        `UPDATE appointments a
         SET status = 'Expired', updated_at = NOW()
         FROM appointment_slots s
         WHERE a.slot_id = s.slot_id
           AND a.status = 'Pending'
           AND (a.created_at < NOW() - INTERVAL '24 hours' OR s.slot_start_utc <= NOW() + INTERVAL '2 hours')
         RETURNING a.appointment_id, a.slot_id`
      );
      for (const row of res.rows) {
        await client.query(
          `UPDATE appointment_slots SET status = 'AVAILABLE', version = version + 1 WHERE slot_id = $1`,
          [row.slot_id]
        );
      }
      await client.query('COMMIT');
      return res.rowCount ?? 0;
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async listDueReminders(input: {
    fromUtc: Date;
    toUtc: Date;
    kind: ReminderKind;
  }): Promise<ReminderAppointmentRecord[]> {
    const sentColumn =
      input.kind === '24h' ? 'reminder_24h_sent_at' : 'reminder_2h_sent_at';
    const res = await this.pool.query(
      `SELECT a.appointment_id,
              a.reference_code,
              pat.user_id AS patient_user_id,
              pat.full_name AS patient_name,
              u.preferred_lang,
              d.full_name AS doctor_name,
              f.name AS facility_name,
              s.slot_start_utc
       FROM appointments a
       JOIN appointment_slots s ON s.slot_id = a.slot_id
       JOIN patients pat ON pat.patient_id = a.patient_id
       JOIN users u ON u.user_id = pat.user_id
       JOIN doctors d ON d.doctor_id = a.doctor_id
       JOIN healthcare_facilities f ON f.facility_id = a.facility_id
       WHERE a.status = 'Confirmed'
         AND s.slot_start_utc > $1
         AND s.slot_start_utc <= $2
         AND a.${sentColumn} IS NULL
       ORDER BY s.slot_start_utc ASC
       LIMIT 500`,
      [input.fromUtc, input.toUtc]
    );
    return res.rows.map((r) => ({
      appointmentId: String(r.appointment_id),
      referenceCode: String(r.reference_code),
      patientUserId: String(r.patient_user_id),
      patientName: (r.patient_name as string | null) ?? null,
      preferredLang: (r.preferred_lang === 'am' ? 'am' : 'en') as 'en' | 'am',
      doctorName: (r.doctor_name as string | null) ?? null,
      facilityName: (r.facility_name as string | null) ?? null,
      slotStartUtc: new Date(String(r.slot_start_utc)),
    }));
  }

  async markReminderSent(
    appointmentId: string,
    kind: ReminderKind
  ): Promise<void> {
    const sentColumn =
      kind === '24h' ? 'reminder_24h_sent_at' : 'reminder_2h_sent_at';
    await this.pool.query(
      `UPDATE appointments SET ${sentColumn} = NOW(), updated_at = NOW() WHERE appointment_id = $1`,
      [appointmentId]
    );
  }

  async markConfirmedAsMissed(graceMinutes: number): Promise<number> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const res = await client.query<{
        appointment_id: string;
        grace_minutes: number;
      }>(
        `UPDATE appointments a
         SET status = 'Missed', updated_at = NOW()
         FROM appointment_slots s, healthcare_facilities f
         WHERE a.slot_id = s.slot_id
           AND f.facility_id = a.facility_id
           AND a.status = 'Confirmed'
           AND s.slot_start_utc < NOW() - (COALESCE(f.missed_grace_minutes, $1::int) || ' minutes')::interval
         RETURNING a.appointment_id,
                   COALESCE(f.missed_grace_minutes, $1::int)::int AS grace_minutes`,
        [Math.trunc(graceMinutes)]
      );
      for (const row of res.rows) {
        await client.query(
          `INSERT INTO audit_logs (actor_user_id, action, entity_type, entity_id, metadata)
           VALUES (NULL, 'APPOINTMENT_MISSED_AUTO', 'APPOINTMENT', $1, $2)`,
          [
            row.appointment_id,
            JSON.stringify({
              status: 'Missed',
              graceMinutes: Number(row.grace_minutes),
            }),
          ]
        );
      }
      await client.query('COMMIT');
      return res.rowCount ?? 0;
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async getQueueStatus(
    appointmentId: string
  ): Promise<AppointmentQueueStatus | null> {
    const res = await this.pool.query<{
      appointment_id: string;
      status: AppointmentStatus;
      doctor_id: string;
      appointment_date: string;
      checked_in_at: string | null;
      slot_minutes: number | null;
      schedule_avg_minutes: number | null;
      checked_in_ahead: string;
    }>(
      `SELECT
         a.appointment_id,
         a.status,
         a.doctor_id,
         a.appointment_date::text AS appointment_date,
         cir.checked_in_at,
         ROUND(EXTRACT(EPOCH FROM (a.end_time - a.start_time)) / 60.0)::int AS slot_minutes,
         (
           SELECT ROUND(AVG(ds.slot_duration_min))::int
           FROM doctor_schedules ds
           WHERE ds.doctor_id = a.doctor_id AND ds.is_active = TRUE
         ) AS schedule_avg_minutes,
         (
           SELECT COUNT(*)::text
           FROM appointments other
           LEFT JOIN check_in_records ocir ON ocir.appointment_id = other.appointment_id
           WHERE other.doctor_id = a.doctor_id
             AND other.appointment_date = a.appointment_date
             AND other.appointment_id <> a.appointment_id
             AND other.status = 'Checked-In'
             AND (
               cir.checked_in_at IS NULL
               OR COALESCE(ocir.checked_in_at, other.updated_at) < cir.checked_in_at
             )
         ) AS checked_in_ahead
       FROM appointments a
       LEFT JOIN check_in_records cir ON cir.appointment_id = a.appointment_id
       WHERE a.appointment_id = $1
       LIMIT 1`,
      [appointmentId]
    );
    if (!res.rowCount) return null;
    const row = res.rows[0];
    const ahead = Number(row.checked_in_ahead ?? 0);
    const avg = Math.max(
      5,
      Number(row.schedule_avg_minutes ?? row.slot_minutes ?? 20)
    );
    const active = row.status === 'Checked-In' || row.status === 'Confirmed';
    return {
      appointmentId: String(row.appointment_id),
      status: row.status,
      queuePosition: active ? ahead + 1 : null,
      checkedInAhead: ahead,
      avgConsultationMinutes: avg,
      estimatedWaitMinutes: active ? ahead * avg : 0,
      checkedInAt: row.checked_in_at
        ? new Date(String(row.checked_in_at)).toISOString()
        : null,
    };
  }

  async findFacilityReceptionistUserIds(facilityId: string): Promise<string[]> {
    const res = await this.pool.query<{ user_id: string }>(
      `SELECT user_id FROM facility_staff
       WHERE facility_id = $1 AND role = 'CHECK_IN_STAFF' AND is_active = TRUE`,
      [facilityId]
    );
    return res.rows.map((r) => String(r.user_id));
  }

  async nextReferenceCode(): Promise<string> {
    const year = new Date().getUTCFullYear();
    const res = await this.pool.query<{ seq: string }>(
      `SELECT nextval('appointment_reference_seq')::text AS seq`
    );
    const seq = String(res.rows[0]?.seq ?? '1').padStart(6, '0');
    return `MC-${year}-${seq}`;
  }

  async listReceptionAppointments(input: {
    facilityId: string;
    status?: AppointmentStatus;
    date?: string;
    q?: string;
    page?: number;
    limit?: number;
  }): Promise<{ items: AppointmentRecord[]; total: number }> {
    const params: unknown[] = [input.facilityId];
    const where: string[] = ['a.facility_id = $1'];
    if (input.status) {
      params.push(input.status);
      where.push(`a.status = $${params.length}::appointment_status`);
    }
    if (input.date) {
      params.push(input.date);
      where.push(`a.appointment_date = $${params.length}::date`);
    }
    if (input.q?.trim()) {
      params.push(`%${input.q.trim()}%`);
      where.push(
        `(a.reference_code ILIKE $${params.length} OR p.full_name ILIKE $${params.length} OR d.full_name ILIKE $${params.length})`
      );
    }
    const whereSql = where.join(' AND ');
    const countRes = await this.pool.query<{ total: string }>(
      `SELECT COUNT(*)::text AS total
       FROM appointments a
       JOIN patients p ON p.patient_id = a.patient_id
       JOIN doctors d ON d.doctor_id = a.doctor_id
       WHERE ${whereSql}`,
      params
    );
    const page = input.page ?? 1;
    const limit = input.limit ?? 20;
    const offset = (page - 1) * limit;
    params.push(limit, offset);
    const res = await this.pool.query(
      `SELECT a.*, d.full_name AS doctor_name, f.name AS facility_name,
              p.full_name AS patient_name, p.gender AS patient_gender,
              u.phone_e164 AS patient_phone, dep.name AS department_name,
              cir.checked_in_at
       FROM appointments a
       JOIN doctors d ON d.doctor_id = a.doctor_id
       JOIN healthcare_facilities f ON f.facility_id = a.facility_id
       JOIN patients p ON p.patient_id = a.patient_id
       JOIN users u ON u.user_id = p.user_id
       LEFT JOIN departments dep ON dep.department_id = d.department_id
       LEFT JOIN check_in_records cir ON cir.appointment_id = a.appointment_id
       WHERE ${whereSql}
       ORDER BY a.appointment_date ASC, a.start_time ASC, a.created_at DESC
       LIMIT $${params.length - 1} OFFSET $${params.length}`,
      params
    );
    return {
      total: Number(countRes.rows[0]?.total ?? 0),
      items: res.rows.map((r) => this.mapAppointment(r)),
    };
  }
}
