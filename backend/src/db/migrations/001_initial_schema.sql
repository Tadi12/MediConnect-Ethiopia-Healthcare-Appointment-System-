-- MediConnect Ethiopia - Initial PostgreSQL Schema (16 Core Entities)
-- Compliant with SRS v1.2 (Section 4)

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Enum Types
DO $$ BEGIN
  CREATE TYPE user_role AS ENUM (
    'PATIENT',
    'DOCTOR',
    'FACILITY_ADMIN',
    'CHECK_IN_STAFF',
    'SYSTEM_ADMIN'
  );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE approval_policy_type AS ENUM ('MANUAL', 'AUTO_CONFIRM');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE facility_verification_status AS ENUM ('PENDING', 'VERIFIED', 'SUSPENDED', 'REJECTED');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE otp_purpose AS ENUM ('REGISTER', 'PASSWORD_RESET');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE slot_status AS ENUM ('AVAILABLE', 'RESERVED', 'BOOKED', 'BLOCKED');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE appointment_status AS ENUM (
    'Pending',
    'Approved',
    'Confirmed',
    'Rejected',
    'Cancelled',
    'Checked-In',
    'Completed',
    'Missed',
    'Expired'
  );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE visit_classification AS ENUM ('INITIAL', 'FOLLOW_UP');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE qr_status AS ENUM ('ACTIVE', 'USED', 'REVOKED', 'EXPIRED');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE check_in_method_type AS ENUM ('QR_SCAN', 'MANUAL_FALLBACK');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE notification_channel AS ENUM ('FCM', 'IN_APP', 'EMAIL', 'SMS');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE notification_delivery_status AS ENUM ('QUEUED', 'SENT', 'FAILED');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- 1. users (phone_e164 = unique patient/user key; email = login & Brevo OTP target)
