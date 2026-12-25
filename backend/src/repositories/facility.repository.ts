import { Pool } from 'pg';

export type VerificationStatus = 'PENDING' | 'VERIFIED' | 'SUSPENDED' | 'REJECTED';
export type ApprovalPolicy = 'MANUAL' | 'AUTO_CONFIRM';

export interface FacilityRecord {
  facilityId: string;
  verifiedBy: string | null;
  name: string;
  facilityType: string;
  region: string;
  city: string;
  subCity: string | null;
  address: string;
  latitude: number | null;
  longitude: number | null;
  phone: string | null;
  operatingHours: string | null;
  logoUrl?: string | null;
  coverImageUrl?: string | null;
  about?: string | null;
  email?: string | null;
  services?: string | null;
  approvalPolicy: ApprovalPolicy;
  cancelWindowHours: number;
  missedGraceMinutes: number | null;
  noShowCooldownThreshold: number | null;
  noShowCooldownWindowHours: number | null;
  depositRequired: boolean;
  verificationStatus: VerificationStatus;
  averageRating: number;
  isActive: boolean;
  doctorCount?: number;
  nameAmharic?: string | null;
  efdaLicenseNumber?: string | null;
}

export interface DepartmentRecord {
  departmentId: string;
  facilityId: string;
  name: string;
  description: string | null;
  isActive: boolean;
  doctorCount?: number;
  dailySlots?: number;
}

export interface FacilityAdminOverview {
  facility: FacilityRecord;
  activeDoctorCount: number;
  receptionDeskCount: number;
  activeDepartmentCount: number;
  monthlyVisits: number;
  monthlyBookings: number;
  approvalRatePct: number;
  lastPlatformAuditAt: string | null;
  facilityAdmin: { fullName: string; title: string | null; email: string } | null;
}

export interface FacilityFilter {
  q?: string;
  facilityType?: string;
  region?: string;
  city?: string;
  subCity?: string;
  specializationId?: string;
  maxFeeEtb?: number;
  lat?: number;
  lng?: number;
  page: number;
  limit: number;
}

export interface FacilityRepository {
  listVerifiedFacilities(filter: FacilityFilter): Promise<{
    items: (FacilityRecord & { distanceKm?: number })[];
    total: number;
  }>;
  findFacilityById(facilityId: string): Promise<FacilityRecord | null>;
  listDepartmentsByFacility(facilityId: string): Promise<DepartmentRecord[]>;
  listDepartmentsForAdmin?(facilityId: string): Promise<DepartmentRecord[]>;
  createFacility(input: {
    name: string;
    facilityType: string;
    region: string;
    city: string;
    subCity?: string;
    address: string;
    latitude?: number;
    longitude?: number;
    phone?: string;
    operatingHours?: string;
    logoUrl?: string;
    coverImageUrl?: string;
    about?: string;
    email?: string;
    services?: string;
    approvalPolicy?: ApprovalPolicy;
    cancelWindowHours?: number;
    missedGraceMinutes?: number | null;
    noShowCooldownThreshold?: number | null;
    noShowCooldownWindowHours?: number | null;
    depositRequired?: boolean;
  }): Promise<FacilityRecord>;
  listAllFacilities?(): Promise<FacilityRecord[]>;
  getFacilityAdminOverview?(facilityId: string): Promise<FacilityAdminOverview | null>;
  findStaffFacilityId?(userId: string): Promise<string | null>;
  updateFacility?(
    facilityId: string,
    patch: {
      name?: string;
      facilityType?: string;
      region?: string;
      city?: string;
      subCity?: string | null;
      address?: string;
      phone?: string | null;
      operatingHours?: string | null;
      logoUrl?: string | null;
      coverImageUrl?: string | null;
      about?: string | null;
      email?: string | null;
      services?: string | null;
      missedGraceMinutes?: number | null;
      noShowCooldownThreshold?: number | null;
      noShowCooldownWindowHours?: number | null;
      depositRequired?: boolean;
      approvalPolicy?: ApprovalPolicy;
    }
  ): Promise<FacilityRecord | null>;
  setFacilityActive?(facilityId: string, isActive: boolean): Promise<FacilityRecord | null>;
  createFacilityWithAdmin?(input: {
    name: string;
    nameAmharic?: string;
    efdaLicenseNumber?: string;
    facilityType: string;
    region: string;
    city: string;
    subCity?: string;
    address: string;
    latitude?: number;
    longitude?: number;
    phone?: string;
    operatingHours?: string;
    logoUrl?: string;
    coverImageUrl?: string;
    about?: string;
    email?: string;
    services?: string;
    departments?: Array<{ name: string }>;
    missedGraceMinutes?: number | null;
    noShowCooldownThreshold?: number | null;
    noShowCooldownWindowHours?: number | null;
    depositRequired?: boolean;
    verifiedBy?: string;
    admin?: {
      fullName: string;
      title?: string;
      email: string;
      phoneE164: string;
      passwordHash: string;
    };
  }): Promise<FacilityRecord>;
  assignFacilityAdmin?(input: {
    facilityId: string;
    fullName: string;
    title?: string;
    email: string;
    phoneE164: string;
    passwordHash: string;
  }): Promise<{ staffId: string; userId: string; facilityId: string }>;
  updateVerificationStatus(
    facilityId: string,
    status: VerificationStatus,
    verifiedBy: string
  ): Promise<FacilityRecord | null>;
  createDepartment(input: {
    facilityId: string;
    name: string;
    description?: string;
  }): Promise<DepartmentRecord>;
  updateDepartment?(input: {
    facilityId: string;
    departmentId: string;
    name?: string;
    description?: string | null;
    isActive?: boolean;
  }): Promise<DepartmentRecord | null>;
}

