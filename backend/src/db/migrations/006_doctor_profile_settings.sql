ALTER TABLE doctors
  ADD COLUMN IF NOT EXISTS years_experience INTEGER NOT NULL DEFAULT 0
    CHECK (years_experience >= 0);

CREATE TABLE IF NOT EXISTS doctor_notification_preferences (
  doctor_id UUID PRIMARY KEY REFERENCES doctors(doctor_id) ON DELETE CASCADE,
  appointment_requests BOOLEAN NOT NULL DEFAULT TRUE,
  patient_checkin_alerts BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
