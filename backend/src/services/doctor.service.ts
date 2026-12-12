import { DoctorFilter, DoctorRepository } from '../repositories/doctor.repository';
import { hashPassword } from '../utils/crypto';
import { normalizeEthiopianPhone } from '../utils/phone';
import { generateSlotsForDate } from '../utils/slots';
import { AppError } from './auth.service';

export class DoctorService {
  constructor(private readonly repo: DoctorRepository) {}

  async listDoctors(filter: DoctorFilter) {
    return this.repo.listDoctors(filter);
  }

  async getById(doctorId: string) {
    const doctor = await this.repo.findDoctorById(doctorId);
    if (!doctor) {
      throw new AppError(404, 'Doctor not found', 'DOCTOR_NOT_FOUND');
    }
    const schedules = await this.repo.listSchedulesByDoctor(doctorId);
    return { ...doctor, schedules };
  }

  async configureSchedule(input: {
    userId: string;
    role: 'DOCTOR' | 'FACILITY_ADMIN';
    scheduleId?: string;
    doctorId: string;
    dayOfWeek: number;
    startTime: string;
    endTime: string;
    breakStart?: string;
    breakEnd?: string;
    slotDurationMin: 15 | 20 | 30;
    maxPatients?: number;
  }) {
    const doctor = await this.repo.findDoctorById(input.doctorId);
    if (!doctor) {
      throw new AppError(404, 'Doctor not found', 'DOCTOR_NOT_FOUND');
    }
    const canManage = input.role === 'DOCTOR'
      ? doctor.userId === input.userId
      : (await this.repo.findStaffFacilityId?.(input.userId)) === doctor.facilityId;
    if (!canManage) {
      throw new AppError(403, 'You cannot manage this doctor schedule', 'FORBIDDEN_DOCTOR_SCHEDULE');
    }

    if (input.startTime >= input.endTime) {
      throw new AppError(400, 'startTime must be before endTime', 'INVALID_TIME_RANGE');
    }

    const existing = await this.repo.listSchedulesByDoctor(input.doctorId);
    if (input.scheduleId && !existing.some(
      (schedule) => schedule.scheduleId === input.scheduleId && schedule.dayOfWeek === input.dayOfWeek
    )) {
      throw new AppError(404, 'Schedule block not found', 'SCHEDULE_NOT_FOUND');
    }
    const overlaps = existing.some(
      (schedule) =>
        schedule.dayOfWeek === input.dayOfWeek &&
        schedule.scheduleId !== input.scheduleId &&
        input.startTime < schedule.endTime &&
        input.endTime > schedule.startTime
    );
    if (overlaps) {
      throw new AppError(409, 'Schedule overlaps with an existing working block for this day', 'SCHEDULE_OVERLAP');
    }

    return this.repo.upsertWeeklySchedule({
      ...input,
      facilityId: doctor.facilityId,
    });
  }

  async setSlotBlocked(input: {
    userId: string;
    doctorId: string;
    slotId: string;
    isBlocked: boolean;
  }) {
    const doctor = await this.repo.findDoctorById(input.doctorId);
    if (!doctor) {
      throw new AppError(404, 'Doctor not found', 'DOCTOR_NOT_FOUND');
    }
    if (doctor.userId !== input.userId) {
      throw new AppError(
        403,
        'You can only manage your own appointment slots',
        'FORBIDDEN_DOCTOR_SLOT'
      );
    }
    if (!this.repo.setSlotBlocked) {
      throw new AppError(501, 'Slot availability updates are not supported', 'NOT_SUPPORTED');
    }
    const updated = await this.repo.setSlotBlocked(input);
    if (!updated) {
      throw new AppError(
        409,
        'This slot is booked, unavailable, or has already started',
        'SLOT_NOT_TOGGLEABLE'
      );
    }
    return updated;
  }

  async setScheduleDayActive(input: {
    userId: string;
    role: 'DOCTOR' | 'FACILITY_ADMIN';
    doctorId: string;
    dayOfWeek: number;
    isActive: boolean;
  }) {
    const doctor = await this.repo.findDoctorById(input.doctorId);
    if (!doctor) {
      throw new AppError(404, 'Doctor not found', 'DOCTOR_NOT_FOUND');
    }
    const canManage = input.role === 'DOCTOR'
      ? doctor.userId === input.userId
      : (await this.repo.findStaffFacilityId?.(input.userId)) === doctor.facilityId;
    if (!canManage) {
      throw new AppError(403, 'You cannot manage this doctor schedule', 'FORBIDDEN_DOCTOR_SCHEDULE');
    }
    if (!this.repo.setScheduleDayActive) {
      throw new AppError(501, 'Schedule updates are not supported', 'NOT_SUPPORTED');
    }
    return this.repo.setScheduleDayActive(input);
  }