export function haversineDistanceKm(
  lat1: number,
  lon1: number,
  lat2: number,
  lon2: number
): number {
  const R = 6371;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLon = ((lon2 - lon1) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos((lat1 * Math.PI) / 180) *
      Math.cos((lat2 * Math.PI) / 180) *
      Math.sin(dLon / 2) ** 2;
  return Number((R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a))).toFixed(2));
}

export class PostgresFacilityRepository implements FacilityRepository {
  constructor(private readonly pool: Pool) {}

  private mapFacility(row: Record<string, unknown>): FacilityRecord {
    return {
      facilityId: String(row.facility_id),
      verifiedBy: row.verified_by ? String(row.verified_by) : null,
      name: String(row.name),
      facilityType: String(row.facility_type),
      region: String(row.region),
      city: String(row.city),
      subCity: row.sub_city ? String(row.sub_city) : null,
      address: String(row.address),
      latitude: row.latitude !== null ? Number(row.latitude) : null,
      longitude: row.longitude !== null ? Number(row.longitude) : null,
      phone: row.phone ? String(row.phone) : null,
      operatingHours: row.operating_hours ? String(row.operating_hours) : null,
      logoUrl: row.logo_url ? String(row.logo_url) : null,
      coverImageUrl: row.cover_image_url ? String(row.cover_image_url) : null,
      about: row.about ? String(row.about) : null,
      email: row.email ? String(row.email) : null,
      services: row.services ? String(row.services) : null,
      approvalPolicy: row.approval_policy as ApprovalPolicy,
      cancelWindowHours: Number(row.cancel_window_hours),
      missedGraceMinutes:
        row.missed_grace_minutes == null
          ? null
          : Number(row.missed_grace_minutes),
      noShowCooldownThreshold:
        row.no_show_cooldown_threshold == null
          ? null
          : Number(row.no_show_cooldown_threshold),
      noShowCooldownWindowHours:
        row.no_show_cooldown_window_hours == null
          ? null
          : Number(row.no_show_cooldown_window_hours),
      depositRequired: Boolean(row.deposit_required),
      verificationStatus: row.verification_status as VerificationStatus,
      averageRating: Number(row.average_rating),
      isActive: Boolean(row.is_active),
      doctorCount: row.doctor_count == null ? undefined : Number(row.doctor_count),
      nameAmharic: row.name_am == null ? null : String(row.name_am),
      efdaLicenseNumber: row.efda_license_number == null ? null : String(row.efda_license_number),
    };
  }

