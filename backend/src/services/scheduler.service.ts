import {
  AppointmentRepository,
  ReminderAppointmentRecord,
  ReminderKind,
} from '../repositories/appointment.repository';
import { NotificationService } from './notification.service';
import { reportError } from './sentry.service';

/**
 * Minimal repository surface the background scheduler needs. The full
 * {@link AppointmentRepository} satisfies this structurally; keeping the
 * scheduler dependant on a narrow interface makes it trivially testable
 * with an in-memory fake.
 */
export interface SchedulerAppointmentRepository {
  expirePendingNow(): Promise<number>;
  markConfirmedAsMissed(graceMinutes: number): Promise<number>;
  listDueReminders(input: {
    fromUtc: Date;
    toUtc: Date;
    kind: ReminderKind;
  }): Promise<ReminderAppointmentRecord[]>;
  markReminderSent(appointmentId: string, kind: ReminderKind): Promise<void>;
}

export interface SchedulerOptions {
  /** Minutes past slot start after which a still-Confirmed visit is Missed. */
  missedGraceMinutes?: number;
  /** Clock override for tests. Defaults to the system clock. */
  now?: () => Date;
}

export interface SchedulerRunResult {
  expired: number;
  missed: number;
  reminders24h: number;
  reminders2h: number;
}

const HOUR_MS = 3600_000;

const MONTHS = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/** Formats a UTC instant as an East Africa Time (UTC+3) "Dec 16, 2:30 PM". */
function formatEat(dateUtc: Date): string {
  const eat = new Date(dateUtc.getTime() + 3 * HOUR_MS);
  const hour = eat.getUTCHours();
  const suffix = hour >= 12 ? 'PM' : 'AM';
  const shown = hour % 12 === 0 ? 12 : hour % 12;
  const minutes = String(eat.getUTCMinutes()).padStart(2, '0');
  return `${MONTHS[eat.getUTCMonth()]} ${eat.getUTCDate()}, ${shown}:${minutes} ${suffix}`;
}

/**
 * Background job runner (FR-033, FR-051):
 *  - expires stale Pending requests and releases their slots,
 *  - auto-marks Confirmed visits past the grace period as Missed
 *    (per-facility `missed_grace_minutes`, falling back to the configured
 *    global default),
 *  - dispatches 24-hour and 2-hour pre-visit reminders (EN/AM, deduped via
 *    the appointment reminder sent-at columns).
 *
 * Each job is isolated: a failure in one never blocks the others.
 */
export class SchedulerService {
  private timer: NodeJS.Timeout | null = null;
  private running = false;
  private readonly missedGraceMinutes: number;
  private readonly now: () => Date;

  constructor(
    private readonly repo: SchedulerAppointmentRepository,
    private readonly notifications: NotificationService,
    options: SchedulerOptions = {}
  ) {
    this.missedGraceMinutes = Math.max(
      0,
      Math.trunc(options.missedGraceMinutes ?? 30)
    );
    this.now = options.now ?? (() => new Date());
  }

  async runJobsOnce(): Promise<SchedulerRunResult> {
    const result: SchedulerRunResult = {
      expired: 0,
      missed: 0,
      reminders24h: 0,
      reminders2h: 0,
    };
    if (this.running) return result;
    this.running = true;
    try {
      const now = this.now();

      try {
        result.expired = await this.repo.expirePendingNow();
      } catch (err) {
        console.error('[scheduler] expire pending failed:', err);
        reportError(err, { job: 'expirePending' });
      }

      try {
        result.missed = await this.repo.markConfirmedAsMissed(
          this.missedGraceMinutes
        );
      } catch (err) {
        console.error('[scheduler] mark missed failed:', err);
        reportError(err, { job: 'markMissed' });
      }

      try {
        result.reminders24h = await this.dispatchReminders({
          kind: '24h',
          fromUtc: new Date(now.getTime() + 2 * HOUR_MS),
          toUtc: new Date(now.getTime() + 24 * HOUR_MS),
        });
      } catch (err) {
        console.error('[scheduler] 24h reminders failed:', err);
        reportError(err, { job: 'reminders24h' });
      }

      try {
        result.reminders2h = await this.dispatchReminders({
          kind: '2h',
          fromUtc: now,
          toUtc: new Date(now.getTime() + 2 * HOUR_MS),
        });
      } catch (err) {
        console.error('[scheduler] 2h reminders failed:', err);
        reportError(err, { job: 'reminders2h' });
      }

      if (
        result.expired > 0 ||
        result.missed > 0 ||
        result.reminders24h > 0 ||
        result.reminders2h > 0
      ) {
        console.log(
          `[scheduler] expired=${result.expired} missed=${result.missed} ` +
            `reminders24h=${result.reminders24h} reminders2h=${result.reminders2h}`
        );
      }
      return result;
    } finally {
      this.running = false;
    }
  }