  async addException(input: {
    userId: string;
    role: 'DOCTOR' | 'FACILITY_ADMIN';
    doctorId: string;
    exceptionDate: string;
    isAvailable: boolean;
    customStartTime?: string;
    customEndTime?: string;
    reason?: string;
  }) {
    const doctor = await this.repo.findDoctorById(input.doctorId);
    if (!doctor) {
      throw new AppError(404, 'Doctor not found', 'DOCTOR_NOT_FOUND');
    }
    const canManage = input.role === 'DOCTOR'
      ? doctor.userId === input.userId
      : (await this.repo.findStaffFacilityId?.(input.userId)) === doctor.facilityId;
    if (!canManage) {
      throw new AppError(403, 'You cannot manage this doctor schedule', 'FORBIDDEN_DOCTOR_SCHEDULE');
    }

    const exception = await this.repo.createScheduleException(input);
    const impactedTimes = await this.repo.listBookedSlotStartsUtc(
      input.doctorId,
      input.exceptionDate
    );

    return {
      exception,
      conflictingAppointmentTimesEat: impactedTimes,
      requiresBulkTriage: impactedTimes.length > 0,
    };
  }

  async getAvailableSlots(doctorId: string, dateYmd: string) {
    const doctor = await this.repo.findDoctorById(doctorId);
    if (!doctor) {
      throw new AppError(404, 'Doctor not found', 'DOCTOR_NOT_FOUND');
    }

    const dayOfWeek = new Date(`${dateYmd}T12:00:00+03:00`).getDay();
    const schedules = (await this.repo.listSchedulesByDoctor(doctorId)).filter(
      (s) => s.dayOfWeek === dayOfWeek
    );
    const exception = await this.repo.findExceptionByDate(doctorId, dateYmd);
    const bookedStartTimesEat = new Set(
      await this.repo.listBookedSlotStartsUtc(doctorId, dateYmd)
    );

    const generated = schedules.flatMap((s) =>
      generateSlotsForDate({
        date: dateYmd,
        startTime: s.startTime,
        endTime: s.endTime,
        breakStart: s.breakStart,
        breakEnd: s.breakEnd,
        slotDurationMin: s.slotDurationMin,
        exception,
      }).map((slot) => ({ ...slot, scheduleId: s.scheduleId }))
    );

    const persistedMap = await this.repo.ensureSlotsForDate(
      doctorId,
      generated.map((s) => ({
        scheduleId: s.scheduleId,
        slotStartUtc: s.slotStartUtc,
        slotEndUtc: s.slotEndUtc,
      }))
    );

    return generated.map((slot) => {
      const persisted = persistedMap.get(slot.slotStartUtc);
      const status = bookedStartTimesEat.has(slot.startTimeEat)
        ? 'BOOKED'
        : persisted?.status === 'BLOCKED'
            ? 'BLOCKED'
            : 'AVAILABLE';
      return {
        slotId: persisted?.slotId ?? slot.slotStartUtc,
        slotStartUtc: slot.slotStartUtc,
        slotEndUtc: slot.slotEndUtc,
        startTimeEat: slot.startTimeEat,
        endTimeEat: slot.endTimeEat,
        status,
      };
    });
  }

  async listSpecializations() {
    if (!this.repo.listSpecializations) return [];
    return this.repo.listSpecializations();
  }

  async getMyProfile(userId: string) {
    if (!this.repo.findDoctorByUserId) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const doctor = await this.repo.findDoctorByUserId(userId);
    if (!doctor) {
      throw new AppError(404, 'Doctor profile not found', 'DOCTOR_NOT_FOUND');
    }
    const schedules = await this.repo.listSchedulesByDoctor(doctor.doctorId);
    const notificationPreferences = await this.repo.getDoctorNotificationPreferences?.(userId) ?? {
      appointmentRequests: true,
      patientCheckinAlerts: true,
    };
    return { ...doctor, schedules, notificationPreferences };
  }

  async updateMyProfile(
    userId: string,
    patch: {
      fullName?: string;
      qualification?: string | null;
      bio?: string | null;
      consultationFeeEtb?: number;
      spokenLanguages?: string;
      profilePictureUrl?: string | null;
      yearsExperience?: number;
      notificationPreferences?: {
        appointmentRequests: boolean;
        patientCheckinAlerts: boolean;
      };
    }
  ) {
    if (!this.repo.updateDoctorProfile) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const { notificationPreferences, ...profilePatch } = patch;
    const updated = await this.repo.updateDoctorProfile(userId, profilePatch);
    if (!updated) {
      throw new AppError(404, 'Doctor profile not found', 'DOCTOR_NOT_FOUND');
    }
    if (notificationPreferences) {
      if (!this.repo.updateDoctorNotificationPreferences) {
        throw new AppError(501, 'Notification preferences are not supported', 'NOT_SUPPORTED');
      }
      const preferences = await this.repo.updateDoctorNotificationPreferences(userId, notificationPreferences);
      if (!preferences) throw new AppError(404, 'Doctor profile not found', 'DOCTOR_NOT_FOUND');
      return { ...updated, notificationPreferences: preferences };
    }
    return updated;
  }