  async listVerifiedFacilities(filter: FacilityFilter) {
    const conditions: string[] = [
      `f.verification_status = 'VERIFIED'`,
      `f.is_active = TRUE`,
      `f.deleted_at IS NULL`,
    ];
    const params: unknown[] = [];

    if (filter.q) {
      const q = filter.q.trim();
      params.push(`${q}%`);
      const prefixIdx = params.length;
      params.push(`%${q}%`);
      const containsIdx = params.length;
      conditions.push(
        `(f.name ILIKE $${prefixIdx} OR f.city ILIKE $${prefixIdx} OR f.sub_city ILIKE $${prefixIdx} OR f.region ILIKE $${prefixIdx} OR COALESCE(f.services, '') ILIKE $${containsIdx})`
      );
    }
    if (filter.facilityType) {
      params.push(filter.facilityType);
      conditions.push(`f.facility_type = $${params.length}`);
    }
    if (filter.region) {
      params.push(filter.region);
      conditions.push(`f.region ILIKE $${params.length}`);
    }
    if (filter.city) {
      params.push(filter.city);
      conditions.push(`f.city ILIKE $${params.length}`);
    }
    if (filter.subCity) {
      params.push(filter.subCity);
      conditions.push(`f.sub_city ILIKE $${params.length}`);
    }
    if (filter.specializationId || filter.maxFeeEtb !== undefined) {
      const docConds = [`d.facility_id = f.facility_id`, `d.is_active = TRUE`];
      if (filter.specializationId) {
        params.push(filter.specializationId);
        docConds.push(`d.specialization_id = $${params.length}`);
      }
      if (filter.maxFeeEtb !== undefined) {
        params.push(filter.maxFeeEtb);
        docConds.push(`d.consultation_fee_etb <= $${params.length}`);
      }
      conditions.push(`EXISTS (SELECT 1 FROM doctors d WHERE ${docConds.join(' AND ')})`);
    }

    const whereClause = conditions.join(' AND ');
    const countRes = await this.pool.query<{ count: string }>(
      `SELECT COUNT(*)::text AS count FROM healthcare_facilities f WHERE ${whereClause}`,
      params
    );
    const total = Number(countRes.rows[0]?.count ?? 0);

    const offset = (filter.page - 1) * filter.limit;
    params.push(filter.limit, offset);
    const rowsRes = await this.pool.query(
      `SELECT f.* FROM healthcare_facilities f
       WHERE ${whereClause}
       ORDER BY f.average_rating DESC, f.name ASC
       LIMIT $${params.length - 1} OFFSET $${params.length}`,
      params
    );

    const items = rowsRes.rows.map((r) => {
      const fac = this.mapFacility(r);
      if (
        filter.lat !== undefined &&
        filter.lng !== undefined &&
        fac.latitude !== null &&
        fac.longitude !== null
      ) {
        return {
          ...fac,
          distanceKm: haversineDistanceKm(
            filter.lat,
            filter.lng,
            fac.latitude,
            fac.longitude
          ),
        };
      }
      return fac;
    });

    if (filter.lat !== undefined && filter.lng !== undefined) {
      items.sort((a, b) => {
        const da = (a as { distanceKm?: number }).distanceKm ?? Number.MAX_VALUE;
        const db = (b as { distanceKm?: number }).distanceKm ?? Number.MAX_VALUE;
        return da - db;
      });
    }

    return { items, total };
  }

