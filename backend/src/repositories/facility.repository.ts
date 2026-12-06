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
    approvalPolicy?: ApprovalPolicy;
    cancelWindowHours?: number;
  }): Promise<FacilityRecord>;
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
        `(f.name ILIKE $${idx} OR f.city ILIKE $${idx} OR f.sub_city ILIKE $${idx} OR f.region ILIKE $${idx})`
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
}
