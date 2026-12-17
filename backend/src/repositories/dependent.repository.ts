import { Pool } from 'pg';

export type DependentRelationship = 'CHILD' | 'PARENT' | 'SPOUSE' | 'OTHER';

export interface DependentRecord {
  dependentId: string;
  patientId: string;
  fullName: string;
  dateOfBirth: string;
  gender: string | null;
  relationship: DependentRelationship;
  createdAt: Date;
  updatedAt: Date;
}

export interface DependentRepository {
  findPatientIdByUserId(userId: string): Promise<string | null>;
  listByPatient(patientId: string): Promise<DependentRecord[]>;
  findByIdForPatient(
    dependentId: string,
    patientId: string
  ): Promise<DependentRecord | null>;
  create(input: {
    patientId: string;
    fullName: string;
    dateOfBirth: string;
    gender?: string | null;
    relationship: DependentRelationship;
  }): Promise<DependentRecord>;
  delete(dependentId: string, patientId: string): Promise<boolean>;
}

export class PostgresDependentRepository implements DependentRepository {
  constructor(private readonly pool: Pool) {}

  private mapRow(row: Record<string, unknown>): DependentRecord {
    return {
      dependentId: String(row.dependent_id),
      patientId: String(row.patient_id),
      fullName: String(row.full_name),
      dateOfBirth: String(row.date_of_birth).slice(0, 10),
      gender: row.gender ? String(row.gender) : null,
      relationship: String(row.relationship) as DependentRelationship,
      createdAt: new Date(String(row.created_at)),
      updatedAt: new Date(String(row.updated_at)),
    };
  }

  async findPatientIdByUserId(userId: string): Promise<string | null> {
    const res = await this.pool.query<{ patient_id: string }>(
      `SELECT patient_id FROM patients WHERE user_id = $1 LIMIT 1`,
      [userId]
    );
    return res.rowCount ? res.rows[0].patient_id : null;
  }

  async listByPatient(patientId: string): Promise<DependentRecord[]> {
    const res = await this.pool.query(
      `SELECT * FROM patient_dependents
       WHERE patient_id = $1
       ORDER BY created_at ASC`,
      [patientId]
    );
    return res.rows.map((r) => this.mapRow(r));
  }

  async findByIdForPatient(
    dependentId: string,
    patientId: string
  ): Promise<DependentRecord | null> {
    const res = await this.pool.query(
      `SELECT * FROM patient_dependents
       WHERE dependent_id = $1 AND patient_id = $2
       LIMIT 1`,
      [dependentId, patientId]
    );
    return res.rowCount ? this.mapRow(res.rows[0]) : null;
  }

  async create(input: {
    patientId: string;
    fullName: string;
    dateOfBirth: string;
    gender?: string | null;
    relationship: DependentRelationship;
  }): Promise<DependentRecord> {
    const res = await this.pool.query(
      `INSERT INTO patient_dependents (
         patient_id, full_name, date_of_birth, gender, relationship
       )
       VALUES ($1, $2, $3::date, $4, $5)
       RETURNING *`,
      [
        input.patientId,
        input.fullName,
        input.dateOfBirth,
        input.gender ?? null,
        input.relationship,
      ]
    );
    return this.mapRow(res.rows[0]);
  }

  async delete(dependentId: string, patientId: string): Promise<boolean> {
    const res = await this.pool.query(
      `DELETE FROM patient_dependents
       WHERE dependent_id = $1 AND patient_id = $2`,
      [dependentId, patientId]
    );
    return (res.rowCount ?? 0) > 0;
  }
}
