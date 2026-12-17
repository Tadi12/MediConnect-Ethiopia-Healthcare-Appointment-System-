import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import { createApp } from '../src/app';
import {
  AppointmentQueueStatus,
  AppointmentRecord,
  AppointmentRepository,
} from '../src/repositories/appointment.repository';
import { signAccessToken } from '../src/utils/crypto';

class QueueStubAppointmentRepository implements Partial<AppointmentRepository> {
  constructor(
    private readonly appts: Map<string, AppointmentRecord>,
    private readonly queues: Map<string, AppointmentQueueStatus>
  ) {}

  async findById(id: string): Promise<AppointmentRecord | null> {
    return this.appts.get(id) ?? null;
  }

  async findPatientIdByUserId(userId: string): Promise<string | null> {
    return userId === 'user-p1' ? 'pat-1' : 'pat-2';
  }

  async getQueueStatus(id: string): Promise<AppointmentQueueStatus | null> {
    return this.queues.get(id) ?? null;
  }
}

describe('GET /api/v1/appointments/:id/queue-status', () => {
  it('returns queue position and estimated wait time for the owning patient and forbids others', async () => {
    const apptId = '00000000-0000-4000-8000-000000000101';
    const appts = new Map<string, AppointmentRecord>([
      [
        apptId,
        {
          appointmentId: apptId,
          patientId: 'pat-1',
          doctorId: 'doc-1',
          facilityId: 'fac-1',
          slotId: 'slot-1',
          referenceCode: 'MC-Q1',
          idempotencyKey: 'idem-1',
          appointmentDate: '2026-12-17',
          startTime: '09:00',
          endTime: '09:20',
          visitType: 'INITIAL',
          reasonForVisit: null,
          rejectionReason: null,
          status: 'Checked-In',
          qrTokenHash: null,
          createdAt: new Date(),
        },
      ],
    ]);
    const queues = new Map<string, AppointmentQueueStatus>([
      [
        apptId,
        {
          appointmentId: apptId,
          status: 'Checked-In',
          queuePosition: 3,
          checkedInAhead: 2,
          avgConsultationMinutes: 20,
          estimatedWaitMinutes: 40,
          checkedInAt: '2026-12-17T06:05:00.000Z',
        },
      ],
    ]);

    const app = createApp({
      appointmentRepo: new QueueStubAppointmentRepository(
        appts,
        queues
      ) as unknown as AppointmentRepository,
    });

    const tokenOwner = signAccessToken({
      sub: 'user-p1',
      role: 'PATIENT',
      email: 'p1@example.et',
    });
    const tokenOther = signAccessToken({
      sub: 'user-p2',
      role: 'PATIENT',
      email: 'p2@example.et',
    });

    const okRes = await request(app)
      .get(`/api/v1/appointments/${apptId}/queue-status`)
      .set('Authorization', `Bearer ${tokenOwner}`);
    assert.equal(okRes.status, 200);
    assert.equal(okRes.body.queuePosition, 3);
    assert.equal(okRes.body.checkedInAhead, 2);
    assert.equal(okRes.body.avgConsultationMinutes, 20);
    assert.equal(okRes.body.estimatedWaitMinutes, 40);

    const forbiddenRes = await request(app)
      .get(`/api/v1/appointments/${apptId}/queue-status`)
      .set('Authorization', `Bearer ${tokenOther}`);
    assert.equal(forbiddenRes.status, 403);
  });
});