  async requireAdminFacilityId(adminUserId: string): Promise<string> {
    if (!this.repo.findStaffFacilityId) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const facilityId = await this.repo.findStaffFacilityId(adminUserId);
    if (!facilityId) {
      throw new AppError(
        403,
        'Facility administrator is not assigned to any facility',
        'NO_FACILITY_ASSIGNMENT'
      );
    }
    return facilityId;
  }

  async listFacilityStaffForAdmin(adminUserId: string, q?: string) {
    const facilityId = await this.requireAdminFacilityId(adminUserId);
    if (!this.repo.listFacilityStaff) return [];
    return this.repo.listFacilityStaff(facilityId, q);
  }

  async createDoctorAccount(
    input: {
      email: string;
      phone: string;
      password: string;
      facilityId: string;
      departmentId?: string;
      specializationId: string;
      fullName: string;
      qualification?: string;
      licenseNumber: string;
      consultationFeeEtb: number;
      bio?: string;
      spokenLanguages?: string;
    },
    actorAdminUserId?: string
  ) {
    if (actorAdminUserId && this.repo.findStaffFacilityId) {
      const adminFacilityId = await this.requireAdminFacilityId(actorAdminUserId);
      if (input.facilityId !== adminFacilityId) {
        throw new AppError(
          403,
          'Facility administrators can only create doctors in their own facility',
          'FORBIDDEN_FACILITY'
        );
      }
    }
    if (!this.repo.createDoctorWithUser) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const phoneE164 = normalizeEthiopianPhone(input.phone);
    if (!phoneE164) {
      throw new AppError(400, 'Invalid Ethiopian phone number', 'INVALID_PHONE');
    }
    const passwordHash = await hashPassword(input.password);
    return this.repo.createDoctorWithUser({
      email: input.email,
      phoneE164,
      passwordHash,
      facilityId: input.facilityId,
      departmentId: input.departmentId,
      specializationId: input.specializationId,
      fullName: input.fullName,
      qualification: input.qualification,
      licenseNumber: input.licenseNumber,
      consultationFeeEtb: input.consultationFeeEtb,
      bio: input.bio,
      spokenLanguages: input.spokenLanguages,
    });
  }

  async createReceptionistAccount(
    input: {
      email: string;
      phone: string;
      password: string;
      facilityId: string;
      fullName: string;
    },
    actorAdminUserId: string
  ) {
    const adminFacilityId = await this.requireAdminFacilityId(actorAdminUserId);
    if (input.facilityId !== adminFacilityId) {
      throw new AppError(
        403,
        'Facility administrators can only create receptionists in their own facility',
        'FORBIDDEN_FACILITY'
      );
    }
    if (!this.repo.createReceptionistWithUser) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const phoneE164 = normalizeEthiopianPhone(input.phone);
    if (!phoneE164) {
      throw new AppError(400, 'Invalid Ethiopian phone number', 'INVALID_PHONE');
    }
    const passwordHash = await hashPassword(input.password);
    return this.repo.createReceptionistWithUser({
      email: input.email,
      phoneE164,
      passwordHash,
      facilityId: adminFacilityId,
      fullName: input.fullName,
    });
  }

  async setDoctorActive(
    doctorId: string,
    isActive: boolean,
    actorAdminUserId?: string
  ) {
    if (actorAdminUserId && this.repo.findStaffFacilityId) {
      const adminFacilityId = await this.requireAdminFacilityId(actorAdminUserId);
      const doc = await this.repo.findDoctorById(doctorId);
      if (!doc) {
        throw new AppError(404, 'Doctor not found', 'DOCTOR_NOT_FOUND');
      }
      if (doc.facilityId !== adminFacilityId) {
        throw new AppError(
          403,
          'Facility administrators can only manage doctors in their own facility',
          'FORBIDDEN_FACILITY'
        );
      }
    }
    if (!this.repo.setDoctorActive) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const updated = await this.repo.setDoctorActive(doctorId, isActive);
    if (!updated) {
      throw new AppError(404, 'Doctor not found', 'DOCTOR_NOT_FOUND');
    }
    return updated;
  }

  async setStaffActive(
    targetUserId: string,
    isActive: boolean,
    actorAdminUserId: string
  ) {
    const adminFacilityId = await this.requireAdminFacilityId(actorAdminUserId);
    if (!this.repo.setFacilityStaffActive) {
      throw new AppError(501, 'Not supported', 'NOT_SUPPORTED');
    }
    const ok = await this.repo.setFacilityStaffActive(
      adminFacilityId,
      targetUserId,
      isActive
    );
    if (!ok) {
      throw new AppError(
        403,
        'Staff member does not belong to your facility',
        'FORBIDDEN_FACILITY'
      );
    }
    return { userId: targetUserId, isActive };
  }
}
