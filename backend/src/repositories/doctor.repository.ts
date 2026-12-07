import { Pool } from 'pg';

export interface DoctorRecord {
  doctorId: string;
  userId: string;
  facilityId: string;
  departmentId: string;
  specializationId: string;
  fullName: string;
  qualification: string | null;
  licenseNumber: string;
  consultationFeeEtb: number;
  bio: string | null;
  spokenLanguages: string;
  isActive: boolean;
}

export interface DoctorScheduleRecord {
  scheduleId: string;
  doctorId: string;
  facilityId: string;
  dayOfWeek: number;
  startTime: string;
  endTime: string;
  breakStart: string | null;
  breakEnd: string | null;
  slotDurationMin: number;
  maxPatients: number | null;
  isActive: boolean;
}

export interface ScheduleExceptionRecord {
  exceptionId: string;
  doctorId: string;
  exceptionDate: string;
  isAvailable: boolean;
  customStartTime: string | null;
  customEndTime: string | null;
  reason: string | null;
}

export interface DoctorFilter {
  q?: string;
  facilityId?: string;
  specializationId?: string;
  maxFeeEtb?: number;
  page: number;
  limit: number;
}

export interface DoctorRepository {
  listDoctors(filter: DoctorFilter): Promise<{ items: DoctorRecord[]; total: number }>;
  findDoctorById(doctorId: string): Promise<DoctorRecord | null>;
  listSchedulesByDoctor(doctorId: string): Promise<DoctorScheduleRecord[]>;
  upsertWeeklySchedule(input: {
    doctorId: string;
    facilityId: string;
    dayOfWeek: number;
    startTime: string;
    endTime: string;
    breakStart?: string;
    breakEnd?: string;
    slotDurationMin: number;
    maxPatients?: number;
  }): Promise<DoctorScheduleRecord>;
  createScheduleException(input: {
    doctorId: string;
    exceptionDate: string;
    isAvailable: boolean;
    customStartTime?: string;
    customEndTime?: string;
    reason?: string;
  }): Promise<ScheduleExceptionRecord>;
  findExceptionByDate(
    doctorId: string,
    date: string
  ): Promise<ScheduleExceptionRecord | null>;
  listBookedSlotStartsUtc(doctorId: string, date: string): Promise<string[]>;
  ensureSlotsForDate(
    doctorId: string,
    slots: { scheduleId: string; slotStartUtc: string; slotEndUtc: string }[]
  ): Promise<Map<string, { slotId: string; status: string }>>;
}

export class PostgresDoctorRepository implements DoctorRepository {
  constructor(private readonly pool: Pool) {}

  private mapDoctor(row: Record<string, unknown>): DoctorRecord {
    return {
      doctorId: String(row.doctor_id),
      userId: String(row.user_id),
      facilityId: String(row.facility_id),
      departmentId: String(row.department_id),
      specializationId: String(row.specialization_id),
      fullName: String(row.full_name),
      qualification: row.qualification ? String(row.qualification) : null,
      licenseNumber: String(row.license_number),
      consultationFeeEtb: Number(row.consultation_fee_etb),
      bio: row.bio ? String(row.bio) : null,
      spokenLanguages: String(row.spoken_languages || 'English, Amharic'),
      isActive: Boolean(row.is_active),
    };
  }

  private mapSchedule(row: Record<string, unknown>): DoctorScheduleRecord {
    return {
      scheduleId: String(row.schedule_id),
      doctorId: String(row.doctor_id),
      facilityId: String(row.facility_id),
      dayOfWeek: Number(row.day_of_week),
      startTime: String(row.start_time).slice(0, 5),
      endTime: String(row.end_time).slice(0, 5),
      breakStart: row.break_start ? String(row.break_start).slice(0, 5) : null,
      breakEnd: row.break_end ? String(row.break_end).slice(0, 5) : null,
      slotDurationMin: Number(row.slot_duration_min),
      maxPatients: row.max_patients !== null ? Number(row.max_patients) : null,
      isActive: Boolean(row.is_active),
    };
  }

  async listDoctors(filter: DoctorFilter) {
    const conditions = [
      `d.is_active = TRUE`,
      `d.deleted_at IS NULL`,
      `f.verification_status = 'VERIFIED'`,
    ];
    const params: unknown[] = [];

    if (filter.q) {
      params.push(`%${filter.q}%`);
      conditions.push(`d.full_name ILIKE $${params.length}`);
    }
    if (filter.facilityId) {
      params.push(filter.facilityId);
      conditions.push(`d.facility_id = $${params.length}`);
    }
    if (filter.specializationId) {
      params.push(filter.specializationId);
      conditions.push(`d.specialization_id = $${params.length}`);
    }
    if (filter.maxFeeEtb !== undefined) {
      params.push(filter.maxFeeEtb);
      conditions.push(`d.consultation_fee_etb <= $${params.length}`);
    }

    const where = conditions.join(' AND ');
    const countRes = await this.pool.query<{ count: string }>(
      `SELECT COUNT(*)::text AS count
       FROM doctors d
       JOIN healthcare_facilities f ON f.facility_id = d.facility_id
       WHERE ${where}`,
      params
    );
    const total = Number(countRes.rows[0]?.count ?? 0);

    const offset = (filter.page - 1) * filter.limit;
    params.push(filter.limit, offset);
    const rowsRes = await this.pool.query(
      `SELECT d.*
       FROM doctors d
       JOIN healthcare_facilities f ON f.facility_id = d.facility_id
       WHERE ${where}
       ORDER BY d.full_name ASC
       LIMIT $${params.length - 1} OFFSET $${params.length}`,
      params
    );

    return {
      items: rowsRes.rows.map((r) => this.mapDoctor(r)),
      total,
    };
  }

