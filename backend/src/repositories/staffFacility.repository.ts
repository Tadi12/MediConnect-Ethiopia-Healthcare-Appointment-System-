import { Pool } from 'pg';

export type StaffFacilityResolver = (userId: string) => Promise<string | null>;

/**
 * Resolves the authenticated staff member's authoritative facility_id from
 * PostgreSQL (facility_staff first for FACILITY_ADMIN / CHECK_IN_STAFF, then
 * doctors for DOCTOR). Never trusts a facilityId supplied by the client.
 */
export class PostgresStaffFacilityResolver {
  constructor(private readonly pool: Pool) {}

  async resolve(userId: string): Promise<string | null> {
    const staff = await this.pool.query(
      `SELECT facility_id FROM facility_staff
       WHERE user_id = $1 AND is_active = TRUE
       ORDER BY created_at ASC
       LIMIT 1`,
      [userId]
    );
    if (staff.rowCount) {
      return String(staff.rows[0].facility_id);
    }

    const doctor = await this.pool.query(
      `SELECT facility_id FROM doctors
       WHERE user_id = $1 AND is_active = TRUE
       LIMIT 1`,
      [userId]
    );
    return doctor.rowCount ? String(doctor.rows[0].facility_id) : null;
  }
}

export function createStaffFacilityResolver(pool: Pool): StaffFacilityResolver {
  const resolver = new PostgresStaffFacilityResolver(pool);
  return (userId: string) => resolver.resolve(userId);
}
