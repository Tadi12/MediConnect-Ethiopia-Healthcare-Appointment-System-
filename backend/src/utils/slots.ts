export interface GeneratedSlot {
  slotStartUtc: string;
  slotEndUtc: string;
  startTimeEat: string;
  endTimeEat: string;
}

function parseTimeToMinutes(timeStr: string): number {
  const [h, m] = timeStr.split(':').map(Number);
  return h * 60 + m;
}

function formatMinutes(totalMin: number): string {
  const h = Math.floor(totalMin / 60);
  const m = totalMin % 60;
  return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}`;
}

/**
 * Converts an Addis Ababa (EAT = UTC+03:00) date + HH:MM time into a UTC ISO string.
 */
export function eatDateTimeToUtcIso(dateYmd: string, timeHm: string): string {
  const isoWithOffset = `${dateYmd}T${timeHm}:00+03:00`;
  return new Date(isoWithOffset).toISOString();
}

/**
 * Generates discrete consultation slots for a given YYYY-MM-DD date in EAT (UTC+3),
 * excluding break windows and honoring schedule exceptions.
 */
export function generateSlotsForDate(input: {
  date: string;
  startTime: string;
  endTime: string;
  breakStart?: string | null;
  breakEnd?: string | null;
  slotDurationMin: number;
  exception?: {
    isAvailable: boolean;
    customStartTime?: string | null;
    customEndTime?: string | null;
  } | null;
}): GeneratedSlot[] {
  if (input.exception && !input.exception.isAvailable) {
    return [];
  }

  const effectiveStart =
    input.exception?.isAvailable && input.exception.customStartTime
      ? input.exception.customStartTime
      : input.startTime;
  const effectiveEnd =
    input.exception?.isAvailable && input.exception.customEndTime
      ? input.exception.customEndTime
      : input.endTime;

  const startMin = parseTimeToMinutes(effectiveStart);
  const endMin = parseTimeToMinutes(effectiveEnd);
  const breakStartMin = input.breakStart
    ? parseTimeToMinutes(input.breakStart)
    : null;
  const breakEndMin = input.breakEnd ? parseTimeToMinutes(input.breakEnd) : null;

  if (endMin <= startMin || input.slotDurationMin <= 0) {
    return [];
  }

  const slots: GeneratedSlot[] = [];
  for (
    let cursor = startMin;
    cursor + input.slotDurationMin <= endMin;
    cursor += input.slotDurationMin
  ) {
    const slotEnd = cursor + input.slotDurationMin;
    const overlapsBreak =
      breakStartMin !== null &&
      breakEndMin !== null &&
      cursor < breakEndMin &&
      slotEnd > breakStartMin;

    if (overlapsBreak) {
      continue;
    }

    const startTimeEat = formatMinutes(cursor);
    const endTimeEat = formatMinutes(slotEnd);
    slots.push({
      slotStartUtc: eatDateTimeToUtcIso(input.date, startTimeEat),
      slotEndUtc: eatDateTimeToUtcIso(input.date, endTimeEat),
      startTimeEat,
      endTimeEat,
    });
  }

  return slots;
}
