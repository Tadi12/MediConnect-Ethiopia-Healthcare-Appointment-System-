import { RtcRole, RtcTokenBuilder } from 'agora-token';
import { AppointmentRepository } from '../repositories/appointment.repository';
import { AppError } from './auth.service';

export const VIDEO_TOKEN_TTL_SECONDS = 3600;
export const VIDEO_JOIN_MINUTES_BEFORE_START = 10;
export const VIDEO_JOIN_MINUTES_AFTER_END = 30;

// Payment must be complete: 'Approved' means the deposit is still pending.
const JOINABLE_STATUSES = ['Confirmed', 'Checked-In', 'In-Consultation'];

export interface VideoTokenResult {
  appId: string;
  channelName: string;
  token: string;
  uid: number;
  expiresInSeconds: number;
}

export class VideoService {
  constructor(
    private readonly repo: AppointmentRepository,
    private readonly appId: string,
    private readonly appCertificate: string
  ) {}

  async createToken(input: {
    appointmentId: string;
    userId: string;
    role: 'PATIENT' | 'DOCTOR';
  }): Promise<VideoTokenResult> {
    if (!this.appId || !this.appCertificate) {
      throw new AppError(
        503,
        'Video consultation is not configured',
        'VIDEO_NOT_CONFIGURED'
      );
    }

    const appt = await this.repo.findById(input.appointmentId);
    if (!appt) {
      throw new AppError(404, 'Appointment not found', 'APPOINTMENT_NOT_FOUND');
    }
    if (appt.consultationMode !== 'VIDEO') {
      throw new AppError(
        400,
        'This appointment is not a video consultation',
        'NOT_VIDEO_APPOINTMENT'
      );
    }

    if (input.role === 'PATIENT') {
      const patientId =
        (await this.repo.findPatientIdByUserId(input.userId)) ?? input.userId;
      if (appt.patientId !== patientId && appt.patientId !== input.userId) {
        throw new AppError(
          403,
          'You can only join video calls for your own appointments',
          'FORBIDDEN_APPOINTMENT'
        );
      }
    } else {
      const doctorUserId = await this.repo.findDoctorUserIdByDoctorId?.(
        appt.doctorId
      );
      if (!doctorUserId || doctorUserId !== input.userId) {
        throw new AppError(
          403,
          'You can only join video calls for your own appointments',
          'FORBIDDEN_APPOINTMENT'
        );
      }
    }

    if (!JOINABLE_STATUSES.includes(appt.status)) {
      throw new AppError(
        409,
        'The video call is not available for this appointment yet',
        'VIDEO_CALL_NOT_AVAILABLE'
      );
    }

    // Appointment date and times are stored in East Africa Time (UTC+3).
    const startMs = new Date(
      `${appt.appointmentDate}T${appt.startTime}:00+03:00`
    ).getTime();
    const endMs = new Date(
      `${appt.appointmentDate}T${appt.endTime}:00+03:00`
    ).getTime();
    if (!Number.isFinite(startMs) || !Number.isFinite(endMs)) {
      throw new AppError(
        409,
        'The video call time window is not available',
        'VIDEO_CALL_NOT_AVAILABLE'
      );
    }

    const opensAt = startMs - VIDEO_JOIN_MINUTES_BEFORE_START * 60_000;
    const closesAt = endMs + VIDEO_JOIN_MINUTES_AFTER_END * 60_000;
    const now = Date.now();
    if (now < opensAt) {
      throw new AppError(
        403,
        `You can join the video call ${VIDEO_JOIN_MINUTES_BEFORE_START} minutes before the appointment starts`,
        'VIDEO_CALL_NOT_OPEN_YET'
      );
    }
    if (now > closesAt) {
      throw new AppError(
        403,
        'The video call window for this appointment has closed',
        'VIDEO_CALL_CLOSED'
      );
    }

    // Do not issue a token that outlives the join window.
    const ttlSeconds = Math.max(
      1,
      Math.min(VIDEO_TOKEN_TTL_SECONDS, Math.floor((closesAt - now) / 1000))
    );

    const channelName = `appointment-${appt.appointmentId}`;
    const uid = input.role === 'PATIENT' ? 1 : 2;
    const token = RtcTokenBuilder.buildTokenWithUid(
      this.appId,
      this.appCertificate,
      channelName,
      uid,
      RtcRole.PUBLISHER,
      ttlSeconds,
      ttlSeconds
    );

    return {
      appId: this.appId,
      channelName,
      token,
      uid,
      expiresInSeconds: ttlSeconds,
    };
  }
}