CREATE TABLE IF NOT EXISTS users (
  user_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  phone_e164 VARCHAR(20) NOT NULL UNIQUE,
  email VARCHAR(255) NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  role user_role NOT NULL DEFAULT 'PATIENT',
  preferred_lang VARCHAR(5) NOT NULL DEFAULT 'en' CHECK (preferred_lang IN ('en', 'am')),
  calendar_pref VARCHAR(10) NOT NULL DEFAULT 'GC' CHECK (calendar_pref IN ('GC', 'EC')),
  is_email_verified BOOLEAN NOT NULL DEFAULT FALSE,
  is_phone_verified BOOLEAN NOT NULL DEFAULT FALSE,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  deleted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. email_otps (Brevo transactional email 6-digit OTPs)
CREATE TABLE IF NOT EXISTS email_otps (
  otp_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(user_id) ON DELETE RESTRICT,
  otp_hash TEXT NOT NULL,
  purpose otp_purpose NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  attempts INTEGER NOT NULL DEFAULT 0,
  used_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. patients (1:1 with users)
CREATE TABLE IF NOT EXISTS patients (
  patient_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE REFERENCES users(user_id) ON DELETE RESTRICT,
  full_name VARCHAR(150) NOT NULL,
  date_of_birth DATE,
  gender VARCHAR(20),
  address TEXT,
  emergency_contact VARCHAR(100),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. healthcare_facilities
CREATE TABLE IF NOT EXISTS healthcare_facilities (
  facility_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  verified_by UUID REFERENCES users(user_id) ON DELETE RESTRICT,
  name VARCHAR(200) NOT NULL,
  facility_type VARCHAR(80) NOT NULL,
  region VARCHAR(100) NOT NULL DEFAULT 'Addis Ababa',
  city VARCHAR(100) NOT NULL DEFAULT 'Addis Ababa',
  sub_city VARCHAR(100),
  address TEXT NOT NULL,
  latitude DECIMAL(10, 7),
  longitude DECIMAL(10, 7),
  phone VARCHAR(20),
  operating_hours VARCHAR(150),
  approval_policy approval_policy_type NOT NULL DEFAULT 'MANUAL',
  cancel_window_hours INTEGER NOT NULL DEFAULT 2 CHECK (cancel_window_hours >= 0),
  verification_status facility_verification_status NOT NULL DEFAULT 'PENDING',
  average_rating DECIMAL(3, 2) NOT NULL DEFAULT 0.00,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  deleted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 5. departments
CREATE TABLE IF NOT EXISTS departments (
  department_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  facility_id UUID NOT NULL REFERENCES healthcare_facilities(facility_id) ON DELETE RESTRICT,
  name VARCHAR(150) NOT NULL,
  description TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (facility_id, name)
);

-- 6. specializations (Bilingual lookup catalog)
CREATE TABLE IF NOT EXISTS specializations (
  specialization_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name_en VARCHAR(150) NOT NULL UNIQUE,
  name_am VARCHAR(150) NOT NULL,
  description TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 7. doctors
CREATE TABLE IF NOT EXISTS doctors (
  doctor_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE REFERENCES users(user_id) ON DELETE RESTRICT,
  facility_id UUID NOT NULL REFERENCES healthcare_facilities(facility_id) ON DELETE RESTRICT,
  department_id UUID NOT NULL REFERENCES departments(department_id) ON DELETE RESTRICT,
  specialization_id UUID NOT NULL REFERENCES specializations(specialization_id) ON DELETE RESTRICT,
  full_name VARCHAR(150) NOT NULL,
  qualification VARCHAR(150),
  license_number VARCHAR(100) NOT NULL UNIQUE,
  consultation_fee_etb DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
  bio TEXT,
  spoken_languages VARCHAR(150) DEFAULT 'English, Amharic',
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  deleted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 8. doctor_schedules
CREATE TABLE IF NOT EXISTS doctor_schedules (
  schedule_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  doctor_id UUID NOT NULL REFERENCES doctors(doctor_id) ON DELETE RESTRICT,
  facility_id UUID NOT NULL REFERENCES healthcare_facilities(facility_id) ON DELETE RESTRICT,
  day_of_week SMALLINT NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  break_start TIME,
  break_end TIME,
  slot_duration_min INTEGER NOT NULL DEFAULT 20 CHECK (slot_duration_min IN (15, 20, 30)),
  max_patients INTEGER,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (start_time < end_time)
);

-- 9. schedule_exceptions
CREATE TABLE IF NOT EXISTS schedule_exceptions (
  exception_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  doctor_id UUID NOT NULL REFERENCES doctors(doctor_id) ON DELETE RESTRICT,
  exception_date DATE NOT NULL,
  is_available BOOLEAN NOT NULL DEFAULT FALSE,
  custom_start_time TIME,
  custom_end_time TIME,
  reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 10. appointment_slots
CREATE TABLE IF NOT EXISTS appointment_slots (
  slot_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  schedule_id UUID NOT NULL REFERENCES doctor_schedules(schedule_id) ON DELETE RESTRICT,
  doctor_id UUID NOT NULL REFERENCES doctors(doctor_id) ON DELETE RESTRICT,
  slot_start_utc TIMESTAMPTZ NOT NULL,
  slot_end_utc TIMESTAMPTZ NOT NULL,
  status slot_status NOT NULL DEFAULT 'AVAILABLE',
  version INTEGER NOT NULL DEFAULT 1,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (doctor_id, slot_start_utc),
  CHECK (slot_start_utc < slot_end_utc)
);

-- 11. appointments
CREATE TABLE IF NOT EXISTS appointments (
  appointment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  patient_id UUID NOT NULL REFERENCES patients(patient_id) ON DELETE RESTRICT,
  doctor_id UUID NOT NULL REFERENCES doctors(doctor_id) ON DELETE RESTRICT,
  facility_id UUID NOT NULL REFERENCES healthcare_facilities(facility_id) ON DELETE RESTRICT,
  slot_id UUID NOT NULL REFERENCES appointment_slots(slot_id) ON DELETE RESTRICT,
  reference_code VARCHAR(32) NOT NULL UNIQUE,
  idempotency_key UUID NOT NULL UNIQUE,
  appointment_date DATE NOT NULL,
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  visit_type visit_classification NOT NULL DEFAULT 'INITIAL',
  reason_for_visit TEXT,
  rejection_reason TEXT,
  status appointment_status NOT NULL DEFAULT 'Pending',
  qr_token_hash TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Partial unique index preventing double-booking on active appointments
CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_active_slot
ON appointments (doctor_id, slot_id)
WHERE status IN ('Pending', 'Approved', 'Confirmed', 'Checked-In');

-- 12. qr_verification_records
CREATE TABLE IF NOT EXISTS qr_verification_records (
  qr_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  appointment_id UUID NOT NULL REFERENCES appointments(appointment_id) ON DELETE RESTRICT,
  verified_by UUID REFERENCES users(user_id) ON DELETE RESTRICT,
  token_hash TEXT NOT NULL UNIQUE,
  signature_hmac TEXT NOT NULL,
  status qr_status NOT NULL DEFAULT 'ACTIVE',
  expires_at TIMESTAMPTZ NOT NULL,
  used_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 13. check_in_records
CREATE TABLE IF NOT EXISTS check_in_records (
  check_in_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  appointment_id UUID NOT NULL UNIQUE REFERENCES appointments(appointment_id) ON DELETE RESTRICT,
  facility_id UUID NOT NULL REFERENCES healthcare_facilities(facility_id) ON DELETE RESTRICT,
  staff_id UUID NOT NULL REFERENCES users(user_id) ON DELETE RESTRICT,
  check_in_method check_in_method_type NOT NULL DEFAULT 'QR_SCAN',
  checked_in_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 14. notifications
CREATE TABLE IF NOT EXISTS notifications (
  notification_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_user_id UUID NOT NULL REFERENCES users(user_id) ON DELETE RESTRICT,
  appointment_id UUID REFERENCES appointments(appointment_id) ON DELETE RESTRICT,
  title_en VARCHAR(200) NOT NULL,
  title_am VARCHAR(200) NOT NULL,
  body_en TEXT NOT NULL,
  body_am TEXT NOT NULL,
  channel notification_channel NOT NULL DEFAULT 'IN_APP',
  delivery_status notification_delivery_status NOT NULL DEFAULT 'QUEUED',
  retry_count INTEGER NOT NULL DEFAULT 0,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  sent_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 15. reviews
CREATE TABLE IF NOT EXISTS reviews (
  review_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  appointment_id UUID NOT NULL UNIQUE REFERENCES appointments(appointment_id) ON DELETE RESTRICT,
  patient_id UUID NOT NULL REFERENCES patients(patient_id) ON DELETE RESTRICT,
  facility_id UUID NOT NULL REFERENCES healthcare_facilities(facility_id) ON DELETE RESTRICT,
  doctor_id UUID NOT NULL REFERENCES doctors(doctor_id) ON DELETE RESTRICT,
  rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 16. audit_logs (Append-only)
CREATE TABLE IF NOT EXISTS audit_logs (
  log_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_user_id UUID REFERENCES users(user_id) ON DELETE RESTRICT,
  action VARCHAR(100) NOT NULL,
  entity_type VARCHAR(100) NOT NULL,
  entity_id UUID,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  ip_address VARCHAR(45),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Supporting Indexes for Search, Filtering & Performance
CREATE INDEX IF NOT EXISTS idx_facilities_verified ON healthcare_facilities(verification_status, city) WHERE is_active = TRUE;
CREATE INDEX IF NOT EXISTS idx_doctors_facility_spec ON doctors(facility_id, specialization_id) WHERE is_active = TRUE;
CREATE INDEX IF NOT EXISTS idx_slots_doctor_start ON appointment_slots(doctor_id, slot_start_utc);
CREATE INDEX IF NOT EXISTS idx_appointments_patient ON appointments(patient_id, appointment_date DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_recipient ON notifications(recipient_user_id, is_read, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_logs_entity ON audit_logs(entity_type, entity_id, created_at DESC);
