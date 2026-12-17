import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import request from 'supertest';
import { createApp } from '../src/app';
import {
  DependentRecord,
  DependentRelationship,
  DependentRepository,
} from '../src/repositories/dependent.repository';
import { signAccessToken } from '../src/utils/crypto';

class InMemoryDependentRepository implements DependentRepository {
  private readonly items = new Map<string, DependentRecord>();
  private readonly patientMap = new Map<string, string>([
    ['user-p1', 'pat-1'],
    ['user-p2', 'pat-2'],
  ]);

  async findPatientIdByUserId(userId: string): Promise<string | null> {
    return this.patientMap.get(userId) ?? null;
  }

  async listByPatient(patientId: string): Promise<DependentRecord[]> {
    return [...this.items.values()].filter((d) => d.patientId === patientId);
  }

  async findByIdForPatient(
    dependentId: string,
    patientId: string
  ): Promise<DependentRecord | null> {
    const d = this.items.get(dependentId);
    return d && d.patientId === patientId ? d : null;
  }

  async create(input: {
    patientId: string;
    fullName: string;
    dateOfBirth: string;
    gender?: string | null;
    relationship: DependentRelationship;
  }): Promise<DependentRecord> {
    const now = new Date();
    const record: DependentRecord = {
      dependentId: `00000000-0000-4000-8000-${String(this.items.size + 1).padStart(12, '0')}`,
      patientId: input.patientId,
      fullName: input.fullName,
      dateOfBirth: input.dateOfBirth,
      gender: input.gender ?? null,
      relationship: input.relationship,
      createdAt: now,
      updatedAt: now,
    };
    this.items.set(record.dependentId, record);
    return record;
  }

  async delete(dependentId: string, patientId: string): Promise<boolean> {
    const d = this.items.get(dependentId);
    if (!d || d.patientId !== patientId) return false;
    this.items.delete(dependentId);
    return true;
  }
}

describe('020_dependents.sql', () => {
  const sql = fs.readFileSync(
    path.resolve(process.cwd(), 'src/db/migrations/020_dependents.sql'),
    'utf8'
  );

  it('creates patient_dependents and links appointments.dependent_id', () => {
    assert.match(sql, /CREATE TABLE IF NOT EXISTS patient_dependents/i);
    assert.match(sql, /relationship VARCHAR\(20\) NOT NULL CHECK/i);
    assert.match(sql, /ADD COLUMN IF NOT EXISTS dependent_id UUID/i);
  });
});

describe('Dependents API', () => {
  it('creates, lists, isolates, and deletes patient dependents', async () => {
    const dependentRepo = new InMemoryDependentRepository();
    const app = createApp({ dependentRepo });

    const tokenP1 = signAccessToken({
      sub: 'user-p1',
      role: 'PATIENT',
      email: 'p1@example.et',
    });
    const tokenP2 = signAccessToken({
      sub: 'user-p2',
      role: 'PATIENT',
      email: 'p2@example.et',
    });

    const createRes = await request(app)
      .post('/api/v1/dependents')
      .set('Authorization', `Bearer ${tokenP1}`)
      .send({
        fullName: 'Abebe Kebede Jr.',
        dateOfBirth: '2018-05-12',
        gender: 'MALE',
        relationship: 'CHILD',
      });
    assert.equal(createRes.status, 201);
    assert.equal(createRes.body.fullName, 'Abebe Kebede Jr.');
    assert.equal(createRes.body.relationship, 'CHILD');
    const depId = createRes.body.dependentId as string;

    const listP1 = await request(app)
      .get('/api/v1/dependents')
      .set('Authorization', `Bearer ${tokenP1}`);
    assert.equal(listP1.status, 200);
    assert.equal(listP1.body.items.length, 1);

    const listP2 = await request(app)
      .get('/api/v1/dependents')
      .set('Authorization', `Bearer ${tokenP2}`);
    assert.equal(listP2.status, 200);
    assert.equal(listP2.body.items.length, 0);

    const deleteByOther = await request(app)
      .delete(`/api/v1/dependents/${depId}`)
      .set('Authorization', `Bearer ${tokenP2}`);
    assert.equal(deleteByOther.status, 404);

    const deleteByOwner = await request(app)
      .delete(`/api/v1/dependents/${depId}`)
      .set('Authorization', `Bearer ${tokenP1}`);
    assert.equal(deleteByOwner.status, 200);
  });
});
