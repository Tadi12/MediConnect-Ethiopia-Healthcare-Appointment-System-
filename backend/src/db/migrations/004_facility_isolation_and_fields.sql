-- Extend healthcare_facilities with profile fields required by System Admin & Patient discovery
ALTER TABLE healthcare_facilities
  ADD COLUMN IF NOT EXISTS logo_url TEXT,
  ADD COLUMN IF NOT EXISTS about TEXT,
  ADD COLUMN IF NOT EXISTS email VARCHAR(150),
  ADD COLUMN IF NOT EXISTS services TEXT;

-- Link Facility Admins and Receptionists (CHECK_IN_STAFF) strictly to one facility
CREATE TABLE IF NOT EXISTS facility_staff (
  staff_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE REFERENCES users(user_id) ON DELETE RESTRICT,
  facility_id UUID NOT NULL REFERENCES healthcare_facilities(facility_id) ON DELETE RESTRICT,
  full_name VARCHAR(150) NOT NULL DEFAULT '',
  role user_role NOT NULL CHECK (role IN ('FACILITY_ADMIN', 'CHECK_IN_STAFF')),
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_facility_staff_facility ON facility_staff(facility_id, role);
