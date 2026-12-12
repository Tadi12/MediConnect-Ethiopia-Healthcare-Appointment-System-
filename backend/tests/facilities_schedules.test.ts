import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { describe, it } from 'node:test';
import request from 'supertest';
import { createApp } from '../src/app';
import {
  DoctorFilter,
  DoctorRecord,
  DoctorRepository,
  DoctorScheduleRecord,
  ScheduleExceptionRecord,
} from '../src/repositories/doctor.repository';
import {
  ApprovalPolicy,
  DepartmentRecord,
  FacilityFilter,
  FacilityRecord,
  FacilityRepository,
  haversineDistanceKm,
  VerificationStatus,
} from '../src/repositories/facility.repository';
import { signAccessToken } from '../src/utils/crypto';
import { generateSlotsForDate } from '../src/utils/slots';

class InMemoryFacilityRepository implements FacilityRepository {
  public facilities: FacilityRecord[] = [];
  public departments: DepartmentRecord[] = [];

  async listVerifiedFacilities(filter: FacilityFilter) {
    let matches = this.facilities.filter(
      (f) => f.verificationStatus === 'VERIFIED' && f.isActive
    );
    if (filter.q) {
      const q = filter.q.toLowerCase();
      matches = matches.filter(
        (f) =>
          f.name.toLowerCase().includes(q) ||
          f.city.toLowerCase().includes(q) ||
          (f.subCity && f.subCity.toLowerCase().includes(q))
      );
    }
    const items = matches.map((f) => {
      if (
        filter.lat !== undefined &&
        filter.lng !== undefined &&
        f.latitude !== null &&
        f.longitude !== null
      ) {
        return {
          ...f,
          distanceKm: haversineDistanceKm(
            filter.lat,
            filter.lng,
            f.latitude,
            f.longitude
          ),
        };
      }
      return f;
    });
    return { items, total: items.length };
  }

  async findFacilityById(facilityId: string): Promise<FacilityRecord | null> {
    return this.facilities.find((f) => f.facilityId === facilityId) || null;
  }

  async listDepartmentsByFacility(facilityId: string): Promise<DepartmentRecord[]> {
    return this.departments.filter((d) => d.facilityId === facilityId);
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
    const rec: FacilityRecord = {
      facilityId: crypto.randomUUID(),
      verifiedBy: null,
      name: input.name,
      facilityType: input.facilityType,
      region: input.region,
      city: input.city,
      subCity: input.subCity ?? null,
      address: input.address,
      latitude: input.latitude ?? null,
      longitude: input.longitude ?? null,
      phone: input.phone ?? null,
      operatingHours: input.operatingHours ?? null,
      approvalPolicy: input.approvalPolicy ?? 'MANUAL',
      cancelWindowHours: input.cancelWindowHours ?? 2,
      verificationStatus: 'PENDING',
      averageRating: 0,
      isActive: true,
    };
    this.facilities.push(rec);
    return rec;
  }

  async updateVerificationStatus(
    facilityId: string,
    status: VerificationStatus,
    verifiedBy: string
  ): Promise<FacilityRecord | null> {
    const fac = this.facilities.find((f) => f.facilityId === facilityId);
    if (!fac) return null;
    fac.verificationStatus = status;
    fac.verifiedBy = verifiedBy;
    return fac;
  }

  async createDepartment(input: {
    facilityId: string;
    name: string;
    description?: string;
  }): Promise<DepartmentRecord> {
    const dept: DepartmentRecord = {
      departmentId: crypto.randomUUID(),
      facilityId: input.facilityId,
      name: input.name,
      description: input.description ?? null,
      isActive: true,
    };
    this.departments.push(dept);
    return dept;
  }
}

class InMemoryDoctorRepository implements DoctorRepository {
  public doctors: DoctorRecord[] = [
    {
      doctorId: '11111111-1111-1111-1111-111111111111',
      userId: '22222222-2222-2222-2222-222222222222',
      facilityId: '33333333-3333-3333-3333-333333333333',
      departmentId: '44444444-4444-4444-4444-444444444444',
      specializationId: '55555555-5555-5555-5555-555555555555',
      fullName: 'Dr. Selamawit Tadesse',
      qualification: 'MD, Cardiologist',
      licenseNumber: 'ET-MD-9001',
      consultationFeeEtb: 500,
      bio: 'Senior cardiologist',
      spokenLanguages: 'English, Amharic',
      isActive: true,
    },
  ];
  public schedules: DoctorScheduleRecord[] = [];
  public exceptions: ScheduleExceptionRecord[] = [];
  public bookedTimes: string[] = ['09:00'];