  async findDoctorById(doctorId: string): Promise<DoctorRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM doctors WHERE doctor_id = $1 AND deleted_at IS NULL LIMIT 1`,
      [doctorId]
    );
    return res.rowCount ? this.mapDoctor(res.rows[0]) : null;
  }

  async listSchedulesByDoctor(doctorId: string): Promise<DoctorScheduleRecord[]> {
    const res = await this.pool.query(
      `SELECT * FROM doctor_schedules
       WHERE doctor_id = $1 AND is_active = TRUE
       ORDER BY day_of_week ASC, start_time ASC`,
      [doctorId]
    );
    return res.rows.map((r) => this.mapSchedule(r));
  }

  async upsertWeeklySchedule(input: {
    doctorId: string;
    facilityId: string;
    dayOfWeek: number;
    startTime: string;
    endTime: string;
    breakStart?: string;
    breakEnd?: string;
    slotDurationMin: number;
    maxPatients?: number;
  }): Promise<DoctorScheduleRecord> {
    const res = await this.pool.query(
      `INSERT INTO doctor_schedules (
        doctor_id, facility_id, day_of_week, start_time, end_time,
        break_start, break_end, slot_duration_min, max_patients
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
      RETURNING *`,
      [
        input.doctorId,
        input.facilityId,
        input.dayOfWeek,
        input.startTime,
        input.endTime,
        input.breakStart || null,
        input.breakEnd || null,
        input.slotDurationMin,
        input.maxPatients ?? null,
      ]
    );
    return this.mapSchedule(res.rows[0]);
  }

  async createScheduleException(input: {
    doctorId: string;
    exceptionDate: string;
    isAvailable: boolean;
    customStartTime?: string;
    customEndTime?: string;
    reason?: string;
  }): Promise<ScheduleExceptionRecord> {
    const res = await this.pool.query(
      `INSERT INTO schedule_exceptions (
        doctor_id, exception_date, is_available, custom_start_time, custom_end_time, reason
      ) VALUES ($1, $2, $3, $4, $5, $6)
      RETURNING *`,
      [
        input.doctorId,
        input.exceptionDate,
        input.isAvailable,
        input.customStartTime || null,
        input.customEndTime || null,
        input.reason || null,
      ]
    );
    const r = res.rows[0];
    return {
      exceptionId: String(r.exception_id),
      doctorId: String(r.doctor_id),
      exceptionDate: String(r.exception_date).slice(0, 10),
      isAvailable: Boolean(r.is_available),
      customStartTime: r.custom_start_time
        ? String(r.custom_start_time).slice(0, 5)
        : null,
      customEndTime: r.custom_end_time
        ? String(r.custom_end_time).slice(0, 5)
        : null,
      reason: r.reason ? String(r.reason) : null,
    };
  }

  async findExceptionByDate(
    doctorId: string,
    date: string
  ): Promise<ScheduleExceptionRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM schedule_exceptions
       WHERE doctor_id = $1 AND exception_date = $2
       ORDER BY created_at DESC LIMIT 1`,
      [doctorId, date]
    );
    if (!res.rowCount) return null;
    const r = res.rows[0];
    return {
      exceptionId: String(r.exception_id),
      doctorId: String(r.doctor_id),
      exceptionDate: String(r.exception_date).slice(0, 10),
      isAvailable: Boolean(r.is_available),
      customStartTime: r.custom_start_time
        ? String(r.custom_start_time).slice(0, 5)
        : null,
      customEndTime: r.custom_end_time
        ? String(r.custom_end_time).slice(0, 5)
        : null,
      reason: r.reason ? String(r.reason) : null,
    };
  }

  async listBookedSlotStartsUtc(doctorId: string, date: string): Promise<string[]> {
    const res = await this.pool.query<{ start_time: string }>(
      `SELECT start_time::text AS start_time FROM appointments
       WHERE doctor_id = $1
         AND appointment_date = $2
         AND status IN ('Pending', 'Approved', 'Confirmed', 'Checked-In')`,
      [doctorId, date]
    );
    return res.rows.map((r) => r.start_time.slice(0, 5));
  }

  async ensureSlotsForDate(
    doctorId: string,
    slots: { scheduleId: string; slotStartUtc: string; slotEndUtc: string }[]
  ): Promise<Map<string, { slotId: string; status: string }>> {
    const map = new Map<string, { slotId: string; status: string }>();
    if (slots.length === 0) return map;

    for (const s of slots) {
      await this.pool.query(
        `INSERT INTO appointment_slots (schedule_id, doctor_id, slot_start_utc, slot_end_utc)
         VALUES ($1, $2, $3, $4)
         ON CONFLICT (doctor_id, slot_start_utc) DO NOTHING`,
        [s.scheduleId, doctorId, s.slotStartUtc, s.slotEndUtc]
      );
    }

    const starts = slots.map((s) => s.slotStartUtc);
    const res = await this.pool.query<{
      slot_id: string;
      slot_start_utc: Date;
      status: string;
    }>(
      `SELECT slot_id, slot_start_utc, status
       FROM appointment_slots
       WHERE doctor_id = $1 AND slot_start_utc = ANY($2::timestamptz[])`,
      [doctorId, starts]
    );

    for (const row of res.rows) {
      map.set(new Date(row.slot_start_utc).toISOString(), {
        slotId: String(row.slot_id),
        status: String(row.status),
      });
    }
    return map;
  }
}
