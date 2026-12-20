-- Chapa deep-link payment return support.
-- Records when a payment was independently verified with the gateway and the
-- payment method reported by the gateway. Existing tx_ref, chapa_ref,
-- provider_ref, amount, currency, timestamps and status columns are reused.

ALTER TABLE payments
  ADD COLUMN IF NOT EXISTS verified_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS payment_method VARCHAR(60);

CREATE INDEX IF NOT EXISTS idx_payments_tx_ref_lookup
  ON payments (tx_ref)
  WHERE tx_ref IS NOT NULL;
