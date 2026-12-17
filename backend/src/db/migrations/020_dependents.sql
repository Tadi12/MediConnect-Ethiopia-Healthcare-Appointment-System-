CREATE TABLE IF NOT EXISTS patient_dependents (
  dependent_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  patient_id UUID NOT NULL REFERENCES patients(patient_id) ON DELETE CASCADE,
  full_name VARCHAR(150) NOT NULL,
  date_of_birth DATE NOT NULL,
  gender VARCHAR(20),
  relationship VARCHAR(20) NOT NULL CHECK (relationship IN ('CHILD', 'PARENT', 'SPOUSE', 'OTHER')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_patient_dependents_patient_id
  ON patient_dependents(patient_id);

ALTER TABLE appointments
  ADD COLUMN IF NOT EXISTS dependent_id UUID REFERENCES patient_dependents(dependent_id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_appointments_dependent_id
  ON appointments(dependent_id)
  WHERE dependent_id IS NOT NULL;
