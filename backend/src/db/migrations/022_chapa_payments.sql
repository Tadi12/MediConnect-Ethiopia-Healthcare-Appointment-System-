-- Chapa consultation payments (TEST MODE ONLY).
-- Adds the CHAPA provider and CANCELLED/REFUNDED payment statuses,
-- records the currency, environment, tx_ref, and chapa_ref so verification
-- can reject cross-environment or currency-mismatched callbacks, and
-- introduces an append-only payment event log for initialize/webhook/verify
-- attempts (safe under repeated webhook deliveries).

DO $$ BEGIN
  ALTER TYPE payment_provider_type ADD VALUE 'CHAPA';
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER TYPE payment_status_type ADD VALUE 'CANCELLED';
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  ALTER TYPE payment_status_type ADD VALUE 'REFUNDED';
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

ALTER TABLE payments
  ADD COLUMN IF NOT EXISTS currency VARCHAR(8) NOT NULL DEFAULT 'ETB',
  ADD COLUMN IF NOT EXISTS environment VARCHAR(8) NOT NULL DEFAULT 'test',
  ADD COLUMN IF NOT EXISTS patient_email VARCHAR(255),
  ADD COLUMN IF NOT EXISTS tx_ref VARCHAR(160),
  ADD COLUMN IF NOT EXISTS chapa_ref VARCHAR(160);

CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_tx_ref
  ON payments (tx_ref)
  WHERE tx_ref IS NOT NULL;

CREATE TABLE IF NOT EXISTS payment_events (
  event_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  payment_id UUID NOT NULL REFERENCES payments(payment_id) ON DELETE CASCADE,
  event_type VARCHAR(60) NOT NULL,
  payload JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_payment_events_payment
  ON payment_events (payment_id, created_at DESC);
