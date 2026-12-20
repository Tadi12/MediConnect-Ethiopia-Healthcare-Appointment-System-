import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { describe, it } from 'node:test';
import request from 'supertest';
import { createApp } from '../src/app';
import {
  AppointmentRecord,
  AppointmentRepository,
  AppointmentStatus,
  BookAppointmentInput,
  ReviewRecord,
} from '../src/repositories/appointment.repository';
import {
  DoctorFilter,
  DoctorRecord,
  DoctorRepository,
  DoctorScheduleRecord,
  FacilityStaffRecord,
  ScheduleExceptionRecord,
} from '../src/repositories/doctor.repository';
import { signAccessToken } from '../src/utils/crypto';
import { signQrPayload } from '../src/utils/qr';

const facilityA = '11111111-1111-1111-1111-111111111111';
const facilityB = '22222222-2222-2222-2222-222222222222';
const specId = '33333333-3333-3333-3333-333333333333';

const adminAUser = 'aaaa1111-1111-1111-1111-111111111111';
const adminBUser = 'bbbb2222-2222-2222-2222-222222222222';
const docAUser = 'cccc1111-1111-1111-1111-111111111111';
const docBUser = 'dddd2222-2222-2222-2222-222222222222';
const docAId = 'eeee1111-1111-1111-1111-111111111111';
const docBId = 'ffff2222-2222-2222-2222-222222222222';
const receptionUser = '99991111-1111-1111-1111-111111111111';
const receptionBUser = '99992222-2222-2222-2222-222222222222';
const patient1User = '77771111-1111-1111-1111-111111111111';
const patient2User = '88882222-2222-2222-2222-222222222222';

class IsolationDoctorRepo implements DoctorRepository {
  doctors: DoctorRecord[] = [
    {
      doctorId: docAId,
      userId: docAUser,
      facilityId: facilityA,
      departmentId: 'dept-a',
      specializationId: specId,
      fullName: 'Dr. A',
      qualification: 'MD',
      licenseNumber: 'LIC-A',
      consultationFeeEtb: 400,
      bio: null,
      spokenLanguages: 'English',
      isActive: true,
    },
    {
      doctorId: docBId,
      userId: docBUser,
      facilityId: facilityB,
      departmentId: 'dept-b',
      specializationId: specId,
      fullName: 'Dr. B',
      qualification: 'MD',
      licenseNumber: 'LIC-B',
      consultationFeeEtb: 500,
      bio: null,
      spokenLanguages: 'English',
      isActive: true,
    },
  ];

  async listDoctors(_filter: DoctorFilter) {
    return { items: this.doctors, total: this.doctors.length };
  }
  async findDoctorById(id: string) {
    return this.doctors.find((d) => d.doctorId === id) ?? null;
  }
  async findStaffFacilityId(userId: string) {
    if (userId === adminAUser) return facilityA;
    if (userId === adminBUser) return facilityB;
    return null;
  }
  async listFacilityStaff(facilityId: string): Promise<FacilityStaffRecord[]> {
    return this.doctors
      .filter((d) => d.facilityId === facilityId)
      .map((d) => ({
        userId: d.userId,
        facilityId: d.facilityId,
        fullName: d.fullName,
        email: `${d.doctorId}@example.et`,
        phoneE164: '+251911000000',
        role: 'DOCTOR',
        isActive: d.isActive,
        doctorId: d.doctorId,
      }));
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
  }): Promise<DoctorRecord> {
    const doc: DoctorRecord = {
      doctorId: crypto.randomUUID(),
      userId: crypto.randomUUID(),
      facilityId: input.facilityId,
      departmentId: input.departmentId ?? 'dept',
      specializationId: input.specializationId,
      fullName: input.fullName,
      qualification: input.qualification ?? null,
      licenseNumber: input.licenseNumber,
      consultationFeeEtb: input.consultationFeeEtb,
      bio: null,
      spokenLanguages: 'English',
      isActive: true,
    };
    this.doctors.push(doc);
    return doc;
  }
  async setDoctorActive(doctorId: string, isActive: boolean) {
    const doc = this.doctors.find((d) => d.doctorId === doctorId);
    if (!doc) return null;
    doc.isActive = isActive;
    return doc;
  }
  async listSchedulesByDoctor(): Promise<DoctorScheduleRecord[]> {
    return [];
  }
  async upsertWeeklySchedule(): Promise<DoctorScheduleRecord> {
    throw new Error('unused');
  }
  async createScheduleException(): Promise<ScheduleExceptionRecord> {
    throw new Error('unused');
  }
  async findExceptionByDate() {
    return null;
  }
  async listBookedSlotStartsUtc() {
    return [];
  }
  async ensureSlotsForDate() {
    return new Map();
  }
}

