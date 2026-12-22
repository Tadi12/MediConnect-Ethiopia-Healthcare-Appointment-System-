-- Black Lion Specialized Hospital requires reception review before payment.
UPDATE healthcare_facilities
SET approval_policy = 'MANUAL',
    updated_at = NOW()
WHERE name = 'Black Lion Specialized Hospital'
  AND approval_policy <> 'MANUAL';
