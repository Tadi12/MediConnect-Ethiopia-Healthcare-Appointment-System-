import { DoctorFilter, DoctorRepository } from '../repositories/doctor.repository';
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

    if (input.startTime >= input.endTime) {
      throw new AppError(400, 'startTime must be before endTime', 'INVALID_TIME_RANGE');
    }

    const existing = await this.repo.listSchedulesByDoctor(input.doctorId);
    const overlaps = existing.some(
      (s) =>
        s.dayOfWeek === input.dayOfWeek &&
        input.startTime < s.endTime &&
        input.endTime > s.startTime
    );
    if (overlaps) {
      throw new AppError(
        409,
        'Schedule overlaps with an existing working block for this day',
        'SCHEDULE_OVERLAP'
      );
    }

    return this.repo.upsertWeeklySchedule({
      ...input,
      facilityId: doctor.facilityId,
    });
  }

  async addException(input: {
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
      const isBooked =
        bookedStartTimesEat.has(slot.startTimeEat) ||
        (persisted && persisted.status !== 'AVAILABLE');
      return {
        slotId: persisted?.slotId ?? slot.slotStartUtc,
        slotStartUtc: slot.slotStartUtc,
        slotEndUtc: slot.slotEndUtc,
        startTimeEat: slot.startTimeEat,
        endTimeEat: slot.endTimeEat,
        status: isBooked ? 'BOOKED' : 'AVAILABLE',
      };
    });
  }
}