class IsolationAppointmentRepo implements AppointmentRepository {
  slots = new Map<
    string,
    {
      slotId: string;
      doctorId: string;
      facilityId: string;
      status: 'AVAILABLE' | 'RESERVED' | 'BOOKED';
      slotStartUtc: Date;
      slotEndUtc: Date;
    }
  >();
  appointments: AppointmentRecord[] = [];

  async findById(id: string) {
    return this.appointments.find((a) => a.appointmentId === id) ?? null;
  }
  async findByIdempotencyKey(key: string) {
    return this.appointments.find((a) => a.idempotencyKey === key) ?? null;
  }
  async findPatientIdByUserId(userId: string) {
    return userId;
  }
  async findDoctorUserIdByDoctorId(doctorId: string) {
    if (doctorId === docAId) return docAUser;
    if (doctorId === docBId) return docBUser;
    return null;
  }
  async listMyAppointments(input: { userId: string; role: 'PATIENT' | 'DOCTOR' }) {
    const items = this.appointments.filter((a) =>
      input.role === 'PATIENT'
        ? a.patientId === input.userId
        : (input.userId === docAUser ? a.doctorId === docAId : a.doctorId === docBId)
    );
    return { items, total: items.length };
  }
  async listDoctorQueue(input: { userId: string }) {
    const targetDocId = input.userId === docAUser ? docAId : docBId;
    return this.appointments.filter((a) => a.doctorId === targetDocId);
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
  ) {
    const slot = this.slots.get(input.slotId);
    if (!slot) throw new Error('SLOT_NOT_FOUND');
    if (slot.doctorId !== input.doctorId || slot.facilityId !== input.facilityId) {
      throw new Error('DOCTOR_FACILITY_MISMATCH');
    }
    if (slot.status !== 'AVAILABLE') throw new Error('SLOT_UNAVAILABLE');
    const out = resolveOutcome({
      approvalPolicy: 'MANUAL',
      slotStartUtc: slot.slotStartUtc,
      slotEndUtc: slot.slotEndUtc,
    });
    slot.status = out.slotStatus;
    const appt: AppointmentRecord = {
      appointmentId: crypto.randomUUID(),
      patientId: input.patientId,
      doctorId: input.doctorId,
      facilityId: input.facilityId,
      slotId: input.slotId,
      referenceCode: out.referenceCode,
      idempotencyKey: input.idempotencyKey,
      appointmentDate: '2026-12-20',
      startTime: '09:00',
      endTime: '09:30',
      visitType: input.visitType,
      reasonForVisit: input.reasonForVisit ?? null,
      rejectionReason: null,
      status: out.status,
      qrTokenHash: out.qrTokenHash,
      createdAt: new Date(),
    };
    this.appointments.push(appt);
    return { appointment: appt, deduplicated: false };
  }
  async updateStatus(input: {
    appointmentId: string;
    status: AppointmentStatus;
    rejectionReason?: string | null;
    releaseSlot?: boolean;
    qrTokenHash?: string | null;
  }) {
    const appt = this.appointments.find((a) => a.appointmentId === input.appointmentId);
    if (!appt) return null;
    appt.status = input.status;
    if (input.rejectionReason) appt.rejectionReason = input.rejectionReason;
    const slot = this.slots.get(appt.slotId);
    if (input.releaseSlot && slot) {
      slot.status = 'AVAILABLE';
    } else if ((input.status === 'Approved' || input.status === 'Confirmed') && slot) {
      slot.status = 'BOOKED';
      const payload = {
        appointmentId: appt.appointmentId,
        referenceCode: appt.referenceCode,
        patientId: appt.patientId,
        facilityId: appt.facilityId,
        exp: Math.floor(Date.now() / 1000) + 3600,
      };
      const signed = signQrPayload(payload);
      appt.qrTokenHash = signed.tokenHash;
      appt.qrPayload = { ...payload, hmac: signed.hmac };
    }
    return appt;
  }
  async rescheduleAtomically(): Promise<AppointmentRecord> {
    throw new Error('unused');
  }
  async expirePendingBefore() {
    return 0;
  }
  async expirePendingNow() {
    let count = 0;
    for (const appt of this.appointments) {
      if (appt.status === 'Pending' && Date.now() - appt.createdAt.getTime() > 24 * 3600_000) {
        appt.status = 'Expired';
        const slot = this.slots.get(appt.slotId);
        if (slot) slot.status = 'AVAILABLE';
        count++;
      }
    }
    return count;
  }
  async createReview(): Promise<ReviewRecord> {
    throw new Error('unused');
  }
  async getFacilityCancelWindowHours() {
    return 2;
  }
  async getFacilityNoShowPolicy() {
    return { threshold: null, windowHours: null };
  }
  async findNoShowCooldownUntil() {
    return null;
  }
}

