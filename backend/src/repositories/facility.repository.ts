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
  about?: string | null;
  email?: string | null;
  services?: string | null;
  approvalPolicy: ApprovalPolicy;
  cancelWindowHours: number;
  verificationStatus: VerificationStatus;
  averageRating: number;
  isActive: boolean;
}

export interface DepartmentRecord {
  departmentId: string;
  facilityId: string;
  name: string;
  description: string | null;
  isActive: boolean;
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
    about?: string;
    email?: string;
    services?: string;
    approvalPolicy?: ApprovalPolicy;
    cancelWindowHours?: number;
  }): Promise<FacilityRecord>;
  listAllFacilities?(): Promise<FacilityRecord[]>;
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
      about?: string | null;
      email?: string | null;
      services?: string | null;
    }
  ): Promise<FacilityRecord | null>;
  setFacilityActive?(facilityId: string, isActive: boolean): Promise<FacilityRecord | null>;
  createFacilityWithAdmin?(input: {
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
    about?: string;
    email?: string;
    services?: string;
    verifiedBy?: string;
    admin?: {
      fullName: string;
      email: string;
      phoneE164: string;
      passwordHash: string;
    };
  }): Promise<FacilityRecord>;
  assignFacilityAdmin?(input: {
    facilityId: string;
    fullName: string;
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
      about: row.about ? String(row.about) : null,
      email: row.email ? String(row.email) : null,
      services: row.services ? String(row.services) : null,
      approvalPolicy: row.approval_policy as ApprovalPolicy,
      cancelWindowHours: Number(row.cancel_window_hours),
      verificationStatus: row.verification_status as VerificationStatus,
      averageRating: Number(row.average_rating),
      isActive: Boolean(row.is_active),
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
      params.push(`%${filter.q}%`);
      const idx = params.length;
      conditions.push(
        `(f.name ILIKE $${idx} OR f.city ILIKE $${idx} OR f.sub_city ILIKE $${idx} OR f.region ILIKE $${idx} OR COALESCE(f.services, '') ILIKE $${idx})`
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
      `SELECT * FROM departments WHERE facility_id = $1 AND is_active = TRUE ORDER BY name ASC`,
      [facilityId]
    );
    return res.rows.map((r) => ({
      departmentId: String(r.department_id),
      facilityId: String(r.facility_id),
      name: String(r.name),
      description: r.description ? String(r.description) : null,
      isActive: Boolean(r.is_active),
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
    approvalPolicy?: ApprovalPolicy;
    cancelWindowHours?: number;
  }): Promise<FacilityRecord> {
    const res = await this.pool.query(
      `INSERT INTO healthcare_facilities (
        name, facility_type, region, city, sub_city, address,
        latitude, longitude, phone, operating_hours, approval_policy, cancel_window_hours
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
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
        input.approvalPolicy || 'MANUAL',
        input.cancelWindowHours ?? 2,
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

  async listAllFacilities(): Promise<FacilityRecord[]> {
    const res = await this.pool.query(
      `SELECT * FROM healthcare_facilities
       WHERE deleted_at IS NULL
       ORDER BY created_at DESC`
    );
    return res.rows.map((r) => this.mapFacility(r));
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
      about?: string | null;
      email?: string | null;
      services?: string | null;
    }
  ): Promise<FacilityRecord | null> {
    const res = await this.pool.query(
      `UPDATE healthcare_facilities
       SET name = COALESCE($2, name),
           facility_type = COALESCE($3, facility_type),
           region = COALESCE($4, region),
           city = COALESCE($5, city),
           sub_city = COALESCE($6, sub_city),
           address = COALESCE($7, address),
           phone = COALESCE($8, phone),
           operating_hours = COALESCE($9, operating_hours),
           logo_url = COALESCE($10, logo_url),
           about = COALESCE($11, about),
           email = COALESCE($12, email),
           services = COALESCE($13, services),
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
    about?: string;
    email?: string;
    services?: string;
    verifiedBy?: string;
    admin?: {
      fullName: string;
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
          verified_by, name, facility_type, region, city, sub_city, address,
          latitude, longitude, phone, operating_hours, logo_url, about, email, services,
          approval_policy, verification_status
        ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, 'MANUAL', 'VERIFIED')
        RETURNING *`,
        [
          input.verifiedBy ?? null,
          input.name,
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
          input.about ?? null,
          input.email ?? null,
          input.services ?? null,
        ]
      );
      const facility = this.mapFacility(facRes.rows[0]);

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
          `INSERT INTO facility_staff (user_id, facility_id, full_name, role)
           VALUES ($1, $2, $3, 'FACILITY_ADMIN')`,
          [userRes.rows[0].user_id, facility.facilityId, input.admin.fullName]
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
        `INSERT INTO facility_staff (user_id, facility_id, full_name, role)
         VALUES ($1, $2, $3, 'FACILITY_ADMIN')
         RETURNING staff_id`,
        [userId, input.facilityId, input.fullName]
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