  private async dispatchReminders(input: {
    kind: ReminderKind;
    fromUtc: Date;
    toUtc: Date;
  }): Promise<number> {
    const due = await this.repo.listDueReminders(input);
    let sent = 0;
    for (const appt of due) {
      const when = formatEat(appt.slotStartUtc);
      const doctor = appt.doctorName ?? 'your doctor';
      const facility = appt.facilityName ?? 'the facility';
      const is24h = input.kind === '24h';
      try {
        await this.notifications.dispatch({
          recipientUserId: appt.patientUserId,
          appointmentId: appt.appointmentId,
          preferredLang: appt.preferredLang,
          titleEn: is24h ? 'Appointment tomorrow' : 'Appointment soon',
          titleAm: is24h ? 'ቀጠሮ ነገ' : 'ቀጠሮ በቅርቡ',
          bodyEn: `Reminder: your appointment (${appt.referenceCode}) with ${doctor} at ${facility} is ${is24h ? 'tomorrow' : 'in about 2 hours'} (${when} EAT). Please arrive 15 minutes early.`,
          bodyAm: `ማሳሰቢያ፦ የ${appt.referenceCode} ቀጠሮዎ ከ${doctor} ጋር በ${facility} ${is24h ? 'ነገ' : 'በ2 ሰዓት ውስጥ'} ነው (${when} EAT)። እባክዎ 15 ደቂቃ ቀድመው ይድረሱ።`,
        });
        await this.repo.markReminderSent(appt.appointmentId, input.kind);
        sent += 1;
      } catch (err) {
        console.error(
          `[scheduler] ${input.kind} reminder failed for ${appt.appointmentId}:`,
          err
        );
        reportError(err, {
          job: 'reminder',
          kind: input.kind,
          appointmentId: appt.appointmentId,
        });
      }
    }
    return sent;
  }

  /** Starts periodic job execution; runs once immediately to catch up. */
  start(intervalMs = 60_000): void {
    if (this.timer) return;
    void this.runJobsOnce().catch((err) => {
      console.error('[scheduler] initial run failed:', err);
      reportError(err, { job: 'initialRun' });
    });
    this.timer = setInterval(() => {
      void this.runJobsOnce().catch((err) => {
        console.error('[scheduler] run failed:', err);
        reportError(err, { job: 'run' });
      });
    }, intervalMs);
    this.timer.unref?.();
  }

  stop(): void {
    if (this.timer) {
      clearInterval(this.timer);
      this.timer = null;
    }
  }
}

/** Adapter so the full appointment repository can feed the scheduler. */
export function schedulerRepositoryFrom(
  repo: AppointmentRepository
): SchedulerAppointmentRepository {
  return {
    expirePendingNow: () => repo.expirePendingNow?.() ?? Promise.resolve(0),
    markConfirmedAsMissed: (graceMinutes) =>
      repo.markConfirmedAsMissed?.(graceMinutes) ?? Promise.resolve(0),
    listDueReminders: (input) => repo.listDueReminders?.(input) ?? Promise.resolve([]),
    markReminderSent: (appointmentId, kind) =>
      repo.markReminderSent?.(appointmentId, kind) ?? Promise.resolve(),
  };
}