describe('Security & Data Isolation Rules (12 Scenarios)', () => {
  const adminAToken = signAccessToken({ sub: adminAUser, role: 'FACILITY_ADMIN' });
  const docAToken = signAccessToken({ sub: docAUser, role: 'DOCTOR' });
  const docBToken = signAccessToken({ sub: docBUser, role: 'DOCTOR' });
  const receptionToken = signAccessToken({ sub: receptionUser, role: 'CHECK_IN_STAFF' });
  const receptionBToken = signAccessToken({ sub: receptionBUser, role: 'CHECK_IN_STAFF' });
  const staffFacilityResolver = async (userId: string) => {
    if (userId === receptionUser) return facilityA;
    if (userId === receptionBUser) return facilityB;
    return null;
  };
  const p1Token = signAccessToken({ sub: patient1User, role: 'PATIENT' });
  const p2Token = signAccessToken({ sub: patient2User, role: 'PATIENT' });

  it('1-3: enforces Facility Admin data isolation for staff viewing, creation, and deactivation', async () => {
    const doctorRepo = new IsolationDoctorRepo();
    const app = createApp({ doctorRepo });

    // 1. Admin A views staff -> only Facility A's Dr. A, never Facility B's Dr. B
    const listRes = await request(app)
      .get('/api/v1/doctors/staff')
      .set('Authorization', `Bearer ${adminAToken}`);
    assert.equal(listRes.status, 200);
    assert.equal(listRes.body.items.length, 1);
    assert.equal(listRes.body.items[0].facilityId, facilityA);

    // 2. Admin A cannot create doctor under Facility B -> 403
    const createRes = await request(app)
      .post('/api/v1/doctors')
      .set('Authorization', `Bearer ${adminAToken}`)
      .send({
        email: 'newdoc@b.et',
        phone: '0911223344',
        password: 'Password123!',
        facilityId: facilityB,
        specializationId: specId,
        fullName: 'Dr. Cross',
        licenseNumber: 'LIC-CROSS',
      });
    assert.equal(createRes.status, 403);

    // 3. Admin A cannot deactivate Facility B's doctor -> 403
    const deactRes = await request(app)
      .patch(`/api/v1/doctors/${docBId}/status`)
      .set('Authorization', `Bearer ${adminAToken}`)
      .send({ isActive: false });
    assert.equal(deactRes.status, 403);
  });

  it('4-12: enforces reception-only approval, ownership, facility match, double-booking, QR generation, and slot release', async () => {
    const apptRepo = new IsolationAppointmentRepo();
    const slot1 = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1';
    const slot2 = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2';
    const slotB = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1';
    const futureStart = new Date(Date.now() + 48 * 3600_000);
    const futureEnd = new Date(futureStart.getTime() + 1800_000);

    apptRepo.slots.set(slot1, {
      slotId: slot1,
      doctorId: docAId,
      facilityId: facilityA,
      status: 'AVAILABLE',
      slotStartUtc: futureStart,
      slotEndUtc: futureEnd,
    });
    apptRepo.slots.set(slot2, {
      slotId: slot2,
      doctorId: docAId,
      facilityId: facilityA,
      status: 'AVAILABLE',
      slotStartUtc: futureStart,
      slotEndUtc: futureEnd,
    });
    apptRepo.slots.set(slotB, {
      slotId: slotB,
      doctorId: docBId,
      facilityId: facilityB,
      status: 'AVAILABLE',
      slotStartUtc: futureStart,
      slotEndUtc: futureEnd,
    });

    const app = createApp({
      appointmentRepo: apptRepo,
      staffFacilityResolver,
    });

    // 9. Patient cannot book doctor belonging to Facility B under Facility A
    const mismatchRes = await request(app)
      .post('/api/v1/appointments')
      .set('Authorization', `Bearer ${p1Token}`)
      .send({
        doctorId: docBId,
        facilityId: facilityA,
        slotId: slotB,
        idempotencyKey: crypto.randomUUID(),
        visitType: 'INITIAL',
      });
    assert.equal(mismatchRes.status, 400);

    // 10. Two patients cannot reserve the same slot
    const [b1, b2] = await Promise.all([
      request(app)
        .post('/api/v1/appointments')
        .set('Authorization', `Bearer ${p1Token}`)
        .send({
          doctorId: docAId,
          facilityId: facilityA,
          slotId: slot1,
          idempotencyKey: crypto.randomUUID(),
          visitType: 'INITIAL',
        }),
      request(app)
        .post('/api/v1/appointments')
        .set('Authorization', `Bearer ${p2Token}`)
        .send({
          doctorId: docAId,
          facilityId: facilityA,
          slotId: slot1,
          idempotencyKey: crypto.randomUUID(),
          visitType: 'INITIAL',
        }),
    ]);
    const statuses = [b1.status, b2.status].sort();
    assert.deepEqual(statuses, [201, 409]);
    const apptId = (b1.status === 201 ? b1.body : b2.body).appointmentId as string;
    const ownerToken = b1.status === 201 ? p1Token : p2Token;
    const otherPatientToken = b1.status === 201 ? p2Token : p1Token;

    // 4. Doctor B cannot see Doctor A's private queue
    const docBQueue = await request(app)
      .get('/api/v1/appointments/doctor-queue')
      .set('Authorization', `Bearer ${docBToken}`);
    assert.equal(docBQueue.status, 200);
    assert.equal(docBQueue.body.items.length, 0);

    // 5. Doctor B cannot approve Doctor A's appointment -> 400 (doctors cannot approve)
    const docBApprove = await request(app)
      .patch(`/api/v1/appointments/${apptId}/status`)
      .set('Authorization', `Bearer ${docBToken}`)
      .send({ status: 'Confirmed' });
    assert.equal(docBApprove.status, 400);

    // 6. Facility Admin cannot approve/reject -> 403
    const adminApprove = await request(app)
      .patch(`/api/v1/reception/appointments/${apptId}/approve`)
      .set('Authorization', `Bearer ${adminAToken}`);
    assert.equal(adminApprove.status, 403);

    // 7. Receptionist of Facility B cannot approve Facility A's appointment -> 403
    const recApprove = await request(app)
      .patch(`/api/v1/reception/appointments/${apptId}/approve`)
      .set('Authorization', `Bearer ${receptionBToken}`);
    assert.equal(recApprove.status, 403);

    // 8. Other patient cannot cancel/access owner's appointment -> 403
    const otherCancel = await request(app)
      .patch(`/api/v1/appointments/${apptId}/cancel`)
      .set('Authorization', `Bearer ${otherPatientToken}`);
    assert.equal(otherCancel.status, 403);
    assert.ok(ownerToken);

    // 11. Assigned Doctor A cannot approve via the doctor status route -> 400
    const docAApprove = await request(app)
      .patch(`/api/v1/appointments/${apptId}/status`)
      .set('Authorization', `Bearer ${docAToken}`)
      .send({ status: 'Confirmed' });
    assert.equal(docAApprove.status, 400);

    // Reception of Facility A approves -> Approved + QR ticket generated
    const recAApprove = await request(app)
      .patch(`/api/v1/reception/appointments/${apptId}/approve`)
      .set('Authorization', `Bearer ${receptionToken}`);
    assert.equal(recAApprove.status, 200);
    assert.equal(recAApprove.body.status, 'Approved');
    assert.ok(recAApprove.body.qrTokenHash);
    assert.ok(recAApprove.body.qrPayload);

    // 12. Rejected appointment releases its temporary slot
    const book2 = await request(app)
      .post('/api/v1/appointments')
      .set('Authorization', `Bearer ${p2Token}`)
      .send({
        doctorId: docAId,
        facilityId: facilityA,
        slotId: slot2,
        idempotencyKey: crypto.randomUUID(),
        visitType: 'INITIAL',
      });
    assert.equal(book2.status, 201);
    assert.equal(apptRepo.slots.get(slot2)!.status, 'RESERVED');

    const reject2 = await request(app)
      .patch(`/api/v1/reception/appointments/${book2.body.appointmentId}/reject`)
      .set('Authorization', `Bearer ${receptionToken}`)
      .send({ rejectionReason: 'Doctor unavailable' });
    assert.equal(reject2.status, 200);
    assert.equal(apptRepo.slots.get(slot2)!.status, 'AVAILABLE');
  });
});
