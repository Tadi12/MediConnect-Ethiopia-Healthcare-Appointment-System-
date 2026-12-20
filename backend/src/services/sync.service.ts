import { AppointmentRecord, VisitType } from '../repositories/appointment.repository';
import { AppointmentService } from './appointment.service';
import { AppError } from './auth.service';

export type SyncActionType = 'BOOKING_DRAFT' | 'CANCEL_REQUEST';

export interface SyncQueueItem {
  id: string; // UUID idempotencyKey
  actionType: SyncActionType;
  payload: Record<string, unknown>;
}

export interface SyncItemResult {
  id: string;
  status: 'APPLIED' | 'ALREADY_APPLIED' | 'CONFLICT' | 'FAILED';
  reason?: string;
  appointment?: AppointmentRecord | null;
}

export class SyncService {
  constructor(private readonly appointmentService: AppointmentService) {}

  async pushBatch(
    userId: string,
    items: SyncQueueItem[]
  ): Promise<{ results: SyncItemResult[]; serverTimeUtc: string }> {
    const results: SyncItemResult[] = [];

    // Process strictly in FIFO order
    for (const item of items) {
      try {
        if (item.actionType === 'BOOKING_DRAFT') {
          const res = await this.appointmentService.bookAppointment({
            userId,
            doctorId: String(item.payload.doctorId),
            facilityId: String(item.payload.facilityId),
            slotId: String(item.payload.slotId),
            idempotencyKey: item.id,
            visitType: (item.payload.visitType as VisitType) || 'INITIAL',
            reasonForVisit: item.payload.reasonForVisit
              ? String(item.payload.reasonForVisit)
              : undefined,
            dependentId: item.payload.dependentId
              ? String(item.payload.dependentId)
              : undefined,
          });
          results.push({
            id: item.id,
            status: res.deduplicated ? 'ALREADY_APPLIED' : 'APPLIED',
            appointment: res.appointment,
          });
        } else if (item.actionType === 'CANCEL_REQUEST') {
          const updated = await this.appointmentService.cancelAppointment({
            appointmentId: String(item.payload.appointmentId),
            actorUserId: userId,
            actorRole: 'PATIENT',
            reason: item.payload.reason
              ? String(item.payload.reason)
              : undefined,
          });
          results.push({
            id: item.id,
            status: 'APPLIED',
            appointment: updated,
          });
        }
      } catch (err) {
        if (err instanceof AppError && err.statusCode === 409) {
          results.push({
            id: item.id,
            status: 'CONFLICT',
            reason: err.message,
          });
        } else if (err instanceof AppError) {
          results.push({
            id: item.id,
            status: 'CONFLICT',
            reason: err.message,
          });
        } else {
          results.push({
            id: item.id,
            status: 'FAILED',
            reason: 'Unexpected sync error',
          });
        }
      }
    }

    return {
      results,
      serverTimeUtc: new Date().toISOString(),
    };
  }

  async pullDelta(userId: string, role: 'PATIENT' | 'DOCTOR', sinceIso?: string) {
    const { items } = await this.appointmentService.listMy({
      userId,
      role,
      page: 1,
      limit: 50,
    });

    const sinceMs = sinceIso ? new Date(sinceIso).getTime() : 0;
    const updatedAppointments = items.filter(
      (a) => a.createdAt.getTime() >= sinceMs
    );

    return {
      appointments: updatedAppointments,
      serverTimeUtc: new Date().toISOString(),
    };
  }
}
