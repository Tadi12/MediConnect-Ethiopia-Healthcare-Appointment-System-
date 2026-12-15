-- Appointment reminder dispatch tracking (FR-051).
-- The background scheduler stamps these columns when the 24h / 2h pre-visit
-- reminder notifications have been dispatched, preventing duplicate sends.
-- They are reset whenever the appointment is rescheduled to a new slot so
-- reminders are generated against the new time.

ALTER TABLE appointments
  ADD COLUMN IF NOT EXISTS reminder_24h_sent_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS reminder_2h_sent_at TIMESTAMPTZ;
