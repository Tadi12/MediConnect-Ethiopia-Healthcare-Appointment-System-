import {
  AppointmentRepository,
  ReminderAppointmentRecord,
  ReminderKind,
} from '../repositories/appointment.repository';
import {
  WAITLIST_OFFER_TTL_MINUTES,
  WaitlistRepository,
} from '../repositories/waitlist.repository';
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
  /** Minutes a freed slot is held for a waitlist offer before cascading. */
  waitlistOfferTtlMinutes?: number;
  /** Clock override for tests. Defaults to the system clock. */
  now?: () => Date;
}

export interface SchedulerRunResult {
  expired: number;
  missed: number;
  reminders24h: number;
  reminders2h: number;
  waitlistOffersExpired: number;
  waitlistOffersCreated: number;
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
  private readonly waitlistOfferTtlMinutes: number;
  private readonly now: () => Date;

  constructor(
    private readonly repo: SchedulerAppointmentRepository,
    private readonly notifications: NotificationService,
    options: SchedulerOptions = {},
    private readonly waitlistRepo?: WaitlistRepository
  ) {
    this.missedGraceMinutes = Math.max(
      0,
      Math.trunc(options.missedGraceMinutes ?? 30)
    );
    this.waitlistOfferTtlMinutes = Math.max(
      1,
      Math.trunc(options.waitlistOfferTtlMinutes ?? WAITLIST_OFFER_TTL_MINUTES)
    );
    this.now = options.now ?? (() => new Date());
  }

  async runJobsOnce(): Promise<SchedulerRunResult> {
    const result: SchedulerRunResult = {
      expired: 0,
      missed: 0,
      reminders24h: 0,
      reminders2h: 0,
      waitlistOffersExpired: 0,
      waitlistOffersCreated: 0,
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

      try {
        const waitlist = await this.dispatchWaitlistOfferExpiries(now);
        result.waitlistOffersExpired = waitlist.expired;
        result.waitlistOffersCreated = waitlist.created;
      } catch (err) {
        console.error('[scheduler] waitlist offer expiry failed:', err);
        reportError(err, { job: 'waitlistOfferExpiry' });
      }

      if (
        result.expired > 0 ||
        result.missed > 0 ||
        result.reminders24h > 0 ||
        result.reminders2h > 0 ||
        result.waitlistOffersExpired > 0 ||
        result.waitlistOffersCreated > 0
      ) {
        console.log(
          `[scheduler] expired=${result.expired} missed=${result.missed} ` +
            `reminders24h=${result.reminders24h} reminders2h=${result.reminders2h} ` +
            `waitlistExpired=${result.waitlistOffersExpired} waitlistOffered=${result.waitlistOffersCreated}`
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
          titleOm: is24h ? 'Beellama boru' : 'Beellama dhihoo',
          titleTi: is24h ? 'ቆጸራ ጽባሕ' : 'ቆጸራ ኣብ ቀረባ',
          bodyEn: `Reminder: your appointment (${appt.referenceCode}) with ${doctor} at ${facility} is ${is24h ? 'tomorrow' : 'in about 2 hours'} (${when} EAT). Please arrive 15 minutes early.`,
          bodyAm: `ማሳሰቢያ፦ የ${appt.referenceCode} ቀጠሮዎ ከ${doctor} ጋር በ${facility} ${is24h ? 'ነገ' : 'በ2 ሰዓት ውስጥ'} ነው (${when} EAT)። እባክዎ 15 ደቂቃ ቀድመው ይድረሱ።`,
          bodyOm: `Yaadachiisa: beellamni keessan (${appt.referenceCode}) ${doctor} waliin ${facility} keessatti ${is24h ? 'boru' : "sa'aatii 2 keessatti"} (${when} EAT) jira. Maaloo daqiiqaa 15 dursee argamaa.`,
          bodyTi: `መዘኻኸሪ፦ ናይ ${appt.referenceCode} ቆጸራኹም ምስ ${doctor} ኣብ ${facility} ${is24h ? 'ጽባሕ' : 'ኣብ ውሽጢ 2 ሰዓት'} (${when} EAT) እዩ። በጃኹም 15 ደቒቕ ቀዲምኩም ብጽሑ።`,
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

  /**
   * Expires stale waitlist offers. Each expiry cascades the freed slot to
   * the next patient in that doctor's queue (held BOOKED), or releases it
   * AVAILABLE when nobody is left. The next patient is notified.
   */
  private async dispatchWaitlistOfferExpiries(now: Date): Promise<{
    expired: number;
    created: number;
  }> {
    if (!this.waitlistRepo) return { expired: 0, created: 0 };
    const due = await this.waitlistRepo.listExpiredOffers(now, 100);
    let expired = 0;
    let created = 0;
    for (const entry of due) {
      try {
        const transition = await this.waitlistRepo.expireOfferAndOfferNext({
          waitlistId: entry.waitlistId,
          offerTtlMinutes: this.waitlistOfferTtlMinutes,
          now,
        });
        if (!transition) continue;
        expired += 1;
        const offer = transition.nextOffer;
        if (!offer) continue;
        const when = formatEat(offer.slotStartUtc);
        const doctor = offer.doctorName ?? 'your doctor';
        const facility = offer.facilityName ?? 'the facility';
        const minutes = Math.max(
          1,
          Math.round((offer.expiresAt.getTime() - now.getTime()) / 60_000)
        );
        await this.notifications.dispatch({
          recipientUserId: offer.patientUserId,
          appointmentId: null,
          titleEn: 'Appointment slot available',
          titleAm: 'የቀጠሮ ቦታ አለ',
          titleOm: 'Iddoon beellamaa argameera',
          titleTi: 'ናይ ቆጸራ ቦታ ተረኺቡ',
          bodyEn: `Good news: a slot with ${doctor} at ${facility} opened on ${when} EAT. Reply within ${minutes} minutes to book it from your waitlist.`,
          bodyAm: `ደስታ ዜና፦ ከ${doctor} ጋር በ${facility} ${when} EAT ላይ የቀጠሮ ቦታ ተፈትቷል። ቦታውን ለመያዝ ከ${minutes} ደቂቃ ውስጥ ከwaitlist ይመልሱ።`,
          bodyOm: `Oduu gammachiisaa: ${doctor} waliin ${facility} keessatti ${when} EAT irratti iddoon beellamaa banameera. Qabachuuf daqiiqaa ${minutes} keessatti tarree eeggannoo keessaa deebii kennaa.`,
          bodyTi: `ብስራት፦ ምስ ${doctor} ኣብ ${facility} ${when} EAT ናይ ቆጸራ ቦታ ተኸፊቱ ኣሎ። ንምሓዝ ኣብ ውሽጢ ${minutes} ደቒቕ ካብ ዝርዝር ተጸበይቲ መልሱ።`,
        });
        created += 1;
      } catch (err) {
        console.error(
          `[scheduler] waitlist expiry failed for ${entry.waitlistId}:`,
          err
        );
        reportError(err, {
          job: 'waitlistExpiry',
          waitlistId: entry.waitlistId,
        });
      }
    }
    return { expired, created };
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
