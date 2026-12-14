-- Health Facility Registration, License Verification & System Admin Approval Workflow
-- Applications are organizational registrations owned by an authenticated applicant
-- account. They never create user accounts or privileges by themselves; a facility
-- record is created only when a System Administrator approves the application.

DO $$ BEGIN
  CREATE TYPE facility_application_status AS ENUM (
    'DRAFT', 'SUBMITTED', 'UNDER_REVIEW',
    'ADDITIONAL_INFO_REQUIRED', 'APPROVED', 'REJECTED'
  );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE facility_document_type AS ENUM (
    'OPERATING_LICENSE', 'REGISTRATION_CERTIFICATE',
    'AUTHORIZATION_LETTER', 'OTHER'
  );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE document_verification_status AS ENUM (
    'PENDING', 'VERIFIED', 'INVALID', 'EXPIRED', 'INFO_REQUIRED'
  );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE facility_invitation_status AS ENUM (
    'PENDING', 'ACCEPTED', 'REVOKED', 'EXPIRED'
  );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE TABLE IF NOT EXISTS facility_applications (
  application_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  application_reference VARCHAR(32) NOT NULL UNIQUE,
  applicant_user_id UUID NOT NULL REFERENCES users(user_id) ON DELETE RESTRICT,
  facility_id UUID REFERENCES healthcare_facilities(facility_id) ON DELETE RESTRICT,

  -- Step 1: facility information
  facility_name VARCHAR(200) NOT NULL,
  facility_name_amharic VARCHAR(200),
  facility_type VARCHAR(80) NOT NULL DEFAULT 'Hospital',
  description TEXT,
  registration_number VARCHAR(100),
  license_number VARCHAR(100),
  license_issuing_authority VARCHAR(150),
  year_established INTEGER CHECK (year_established IS NULL OR (year_established >= 1900 AND year_established <= 2100)),
  official_email VARCHAR(255),
  official_phone VARCHAR(20),
  alternate_phone VARCHAR(20),
  website VARCHAR(255),

  -- Step 2: location
  region VARCHAR(100) NOT NULL DEFAULT 'Addis Ababa',
  zone VARCHAR(100),
  city VARCHAR(100) NOT NULL DEFAULT 'Addis Ababa',
  sub_city VARCHAR(100),
  street_address TEXT,
  latitude DECIMAL(10, 7),
  longitude DECIMAL(10, 7),

  -- Step 3: services
  services TEXT,
  specialties TEXT,
  departments TEXT,
  operating_hours VARCHAR(150),
  emergency_services BOOLEAN NOT NULL DEFAULT FALSE,
  appointment_availability BOOLEAN NOT NULL DEFAULT TRUE,

  -- Step 4: authorized representative (no privileges granted by submission)
  representative_full_name VARCHAR(150),
  representative_title VARCHAR(100),
  representative_phone VARCHAR(20),
  representative_email VARCHAR(255),
  representative_authorization_confirmed BOOLEAN NOT NULL DEFAULT FALSE,
  submission_confirmed BOOLEAN NOT NULL DEFAULT FALSE,

  status facility_application_status NOT NULL DEFAULT 'DRAFT',
  submitted_at TIMESTAMPTZ,
  reviewed_by UUID REFERENCES users(user_id) ON DELETE RESTRICT,
  reviewed_at TIMESTAMPTZ,
  approved_by UUID REFERENCES users(user_id) ON DELETE RESTRICT,
  approved_at TIMESTAMPTZ,
  rejected_by UUID REFERENCES users(user_id) ON DELETE RESTRICT,
  rejected_at TIMESTAMPTZ,
  rejection_reason TEXT,
  info_request_message TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_facility_applications_applicant
  ON facility_applications(applicant_user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_facility_applications_status
  ON facility_applications(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_facility_applications_search
  ON facility_applications(facility_name, license_number, region, city);

-- Prevent duplicate live applications for the same license / registration number.
-- (Rejected applications may be resubmitted as new applications.)
CREATE UNIQUE INDEX IF NOT EXISTS uq_facility_applications_license_live
  ON facility_applications ((LOWER(TRIM(license_number))))
  WHERE license_number IS NOT NULL AND TRIM(license_number) <> ''
    AND status <> 'REJECTED';
CREATE UNIQUE INDEX IF NOT EXISTS uq_facility_applications_registration_live
  ON facility_applications ((LOWER(TRIM(registration_number))))
  WHERE registration_number IS NOT NULL AND TRIM(registration_number) <> ''
    AND status <> 'REJECTED';

CREATE TABLE IF NOT EXISTS facility_application_documents (
  document_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  application_id UUID NOT NULL REFERENCES facility_applications(application_id) ON DELETE RESTRICT,
  document_type facility_document_type NOT NULL,
  file_name VARCHAR(255) NOT NULL,
  mime_type VARCHAR(100) NOT NULL,
  file_size INTEGER NOT NULL,
  storage_path VARCHAR(500) NOT NULL,
  is_required BOOLEAN NOT NULL DEFAULT FALSE,
  is_current BOOLEAN NOT NULL DEFAULT TRUE,
  replaced_from_id UUID REFERENCES facility_application_documents(document_id) ON DELETE RESTRICT,
  verification_status document_verification_status NOT NULL DEFAULT 'PENDING',
  verification_notes TEXT,
  verified_by UUID REFERENCES users(user_id) ON DELETE RESTRICT,
  verified_at TIMESTAMPTZ,
  uploaded_by UUID NOT NULL REFERENCES users(user_id) ON DELETE RESTRICT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_facility_documents_application
  ON facility_application_documents(application_id, is_current, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_facility_documents_verification
  ON facility_application_documents(verification_status)
  WHERE is_current = TRUE;

-- Secure, single-use, expiring facility administrator invitations (hashed tokens).
CREATE TABLE IF NOT EXISTS facility_admin_invitations (
  invitation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  facility_id UUID NOT NULL REFERENCES healthcare_facilities(facility_id) ON DELETE RESTRICT,
  application_id UUID REFERENCES facility_applications(application_id) ON DELETE RESTRICT,
  invited_email VARCHAR(255) NOT NULL,
  invited_by UUID NOT NULL REFERENCES users(user_id) ON DELETE RESTRICT,
  token_hash VARCHAR(128) NOT NULL UNIQUE,
  status facility_invitation_status NOT NULL DEFAULT 'PENDING',
  expires_at TIMESTAMPTZ NOT NULL,
  accepted_at TIMESTAMPTZ,
  accepted_user_id UUID REFERENCES users(user_id) ON DELETE RESTRICT,
  revoked_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_facility_invitations_facility
  ON facility_admin_invitations(facility_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_facility_invitations_email
  ON facility_admin_invitations(LOWER(invited_email), status);

-- Exactly one approved facility per application, and vice versa.
ALTER TABLE healthcare_facilities
  ADD COLUMN IF NOT EXISTS registration_application_id UUID
    REFERENCES facility_applications(application_id) ON DELETE RESTRICT;

CREATE UNIQUE INDEX IF NOT EXISTS uq_facilities_registration_application
  ON healthcare_facilities(registration_application_id)
  WHERE registration_application_id IS NOT NULL;
