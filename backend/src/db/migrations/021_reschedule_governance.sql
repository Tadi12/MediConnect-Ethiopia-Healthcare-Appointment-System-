-- Rescheduling governance (spec section 10):
-- * Mandatory patient reason per request.
-- * Reviewer attribution (who approved/rejected/cancelled).
-- * Strict lifetime cap of TWO submitted reschedule requests per
--   appointment. The counter is incremented when a request row is created
--   and is never decremented: rejected, withdrawn, and approved requests
--   all count toward the limit.
-- * Optional per-facility reschedule deadline override; NULL falls back to
--   the facility's cancel_window_hours.
-- * Optional facility flag controlling whether receptionists may directly
--   reschedule appointments.

DO $$ BEGIN
  ALTER TYPE reschedule_request_status ADD VALUE 'Cancelled';
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

ALTER TABLE reschedule_requests
  ADD COLUMN IF NOT EXISTS reason TEXT,
  ADD COLUMN IF NOT EXISTS requested_by UUID REFERENCES users(user_id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS responded_by UUID REFERENCES users(user_id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS cancelled_at TIMESTAMPTZ;

ALTER TABLE appointments
  ADD COLUMN IF NOT EXISTS reschedule_request_count INTEGER NOT NULL DEFAULT 0
    CHECK (reschedule_request_count >= 0 AND reschedule_request_count <= 2);

-- Backfill the lifetime counters from existing request rows so already
-- submitted requests keep counting toward the cap.
UPDATE appointments a
   SET reschedule_request_count = LEAST(
         (SELECT COUNT(*) FROM reschedule_requests rr WHERE rr.appointment_id = a.appointment_id),
         2
       )
 WHERE reschedule_request_count = 0;

ALTER TABLE healthcare_facilities
  ADD COLUMN IF NOT EXISTS reschedule_window_hours INTEGER
    CHECK (reschedule_window_hours IS NULL OR reschedule_window_hours >= 0),
  ADD COLUMN IF NOT EXISTS direct_reschedule_enabled BOOLEAN NOT NULL DEFAULT TRUE;