  async listDoctors(_filter: DoctorFilter) {
    return { items: this.doctors, total: this.doctors.length };
  }

  async findDoctorById(doctorId: string): Promise<DoctorRecord | null> {
    return this.doctors.find((d) => d.doctorId === doctorId) || null;
  }

  async listSchedulesByDoctor(doctorId: string): Promise<DoctorScheduleRecord[]> {
    return this.schedules.filter((s) => s.doctorId === doctorId && s.isActive);
  }

  async findStaffFacilityId(): Promise<string | null> {
    return this.doctors[0]?.facilityId ?? null;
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
    const existing = input.scheduleId
      ? this.schedules.find((schedule) => schedule.scheduleId === input.scheduleId)
      : undefined;
    if (existing) {
      existing.startTime = input.startTime;
      existing.endTime = input.endTime;
      existing.breakStart = input.breakStart ?? null;
      existing.breakEnd = input.breakEnd ?? null;
      existing.slotDurationMin = input.slotDurationMin;
      existing.maxPatients = input.maxPatients ?? null;
      return existing;
    }
    const rec: DoctorScheduleRecord = {
      scheduleId: crypto.randomUUID(),
      doctorId: input.doctorId,
      facilityId: input.facilityId,
      dayOfWeek: input.dayOfWeek,
      startTime: input.startTime,
      endTime: input.endTime,
      breakStart: input.breakStart ?? null,
      breakEnd: input.breakEnd ?? null,
      slotDurationMin: input.slotDurationMin,
      maxPatients: input.maxPatients ?? null,
      isActive: true,
    };
    this.schedules.push(rec);
    return rec;
  }

  async setScheduleDayActive(input: {
    doctorId: string;
    dayOfWeek: number;
    isActive: boolean;
  }): Promise<boolean> {
    const matches = this.schedules.filter(
      (schedule) => schedule.doctorId === input.doctorId && schedule.dayOfWeek === input.dayOfWeek,
    );
    matches.forEach((schedule) => schedule.isActive = input.isActive);
    return matches.length > 0;
  }

  async createScheduleException(input: {
    doctorId: string;
    exceptionDate: string;
    isAvailable: boolean;
    customStartTime?: string;
    customEndTime?: string;
    reason?: string;
  }): Promise<ScheduleExceptionRecord> {
    const rec: ScheduleExceptionRecord = {
      exceptionId: crypto.randomUUID(),
      doctorId: input.doctorId,
      exceptionDate: input.exceptionDate,
      isAvailable: input.isAvailable,
      customStartTime: input.customStartTime ?? null,
      customEndTime: input.customEndTime ?? null,
      reason: input.reason ?? null,
    };
    this.exceptions.push(rec);
    return rec;
  }

  async findExceptionByDate(
    doctorId: string,
    date: string
  ): Promise<ScheduleExceptionRecord | null> {
    return (
      this.exceptions.find(
        (e) => e.doctorId === doctorId && e.exceptionDate === date
      ) || null
    );
  }

  async listBookedSlotStartsUtc(): Promise<string[]> {
    return this.bookedTimes;
  }

  async ensureSlotsForDate(
    _doctorId: string,
    slots: { scheduleId: string; slotStartUtc: string; slotEndUtc: string }[]
  ) {
    const map = new Map<string, { slotId: string; status: string }>();
    for (const s of slots) {
      map.set(s.slotStartUtc, { slotId: crypto.randomUUID(), status: 'AVAILABLE' });
    }
    return map;
  }
}

describe('Slot Generation Engine', () => {
  it('generates EAT->UTC slots excluding lunch breaks and unavailable exceptions', () => {
    const slots = generateSlotsForDate({
      date: '2026-12-07',
      startTime: '09:00',
      endTime: '13:00',
      breakStart: '12:00',
      breakEnd: '13:00',
      slotDurationMin: 30,
    });
    assert.equal(slots.length, 6);
    assert.equal(slots[0].startTimeEat, '09:00');
    assert.equal(slots[0].slotStartUtc, '2026-12-07T06:00:00.000Z');

    const offSlots = generateSlotsForDate({
      date: '2026-12-07',
      startTime: '09:00',
      endTime: '13:00',
      slotDurationMin: 30,
      exception: { isAvailable: false },
    });
    assert.equal(offSlots.length, 0);
  });
});

