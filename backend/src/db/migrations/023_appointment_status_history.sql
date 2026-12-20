-- Append-only appointment status history: one row per status transition,
-- alongside (not replacing) the existing audit_logs entries.
-- Preserves existing Title-Case appointment_status enum values and adds
-- 'In-Consultation' for the doctor consultation workflow.

DO $$ BEGIN
  ALTER TYPE appointment_status ADD VALUE 'In-Consultation';
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

ALTER TABLE appointments
  ADD COLUMN IF NOT EXISTS approved_by UUID REFERENCES users(user_id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS approved_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS rejected_by UUID REFERENCES users(user_id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS rejected_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS cancelled_by UUID REFERENCES users(user_id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS cancelled_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS cancellation_reason TEXT,
  ADD COLUMN IF NOT EXISTS consultation_started_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS consultation_completed_at TIMESTAMPTZ;

-- Sequence for safe, unique year-based appointment references (e.g., MC-2026-000842)
CREATE SEQUENCE IF NOT EXISTS appointment_reference_seq START WITH 1 INCREMENT BY 1;

CREATE TABLE IF NOT EXISTS appointment_status_history (
  history_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  appointment_id UUID NOT NULL REFERENCES appointments(appointment_id) ON DELETE CASCADE,
  from_status appointment_status,
  to_status appointment_status NOT NULL,
  changed_by UUID REFERENCES users(user_id) ON DELETE SET NULL,
  reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_appointment_status_history_appointment
  ON appointment_status_history (appointment_id, created_at DESC);