  async findFacilityById(facilityId: string): Promise<FacilityRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM healthcare_facilities WHERE facility_id = $1 AND deleted_at IS NULL LIMIT 1`,
      [facilityId]
    );
    return res.rowCount ? this.mapFacility(res.rows[0]) : null;
  }

  async listDepartmentsByFacility(facilityId: string): Promise<DepartmentRecord[]> {
    const res = await this.pool.query(
      `SELECT d.*, COUNT(doc.doctor_id)::int AS doctor_count
       FROM departments d
       LEFT JOIN doctors doc ON doc.department_id = d.department_id AND doc.deleted_at IS NULL
       WHERE d.facility_id = $1 AND d.is_active = TRUE
       GROUP BY d.department_id
       ORDER BY d.name ASC`,
      [facilityId]
    );
    return res.rows.map((r) => ({
      departmentId: String(r.department_id),
      facilityId: String(r.facility_id),
      name: String(r.name),
      description: r.description ? String(r.description) : null,
      isActive: Boolean(r.is_active),
      doctorCount: Number(r.doctor_count ?? 0),
    }));
  }

  async listDepartmentsForAdmin(facilityId: string): Promise<DepartmentRecord[]> {
    const res = await this.pool.query(
      `SELECT d.*, COUNT(doc.doctor_id)::int AS doctor_count,
        (SELECT COALESCE(ROUND(AVG(day_capacity)), 0)::int FROM (
           SELECT ds.day_of_week, SUM(COALESCE(ds.max_patients,
             FLOOR((EXTRACT(EPOCH FROM (ds.end_time - ds.start_time)) / 60 -
               COALESCE(EXTRACT(EPOCH FROM (ds.break_end - ds.break_start)) / 60, 0)) /
               ds.slot_duration_min)::int)) AS day_capacity
           FROM doctor_schedules ds
           JOIN doctors scheduled_doc ON scheduled_doc.doctor_id = ds.doctor_id
           WHERE scheduled_doc.department_id = d.department_id AND ds.is_active = TRUE
           GROUP BY ds.day_of_week
         ) day_slots) AS daily_slots
       FROM departments d
       LEFT JOIN doctors doc ON doc.department_id = d.department_id AND doc.deleted_at IS NULL
       WHERE d.facility_id = $1
       GROUP BY d.department_id
       ORDER BY d.name ASC`,
      [facilityId]
    );
    return res.rows.map((r) => ({
      departmentId: String(r.department_id),
      facilityId: String(r.facility_id),
      name: String(r.name),
      description: r.description ? String(r.description) : null,
      isActive: Boolean(r.is_active),
      doctorCount: Number(r.doctor_count ?? 0),
      dailySlots: Number(r.daily_slots ?? 0),
    }));
  }

  async createFacility(input: {
    name: string;
    facilityType: string;
    region: string;
    city: string;
    subCity?: string;
    address: string;
    latitude?: number;
    longitude?: number;
    phone?: string;
    operatingHours?: string;
    logoUrl?: string;
    coverImageUrl?: string;
    about?: string;
    email?: string;
    services?: string;
    approvalPolicy?: ApprovalPolicy;
    cancelWindowHours?: number;
    missedGraceMinutes?: number | null;
    noShowCooldownThreshold?: number | null;
    noShowCooldownWindowHours?: number | null;
    depositRequired?: boolean;
  }): Promise<FacilityRecord> {
    const res = await this.pool.query(
      `INSERT INTO healthcare_facilities (
        name, facility_type, region, city, sub_city, address,
        latitude, longitude, phone, operating_hours, logo_url, cover_image_url,
        about, email, services, approval_policy, cancel_window_hours,
        missed_grace_minutes, no_show_cooldown_threshold, no_show_cooldown_window_hours, deposit_required
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $20, $21)
      RETURNING *`,
      [
        input.name,
        input.facilityType,
        input.region,
        input.city,
        input.subCity || null,
        input.address,
        input.latitude ?? null,
        input.longitude ?? null,
        input.phone || null,
        input.operatingHours || null,
        input.logoUrl || null,
        input.coverImageUrl || null,
        input.about || null,
        input.email || null,
        input.services || null,
        input.approvalPolicy || 'MANUAL',
        input.cancelWindowHours ?? 2,
        input.missedGraceMinutes ?? null,
        input.noShowCooldownThreshold ?? null,
        input.noShowCooldownWindowHours ?? null,
        input.depositRequired ?? false,
      ]
    );
    return this.mapFacility(res.rows[0]);
  }

  async updateVerificationStatus(
    facilityId: string,
    status: VerificationStatus,
    verifiedBy: string
  ): Promise<FacilityRecord | null> {
    const res = await this.pool.query(
      `UPDATE healthcare_facilities
       SET verification_status = $2, verified_by = $3, updated_at = NOW()
       WHERE facility_id = $1 AND deleted_at IS NULL
       RETURNING *`,
      [facilityId, status, verifiedBy]
    );
    return res.rowCount ? this.mapFacility(res.rows[0]) : null;
  }

  async createDepartment(input: {
    facilityId: string;
    name: string;
    description?: string;
  }): Promise<DepartmentRecord> {
    const res = await this.pool.query(
      `INSERT INTO departments (facility_id, name, description)
       VALUES ($1, $2, $3)
       RETURNING *`,
      [input.facilityId, input.name, input.description || null]
    );
    const r = res.rows[0];
    return {
      departmentId: String(r.department_id),
      facilityId: String(r.facility_id),
      name: String(r.name),
      description: r.description ? String(r.description) : null,
      isActive: Boolean(r.is_active),
    };
  }

  async updateDepartment(input: {
    facilityId: string;
    departmentId: string;
    name?: string;
    description?: string | null;
    isActive?: boolean;
  }): Promise<DepartmentRecord | null> {
    const res = await this.pool.query(
      `UPDATE departments
       SET name = COALESCE($3, name),
           description = CASE WHEN $4::boolean THEN $5::text ELSE description END,
           is_active = COALESCE($6, is_active)
       WHERE department_id = $1 AND facility_id = $2
       RETURNING *`,
      [input.departmentId, input.facilityId, input.name ?? null,
        input.description !== undefined, input.description ?? null,
        input.isActive ?? null]
    );
    if (!res.rowCount) return null;
    const row = res.rows[0];
    const count = await this.pool.query<{ doctor_count: number }>(
      `SELECT COUNT(*)::int AS doctor_count FROM doctors
       WHERE department_id = $1 AND deleted_at IS NULL`,
      [input.departmentId]
    );
    return {
      departmentId: String(row.department_id),
      facilityId: String(row.facility_id),
      name: String(row.name),
      description: row.description ? String(row.description) : null,
      isActive: Boolean(row.is_active),
      doctorCount: Number(count.rows[0]?.doctor_count ?? 0),
    };
  }

  async listAllFacilities(): Promise<FacilityRecord[]> {
    const res = await this.pool.query(
      `SELECT f.*, COUNT(doc.doctor_id)::int AS doctor_count
       FROM healthcare_facilities f
       LEFT JOIN doctors doc ON doc.facility_id = f.facility_id AND doc.deleted_at IS NULL
       WHERE f.deleted_at IS NULL
       GROUP BY f.facility_id
       ORDER BY f.created_at DESC`
    );
    return res.rows.map((r) => this.mapFacility(r));
  }

  async getFacilityAdminOverview(
    facilityId: string
  ): Promise<FacilityAdminOverview | null> {
    const res = await this.pool.query(
      `SELECT f.*,
        (SELECT COUNT(*)::int FROM doctors d
         WHERE d.facility_id = f.facility_id AND d.is_active = TRUE AND d.deleted_at IS NULL) AS active_doctor_count,
        (SELECT COUNT(*)::int FROM departments dep
         WHERE dep.facility_id = f.facility_id AND dep.is_active = TRUE) AS active_department_count,
        (SELECT COUNT(*)::int FROM facility_staff fs
         WHERE fs.facility_id = f.facility_id AND fs.role = 'CHECK_IN_STAFF' AND fs.is_active = TRUE) AS reception_desk_count,
        (SELECT jsonb_build_object('fullName', fs.full_name, 'title', fs.title, 'email', u.email)
         FROM facility_staff fs JOIN users u ON u.user_id = fs.user_id
         WHERE fs.facility_id = f.facility_id AND fs.role = 'FACILITY_ADMIN' AND fs.is_active = TRUE
         ORDER BY fs.created_at DESC LIMIT 1) AS facility_admin,
        (SELECT COUNT(*)::int FROM appointments a
         WHERE a.facility_id = f.facility_id
           AND a.appointment_date >= date_trunc('month', timezone('Africa/Addis_Ababa', NOW()))::date
           AND a.appointment_date < (date_trunc('month', timezone('Africa/Addis_Ababa', NOW())) + INTERVAL '1 month')::date) AS monthly_bookings,
        (SELECT COUNT(*)::int FROM appointments a
         WHERE a.facility_id = f.facility_id
           AND a.status IN ('Checked-In', 'Completed')
           AND a.appointment_date >= date_trunc('month', timezone('Africa/Addis_Ababa', NOW()))::date
           AND a.appointment_date < (date_trunc('month', timezone('Africa/Addis_Ababa', NOW())) + INTERVAL '1 month')::date) AS monthly_visits,
        (SELECT COUNT(*)::int FROM appointments a
         WHERE a.facility_id = f.facility_id
           AND a.status IN ('Approved', 'Confirmed', 'Checked-In', 'Completed', 'Missed')
           AND a.appointment_date >= date_trunc('month', timezone('Africa/Addis_Ababa', NOW()))::date
           AND a.appointment_date < (date_trunc('month', timezone('Africa/Addis_Ababa', NOW())) + INTERVAL '1 month')::date) AS approved_bookings,
        (SELECT al.created_at FROM audit_logs al WHERE al.entity_id = f.facility_id
         ORDER BY al.created_at DESC LIMIT 1) AS last_platform_audit_at
       FROM healthcare_facilities f
       WHERE f.facility_id = $1 AND f.deleted_at IS NULL
       LIMIT 1`,
      [facilityId]
    );
    if (!res.rowCount) return null;
    const row = res.rows[0];
    const monthlyBookings = Number(row.monthly_bookings ?? 0);
    const approvedBookings = Number(row.approved_bookings ?? 0);
    const admin = row.facility_admin as
      | { fullName: string; title: string | null; email: string }
      | null;
    return {
      facility: this.mapFacility(row),
      activeDoctorCount: Number(row.active_doctor_count ?? 0),
      receptionDeskCount: Number(row.reception_desk_count ?? 0),
      activeDepartmentCount: Number(row.active_department_count ?? 0),
      monthlyVisits: Number(row.monthly_visits ?? 0),
      monthlyBookings,
      approvalRatePct:
        monthlyBookings === 0
          ? 0
          : Number(((approvedBookings / monthlyBookings) * 100).toFixed(1)),
      lastPlatformAuditAt: row.last_platform_audit_at
        ? new Date(String(row.last_platform_audit_at)).toISOString()
        : null,
      facilityAdmin: admin,
    };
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

  async updateFacility(
    facilityId: string,
    patch: {
      name?: string;
      facilityType?: string;
      region?: string;
      city?: string;
      subCity?: string | null;
      address?: string;
      phone?: string | null;
      operatingHours?: string | null;
      logoUrl?: string | null;
      coverImageUrl?: string | null;
      about?: string | null;
      email?: string | null;
      services?: string | null;
      missedGraceMinutes?: number | null;
      noShowCooldownThreshold?: number | null;
      noShowCooldownWindowHours?: number | null;
      depositRequired?: boolean;
      approvalPolicy?: ApprovalPolicy;
    }
  ): Promise<FacilityRecord | null> {
    const res = await this.pool.query(
      `UPDATE healthcare_facilities
       SET name = COALESCE($2, name),
           facility_type = COALESCE($3, facility_type),
           region = COALESCE($4, region),
           city = COALESCE($5, city),
           sub_city = CASE WHEN $15::boolean THEN $6::text ELSE sub_city END,
           address = COALESCE($7, address),
           phone = CASE WHEN $16::boolean THEN $8::text ELSE phone END,
           operating_hours = CASE WHEN $17::boolean THEN $9::text ELSE operating_hours END,
           logo_url = CASE WHEN $18::boolean THEN $10::text ELSE logo_url END,
           about = CASE WHEN $19::boolean THEN $11::text ELSE about END,
           email = CASE WHEN $20::boolean THEN $12::text ELSE email END,
           services = CASE WHEN $21::boolean THEN $13::text ELSE services END,
           cover_image_url = CASE WHEN $22::boolean THEN $14::text ELSE cover_image_url END,
           missed_grace_minutes = CASE WHEN $23::boolean THEN $24::int ELSE missed_grace_minutes END,
           no_show_cooldown_threshold = CASE WHEN $25::boolean THEN $26::int ELSE no_show_cooldown_threshold END,
           no_show_cooldown_window_hours = CASE WHEN $27::boolean THEN $28::int ELSE no_show_cooldown_window_hours END,
           deposit_required = CASE WHEN $29::boolean THEN $30::boolean ELSE deposit_required END,
           approval_policy = COALESCE($31, approval_policy),
           updated_at = NOW()
       WHERE facility_id = $1 AND deleted_at IS NULL
       RETURNING *`,
      [
        facilityId,
        patch.name ?? null,
        patch.facilityType ?? null,
        patch.region ?? null,
        patch.city ?? null,
        patch.subCity ?? null,
        patch.address ?? null,
        patch.phone ?? null,
        patch.operatingHours ?? null,
        patch.logoUrl ?? null,
        patch.about ?? null,
        patch.email ?? null,
        patch.services ?? null,
        patch.coverImageUrl ?? null,
        patch.subCity !== undefined,
        patch.phone !== undefined,
        patch.operatingHours !== undefined,
        patch.logoUrl !== undefined,
        patch.about !== undefined,
        patch.email !== undefined,
        patch.services !== undefined,
        patch.coverImageUrl !== undefined,
        patch.missedGraceMinutes !== undefined,
        patch.missedGraceMinutes ?? null,
        patch.noShowCooldownThreshold !== undefined,
        patch.noShowCooldownThreshold ?? null,
        patch.noShowCooldownWindowHours !== undefined,
        patch.noShowCooldownWindowHours ?? null,
        patch.depositRequired !== undefined,
        patch.depositRequired ?? null,
        patch.approvalPolicy ?? null,
      ]
    );
    return res.rowCount ? this.mapFacility(res.rows[0]) : null;
  }

  async setFacilityActive(
    facilityId: string,
    isActive: boolean
  ): Promise<FacilityRecord | null> {
    const res = await this.pool.query(
      `UPDATE healthcare_facilities
       SET is_active = $2, updated_at = NOW()
       WHERE facility_id = $1 AND deleted_at IS NULL
       RETURNING *`,
      [facilityId, isActive]
    );
    return res.rowCount ? this.mapFacility(res.rows[0]) : null;
  }

  async createFacilityWithAdmin(input: {
    name: string;
    nameAmharic?: string;
    efdaLicenseNumber?: string;
    facilityType: string;
    region: string;
    city: string;
    subCity?: string;
    address: string;
    latitude?: number;
    longitude?: number;
    phone?: string;
    operatingHours?: string;
    logoUrl?: string;
    coverImageUrl?: string;
    about?: string;
    email?: string;
    services?: string;
    departments?: Array<{ name: string }>;
    missedGraceMinutes?: number | null;
    noShowCooldownThreshold?: number | null;
    noShowCooldownWindowHours?: number | null;
    depositRequired?: boolean;
    verifiedBy?: string;
    admin?: {
      fullName: string;
      title?: string;
      email: string;
      phoneE164: string;
      passwordHash: string;
    };
  }): Promise<FacilityRecord> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const facRes = await client.query(
        `INSERT INTO healthcare_facilities (
          verified_by, name, name_am, efda_license_number, facility_type, region, city, sub_city, address,
          latitude, longitude, phone, operating_hours, logo_url, cover_image_url, about, email, services,
          approval_policy, verification_status, missed_grace_minutes, no_show_cooldown_threshold, no_show_cooldown_window_hours, deposit_required
        ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, 'MANUAL', 'VERIFIED', $19, $20, $21, $22)
        RETURNING *`,
        [
          input.verifiedBy ?? null,
          input.name,
          input.nameAmharic ?? null,
          input.efdaLicenseNumber ?? null,
          input.facilityType,
          input.region,
          input.city,
          input.subCity ?? null,
          input.address,
          input.latitude ?? null,
          input.longitude ?? null,
          input.phone ?? null,
          input.operatingHours ?? null,
          input.logoUrl ?? null,
          input.coverImageUrl ?? null,
          input.about ?? null,
          input.email ?? null,
          input.services ?? null,
          input.missedGraceMinutes ?? null,
          input.noShowCooldownThreshold ?? null,
          input.noShowCooldownWindowHours ?? null,
          input.depositRequired ?? false,
        ]
      );
      const facility = this.mapFacility(facRes.rows[0]);

      for (const department of input.departments ?? []) {
        await client.query(
          `INSERT INTO departments (facility_id, name) VALUES ($1, $2) ON CONFLICT (facility_id, name) DO NOTHING`,
          [facility.facilityId, department.name]
        );
      }

      if (input.admin) {
        const userRes = await client.query<{ user_id: string }>(
          `INSERT INTO users (phone_e164, email, password_hash, role, is_email_verified, is_phone_verified)
           VALUES ($1, $2, $3, 'FACILITY_ADMIN', TRUE, TRUE)
           RETURNING user_id`,
          [
            input.admin.phoneE164,
            input.admin.email.toLowerCase(),
            input.admin.passwordHash,
          ]
        );
        await client.query(
          `INSERT INTO facility_staff (user_id, facility_id, full_name, title, role)
           VALUES ($1, $2, $3, $4, 'FACILITY_ADMIN')`,
          [userRes.rows[0].user_id, facility.facilityId, input.admin.fullName, input.admin.title ?? null]
        );
      }

      await client.query('COMMIT');
      return facility;
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }

  async assignFacilityAdmin(input: {
    facilityId: string;
    fullName: string;
    title?: string;
    email: string;
    phoneE164: string;
    passwordHash: string;
  }): Promise<{ staffId: string; userId: string; facilityId: string }> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const userRes = await client.query<{ user_id: string }>(
        `INSERT INTO users (phone_e164, email, password_hash, role, is_email_verified, is_phone_verified)
         VALUES ($1, $2, $3, 'FACILITY_ADMIN', TRUE, TRUE)
         RETURNING user_id`,
        [input.phoneE164, input.email.toLowerCase(), input.passwordHash]
      );
      const userId = userRes.rows[0].user_id;
      const staffRes = await client.query<{ staff_id: string }>(
        `INSERT INTO facility_staff (user_id, facility_id, full_name, title, role)
         VALUES ($1, $2, $3, $4, 'FACILITY_ADMIN')
         RETURNING staff_id`,
        [userId, input.facilityId, input.fullName, input.title ?? null]
      );
      await client.query('COMMIT');
      return {
        staffId: staffRes.rows[0].staff_id,
        userId,
        facilityId: input.facilityId,
      };
    } catch (err) {
      await client.query('ROLLBACK');
      throw err;
    } finally {
      client.release();
    }
  }
}