describe('Facilities, Admin Verification & Doctor Schedules API', () => {
  const facilityAdminToken = signAccessToken({
    sub: 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    role: 'FACILITY_ADMIN',
    email: 'facadmin@clinic.et',
  });
  const sysAdminToken = signAccessToken({
    sub: 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
    role: 'SYSTEM_ADMIN',
    email: 'sysadmin@mediconnect.et',
  });
  const patientToken = signAccessToken({
    sub: 'cccccccc-cccc-cccc-cccc-cccccccccccc',
    role: 'PATIENT',
    email: 'patient@mediconnect.et',
  });

  it('submits facility, restricts discovery until verified, and supports GPS sorting', async () => {
    const facilityRepo = new InMemoryFacilityRepository();
    const doctorRepo = new InMemoryDoctorRepository();
    const app = createApp({ facilityRepo, doctorRepo });

    // Submit facility as Facility Admin
    const createRes = await request(app)
      .post('/api/v1/facilities')
      .set('Authorization', `Bearer ${facilityAdminToken}`)
      .send({
        name: 'St. Paul Hospital',
        facilityType: 'Public Hospital',
        city: 'Addis Ababa',
        subCity: 'Gullele',
        address: 'Gullele Sub-City',
        latitude: 9.048,
        longitude: 38.728,
        approvalPolicy: 'AUTO_CONFIRM',
      });
    assert.equal(createRes.status, 201);
    const facId = createRes.body.facilityId;

    // Pending facility must not appear in public discovery
    const pendingList = await request(app).get('/api/v1/facilities');
    assert.equal(pendingList.status, 200);
    assert.equal(pendingList.body.total, 0);

    // Facility Admin cannot verify their own facility (403)
    const forbiddenVerify = await request(app)
      .patch(`/api/v1/admin/facilities/${facId}/verify`)
      .set('Authorization', `Bearer ${facilityAdminToken}`)
      .send({ verificationStatus: 'VERIFIED' });
    assert.equal(forbiddenVerify.status, 403);

    // System Admin verifies facility
    const verifyRes = await request(app)
      .patch(`/api/v1/admin/facilities/${facId}/verify`)
      .set('Authorization', `Bearer ${sysAdminToken}`)
      .send({ verificationStatus: 'VERIFIED' });
    assert.equal(verifyRes.status, 200);
    assert.equal(verifyRes.body.verificationStatus, 'VERIFIED');

    // Verified facility appears in discovery with distanceKm
    const verifiedList = await request(app).get(
      '/api/v1/facilities?q=Paul&lat=9.03&lng=38.74'
    );
    assert.equal(verifiedList.status, 200);
    assert.equal(verifiedList.body.total, 1);
    assert.equal(typeof verifiedList.body.items[0].distanceKm, 'number');
  });

  it('configures doctor schedule, blocks overlaps, computes slots, and detects exception conflicts', async () => {
    const facilityRepo = new InMemoryFacilityRepository();
    const doctorRepo = new InMemoryDoctorRepository();
    const app = createApp({ facilityRepo, doctorRepo });

    const doctorId = doctorRepo.doctors[0].doctorId;

    // 2026-12-07 is a Monday (dayOfWeek = 1)
    const schedRes = await request(app)
      .put(`/api/v1/doctors/${doctorId}/schedules`)
      .set('Authorization', `Bearer ${facilityAdminToken}`)
      .send({
        dayOfWeek: 1,
        startTime: '09:00',
        endTime: '11:00',
        slotDurationMin: 30,
      });
    assert.equal(schedRes.status, 200);

    // Overlapping schedule returns 409
    const overlapRes = await request(app)
      .put(`/api/v1/doctors/${doctorId}/schedules`)
      .set('Authorization', `Bearer ${facilityAdminToken}`)
      .send({
        dayOfWeek: 1,
        startTime: '10:00',
        endTime: '12:00',
        slotDurationMin: 30,
      });
    assert.equal(overlapRes.status, 409);

    // Fetch slots for 2026-12-07 (09:00 is marked BOOKED, remaining 3 are AVAILABLE)
    const slotsRes = await request(app)
      .get(`/api/v1/doctors/${doctorId}/slots?date=2026-12-07`)
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(slotsRes.status, 200);
    assert.equal(slotsRes.body.slots.length, 4);
    assert.equal(slotsRes.body.slots[0].status, 'BOOKED');
    assert.equal(slotsRes.body.slots[1].status, 'AVAILABLE');

    // Add exception on 2026-12-07 and verify conflict detection
    const excRes = await request(app)
      .post(`/api/v1/doctors/${doctorId}/exceptions`)
      .set('Authorization', `Bearer ${facilityAdminToken}`)
      .send({
        exceptionDate: '2026-12-07',
        isAvailable: false,
        reason: 'Medical conference',
      });
    assert.equal(excRes.status, 201);
    assert.equal(excRes.body.requiresBulkTriage, true);
    assert.deepEqual(excRes.body.conflictingAppointmentTimesEat, ['09:00']);
  });
});
