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
  profilePictureUrl?: string | null;
  yearsExperience?: number;
  isActive: boolean;
}

export interface DoctorNotificationPreferences {
  appointmentRequests: boolean;
  patientCheckinAlerts: boolean;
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

export interface SpecializationRecord {
  specializationId: string;
  nameEn: string;
  nameAm: string;
}

export interface FacilityStaffRecord {
  userId: string;
  facilityId: string;
  fullName: string;
  email: string;
  phoneE164: string;
  role: string;
  isActive: boolean;
  doctorId?: string | null;
  specializationId?: string | null;
  departmentId?: string | null;
  qualification?: string | null;
  licenseNumber?: string | null;
}

export interface DoctorRepository {
  listDoctors(filter: DoctorFilter): Promise<{ items: DoctorRecord[]; total: number }>;
  findDoctorById(doctorId: string): Promise<DoctorRecord | null>;
  findDoctorByUserId?(userId: string): Promise<DoctorRecord | null>;
  listSpecializations?(): Promise<SpecializationRecord[]>;
  updateDoctorProfile?(
    userId: string,
    patch: {
      fullName?: string;
      qualification?: string | null;
      bio?: string | null;
      consultationFeeEtb?: number;
      spokenLanguages?: string;
      profilePictureUrl?: string | null;
      yearsExperience?: number;
    }
  ): Promise<DoctorRecord | null>;
  getDoctorNotificationPreferences?(userId: string): Promise<DoctorNotificationPreferences>;
  updateDoctorNotificationPreferences?(
    userId: string,
    preferences: DoctorNotificationPreferences
  ): Promise<DoctorNotificationPreferences | null>;
  createDoctorWithUser?(input: {
    email: string;
    phoneE164: string;
    passwordHash: string;
    facilityId: string;
    departmentId?: string;
    specializationId: string;
    fullName: string;
    qualification?: string;
    licenseNumber: string;
    consultationFeeEtb: number;
    bio?: string;
    spokenLanguages?: string;
  }): Promise<DoctorRecord>;
  setDoctorActive?(doctorId: string, isActive: boolean): Promise<DoctorRecord | null>;
  findStaffFacilityId?(userId: string): Promise<string | null>;
  listFacilityStaff?(facilityId: string, q?: string): Promise<FacilityStaffRecord[]>;
  createReceptionistWithUser?(input: {
    email: string;
    phoneE164: string;
    passwordHash: string;
    facilityId: string;
    fullName: string;
  }): Promise<FacilityStaffRecord>;
  setFacilityStaffActive?(
    facilityId: string,
    targetUserId: string,
    isActive: boolean
  ): Promise<boolean>;
  listSchedulesByDoctor(doctorId: string): Promise<DoctorScheduleRecord[]>;
  upsertWeeklySchedule(input: {
    scheduleId?: string;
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
  setSlotBlocked?(input: {
    doctorId: string;
    slotId: string;
    isBlocked: boolean;
  }): Promise<{ slotId: string; status: 'BLOCKED' | 'AVAILABLE' } | null>;
  setScheduleDayActive?(input: {
    doctorId: string;
    dayOfWeek: number;
    isActive: boolean;
  }): Promise<boolean>;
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
      profilePictureUrl: row.profile_picture_url
        ? String(row.profile_picture_url)
        : null,
      yearsExperience: Number(row.years_experience ?? 0),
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
      `EXISTS (SELECT 1 FROM departments dep WHERE dep.department_id = d.department_id AND dep.is_active = TRUE)`,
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
    scheduleId?: string;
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
    if (input.scheduleId) {
      const updated = await this.pool.query(
        `UPDATE doctor_schedules
         SET start_time = $3,
             end_time = $4,
             break_start = $5,
             break_end = $6,
             slot_duration_min = $7,
             max_patients = $8
         WHERE schedule_id = $1 AND doctor_id = $2 AND is_active = TRUE
         RETURNING *`,
        [
          input.scheduleId,
          input.doctorId,
          input.startTime,
          input.endTime,
          input.breakStart || null,
          input.breakEnd || null,
          input.slotDurationMin,
          input.maxPatients ?? null,
        ]
      );
      if (updated.rowCount) return this.mapSchedule(updated.rows[0]);
      throw new Error('SCHEDULE_NOT_FOUND');
    }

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

  async setSlotBlocked(input: {
    doctorId: string;
    slotId: string;
    isBlocked: boolean;
  }): Promise<{ slotId: string; status: 'BLOCKED' | 'AVAILABLE' } | null> {
    const expectedStatus = input.isBlocked ? 'AVAILABLE' : 'BLOCKED';
    const nextStatus = input.isBlocked ? 'BLOCKED' : 'AVAILABLE';
    const res = await this.pool.query(
      `UPDATE appointment_slots
       SET status = $4::slot_status, version = version + 1
       WHERE slot_id = $1
         AND doctor_id = $2
         AND slot_start_utc > NOW()
         AND status = $3::slot_status
       RETURNING slot_id, status`,
      [input.slotId, input.doctorId, expectedStatus, nextStatus]
    );
    if (!res.rowCount) return null;
    return {
      slotId: String(res.rows[0].slot_id),
      status: String(res.rows[0].status) as 'BLOCKED' | 'AVAILABLE',
    };
  }

  async setScheduleDayActive(input: {
    doctorId: string;
    dayOfWeek: number;
    isActive: boolean;
  }): Promise<boolean> {
    const res = await this.pool.query(
      `UPDATE doctor_schedules
       SET is_active = $3
       WHERE doctor_id = $1 AND day_of_week = $2 AND is_active = $4`,
      [input.doctorId, input.dayOfWeek, input.isActive, !input.isActive]
    );
    return Boolean(res.rowCount);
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

  async listSpecializations(): Promise<SpecializationRecord[]> {
    const res = await this.pool.query(
      `SELECT specialization_id, name_en, name_am
       FROM specializations
       ORDER BY name_en ASC`
    );
    return res.rows.map((r) => ({
      specializationId: String(r.specialization_id),
      nameEn: String(r.name_en),
      nameAm: String(r.name_am),
    }));
  }

  async findDoctorByUserId(userId: string): Promise<DoctorRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM doctors WHERE user_id = $1 AND deleted_at IS NULL`,
      [userId]
    );
    if (res.rowCount === 0) return null;
    return this.mapDoctor(res.rows[0]);
  }

  async updateDoctorProfile(
    userId: string,
    patch: {
      fullName?: string;
      qualification?: string | null;
      bio?: string | null;
      consultationFeeEtb?: number;
      spokenLanguages?: string;
      profilePictureUrl?: string | null;
      yearsExperience?: number;
    }
  ): Promise<DoctorRecord | null> {
    const res = await this.pool.query(
      `UPDATE doctors
       SET full_name = COALESCE($2, full_name),
           qualification = COALESCE($3, qualification),
           bio = COALESCE($4, bio),
           consultation_fee_etb = COALESCE($5, consultation_fee_etb),
           spoken_languages = COALESCE($6, spoken_languages),
           profile_picture_url = COALESCE($7, profile_picture_url),
           years_experience = COALESCE($8, years_experience),
           updated_at = NOW()
       WHERE user_id = $1 AND deleted_at IS NULL
       RETURNING *`,
      [
        userId,
        patch.fullName ?? null,
        patch.qualification ?? null,
        patch.bio ?? null,
        patch.consultationFeeEtb ?? null,
        patch.spokenLanguages ?? null,
        patch.profilePictureUrl ?? null,
        patch.yearsExperience ?? null,
      ]
    );
    if (res.rowCount === 0) return null;
    return this.mapDoctor(res.rows[0]);
  }

  async getDoctorNotificationPreferences(userId: string): Promise<DoctorNotificationPreferences> {
    const res = await this.pool.query(
      `SELECT COALESCE(p.appointment_requests, TRUE) AS appointment_requests,
              COALESCE(p.patient_checkin_alerts, TRUE) AS patient_checkin_alerts
       FROM doctors d
       LEFT JOIN doctor_notification_preferences p ON p.doctor_id = d.doctor_id
       WHERE d.user_id = $1 AND d.deleted_at IS NULL
       LIMIT 1`,
      [userId]
    );
    if (!res.rowCount) throw new Error('DOCTOR_NOT_FOUND');
    return {
      appointmentRequests: Boolean(res.rows[0].appointment_requests),
      patientCheckinAlerts: Boolean(res.rows[0].patient_checkin_alerts),
    };
  }

  async updateDoctorNotificationPreferences(
    userId: string,
    preferences: DoctorNotificationPreferences
  ): Promise<DoctorNotificationPreferences | null> {
    const res = await this.pool.query(
      `INSERT INTO doctor_notification_preferences (
         doctor_id, appointment_requests, patient_checkin_alerts
       )
       SELECT doctor_id, $2, $3 FROM doctors
       WHERE user_id = $1 AND deleted_at IS NULL
       ON CONFLICT (doctor_id) DO UPDATE SET
         appointment_requests = EXCLUDED.appointment_requests,
         patient_checkin_alerts = EXCLUDED.patient_checkin_alerts,
         updated_at = NOW()
       RETURNING appointment_requests, patient_checkin_alerts`,
      [userId, preferences.appointmentRequests, preferences.patientCheckinAlerts]
    );
    if (!res.rowCount) return null;
    return {
      appointmentRequests: Boolean(res.rows[0].appointment_requests),
      patientCheckinAlerts: Boolean(res.rows[0].patient_checkin_alerts),
    };
  }

  async createDoctorWithUser(input: {
    email: string;
    phoneE164: string;
    passwordHash: string;
    facilityId: string;
    departmentId?: string;
    specializationId: string;
    fullName: string;
    qualification?: string;
    licenseNumber: string;
    consultationFeeEtb: number;
    bio?: string;
    spokenLanguages?: string;
  }): Promise<DoctorRecord> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      let deptId = input.departmentId;
      if (!deptId) {
        const deptRes = await client.query<{ department_id: string }>(
          `SELECT department_id FROM departments WHERE facility_id = $1 AND is_active = TRUE LIMIT 1`,
          [input.facilityId]
        );
        if (deptRes.rowCount === 0) {
          const createdDept = await client.query<{ department_id: string }>(
            `INSERT INTO departments (facility_id, name, description)
             VALUES ($1, 'General Outpatient', 'Default clinical department')
             RETURNING department_id`,
            [input.facilityId]
          );
          deptId = createdDept.rows[0].department_id;
        } else {
          deptId = deptRes.rows[0].department_id;
        }
      }

      const userRes = await client.query<{ user_id: string }>(
        `INSERT INTO users (phone_e164, email, password_hash, role, is_email_verified, is_phone_verified)
         VALUES ($1, $2, $3, 'DOCTOR', TRUE, TRUE)
         RETURNING user_id`,
        [input.phoneE164, input.email.toLowerCase(), input.passwordHash]
      );
      const userId = userRes.rows[0].user_id;

      const docRes = await client.query(
        `INSERT INTO doctors (
           user_id, facility_id, department_id, specialization_id,
           full_name, qualification, license_number, consultation_fee_etb,
           bio, spoken_languages
         ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
         RETURNING *`,
        [
          userId,
          input.facilityId,
          deptId,
          input.specializationId,
          input.fullName,
          input.qualification ?? null,
          input.licenseNumber,
          input.consultationFeeEtb,
          input.bio ?? null,
          input.spokenLanguages ?? 'English, Amharic',
        ]
      );

      await client.query('COMMIT');
      return this.mapDoctor(docRes.rows[0]);
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async setDoctorActive(
    doctorId: string,
    isActive: boolean
  ): Promise<DoctorRecord | null> {
    const res = await this.pool.query(
      `UPDATE doctors
       SET is_active = $2, updated_at = NOW()
       WHERE doctor_id = $1 AND deleted_at IS NULL
       RETURNING *`,
      [doctorId, isActive]
    );
    if (res.rowCount === 0) return null;
    return this.mapDoctor(res.rows[0]);
  }

  async findStaffFacilityId(userId: string): Promise<string | null> {
    const res = await this.pool.query<{ facility_id: string }>(
      `SELECT facility_id FROM facility_staff
       WHERE user_id = $1 AND is_active = TRUE
       LIMIT 1`,
      [userId]
    );
    return res.rowCount ? res.rows[0].facility_id : null;
  }

  async listFacilityStaff(
    facilityId: string,
    q?: string
  ): Promise<FacilityStaffRecord[]> {
    const search = q?.trim() ? `%${q.trim()}%` : null;
    const docsRes = await this.pool.query(
      `SELECT d.user_id, d.facility_id, d.full_name, u.email, u.phone_e164, u.role,
              d.is_active, d.doctor_id, d.specialization_id, d.department_id,
              d.qualification, d.license_number
       FROM doctors d
       JOIN users u ON u.user_id = d.user_id
       WHERE d.facility_id = $1 AND d.deleted_at IS NULL
         AND ($2::text IS NULL OR d.full_name ILIKE $2 OR u.email ILIKE $2)
       ORDER BY d.full_name ASC`,
      [facilityId, search]
    );
    const staffRes = await this.pool.query(
      `SELECT fs.user_id, fs.facility_id, fs.full_name, u.email, u.phone_e164, fs.role,
              fs.is_active
       FROM facility_staff fs
       JOIN users u ON u.user_id = fs.user_id
       WHERE fs.facility_id = $1
         AND ($2::text IS NULL OR fs.full_name ILIKE $2 OR u.email ILIKE $2)
       ORDER BY fs.full_name ASC`,
      [facilityId, search]
    );

    const mapRow = (r: Record<string, unknown>): FacilityStaffRecord => ({
      userId: String(r.user_id),
      facilityId: String(r.facility_id),
      fullName: String(r.full_name || ''),
      email: String(r.email),
      phoneE164: String(r.phone_e164),
      role: String(r.role),
      isActive: Boolean(r.is_active),
      doctorId: r.doctor_id ? String(r.doctor_id) : null,
      specializationId: r.specialization_id ? String(r.specialization_id) : null,
      departmentId: r.department_id ? String(r.department_id) : null,
      qualification: r.qualification ? String(r.qualification) : null,
      licenseNumber: r.license_number ? String(r.license_number) : null,
    });

    return [...docsRes.rows.map(mapRow), ...staffRes.rows.map(mapRow)];
  }

  async createReceptionistWithUser(input: {
    email: string;
    phoneE164: string;
    passwordHash: string;
    facilityId: string;
    fullName: string;
  }): Promise<FacilityStaffRecord> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const userRes = await client.query<{ user_id: string }>(
        `INSERT INTO users (phone_e164, email, password_hash, role, is_email_verified, is_phone_verified)
         VALUES ($1, $2, $3, 'CHECK_IN_STAFF', TRUE, TRUE)
         RETURNING user_id`,
        [input.phoneE164, input.email.toLowerCase(), input.passwordHash]
      );
      const userId = userRes.rows[0].user_id;
      await client.query(
        `INSERT INTO facility_staff (user_id, facility_id, full_name, role)
         VALUES ($1, $2, $3, 'CHECK_IN_STAFF')`,
        [userId, input.facilityId, input.fullName]
      );
      await client.query('COMMIT');
      return {
        userId,
        facilityId: input.facilityId,
        fullName: input.fullName,
        email: input.email.toLowerCase(),
        phoneE164: input.phoneE164,
        role: 'CHECK_IN_STAFF',
        isActive: true,
      };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async setFacilityStaffActive(
    facilityId: string,
    targetUserId: string,
    isActive: boolean
  ): Promise<boolean> {
    const docRes = await this.pool.query(
      `UPDATE doctors
       SET is_active = $3, updated_at = NOW()
       WHERE user_id = $1 AND facility_id = $2 AND deleted_at IS NULL`,
      [targetUserId, facilityId, isActive]
    );
    const staffRes = await this.pool.query(
      `UPDATE facility_staff
       SET is_active = $3, updated_at = NOW()
       WHERE user_id = $1 AND facility_id = $2`,
      [targetUserId, facilityId, isActive]
    );
    return (docRes.rowCount ?? 0) + (staffRes.rowCount ?? 0) > 0;
  }
}
