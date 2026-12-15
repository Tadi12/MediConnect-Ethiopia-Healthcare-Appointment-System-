-- Consultation deposit payments (Telebirr / CBE Birr).
-- Facilities opt in via deposit_required; the deposit amount is the
-- doctor's consultation fee at initiation time. An appointment cannot be
-- confirmed until a payment for it has SUCCEEDED.

ALTER TABLE healthcare_facilities
  ADD COLUMN IF NOT EXISTS deposit_required BOOLEAN NOT NULL DEFAULT FALSE;

DO $$ BEGIN
  CREATE TYPE payment_provider_type AS ENUM ('TELEBIRR', 'CBE_BIRR', 'MOCK');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

DO $$ BEGIN
  CREATE TYPE payment_status_type AS ENUM ('CREATED', 'PENDING', 'SUCCEEDED', 'FAILED', 'EXPIRED');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

CREATE TABLE IF NOT EXISTS payments (
  payment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  appointment_id UUID NOT NULL REFERENCES appointments(appointment_id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
  facility_id UUID NOT NULL REFERENCES healthcare_facilities(facility_id) ON DELETE RESTRICT,
  provider payment_provider_type NOT NULL,
  amount_etb DECIMAL(12, 2) NOT NULL CHECK (amount_etb > 0),
  status payment_status_type NOT NULL DEFAULT 'CREATED',
  provider_ref VARCHAR(160),
  checkout_url TEXT,
  paid_at TIMESTAMPTZ,
  raw_callback JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_payments_appointment_id
  ON payments (appointment_id, created_at DESC);

CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_provider_ref
  ON payments (provider, provider_ref)
  WHERE provider_ref IS NOT NULL;
