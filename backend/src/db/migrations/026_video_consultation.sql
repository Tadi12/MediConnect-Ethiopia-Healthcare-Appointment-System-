-- Video consultation support: an appointment can be in person or a video call.
ALTER TABLE appointments
  ADD COLUMN IF NOT EXISTS consultation_mode VARCHAR(20) NOT NULL DEFAULT 'IN_PERSON';

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'appointments_consultation_mode_check'
  ) THEN
    ALTER TABLE appointments
      ADD CONSTRAINT appointments_consultation_mode_check
      CHECK (consultation_mode IN ('IN_PERSON', 'VIDEO'));
  END IF;
END $$;
