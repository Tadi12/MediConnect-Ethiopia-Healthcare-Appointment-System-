import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { describe, it } from 'node:test';

const SCHEMA_PATH = path.join(
  __dirname,
  '../src/db/migrations/001_initial_schema.sql'
);

const OPTIONAL_PHONE_MIGRATION_PATH = path.join(
  __dirname,
  '../src/db/migrations/011_optional_user_phone.sql'
);

const APPLIER_ROLE_MIGRATION_PATH = path.join(
  __dirname,
  '../src/db/migrations/012_applier_role.sql'
);

const RESCHEDULE_REQUESTS_MIGRATION_PATH = path.join(
  __dirname,
  '../src/db/migrations/013_reschedule_requests.sql'
);

const APPOINTMENT_REMINDERS_MIGRATION_PATH = path.join(
  __dirname,
  '../src/db/migrations/014_appointment_reminders.sql'
);

const DEVICE_TOKENS_MIGRATION_PATH = path.join(
  __dirname,
  '../src/db/migrations/015_device_tokens.sql'
);

const FACILITY_NO_SHOW_POLICY_MIGRATION_PATH = path.join(
  __dirname,
  '../src/db/migrations/016_facility_no_show_policy.sql'
);

const PAYMENTS_MIGRATION_PATH = path.join(
  __dirname,
  '../src/db/migrations/017_payments.sql'
);

const WAITLIST_ENTRIES_MIGRATION_PATH = path.join(
  __dirname,
  '../src/db/migrations/018_waitlist_entries.sql'
);

describe('001_initial_schema.sql', () => {
  const sql = fs.readFileSync(SCHEMA_PATH, 'utf8');

  const expectedTables = [
    'users',
    'email_otps',
    'patients',
    'healthcare_facilities',
    'departments',
    'specializations',
    'doctors',
    'doctor_schedules',
    'schedule_exceptions',
    'appointment_slots',
    'appointments',
    'qr_verification_records',
    'check_in_records',
    'notifications',
    'reviews',
    'audit_logs',
  ];

  it('defines all 16 core tables', () => {
    for (const table of expectedTables) {
      assert.match(
        sql,
        new RegExp(`CREATE TABLE IF NOT EXISTS ${table}\\b`),
        `Missing table: ${table}`
      );
    }
  });

  it('enforces partial unique index idx_unique_active_slot on appointments', () => {
    assert.match(sql, /CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_active_slot/);
    assert.match(sql, /ON appointments \(doctor_id, slot_id\)/);
  });

  it('enforces unique phone_e164 and email on users', () => {
    assert.match(sql, /phone_e164 VARCHAR\(20\) NOT NULL UNIQUE/);
    assert.match(sql, /email VARCHAR\(255\) NOT NULL UNIQUE/);
  });

  it('uses ON DELETE RESTRICT for referential integrity', () => {
    assert.match(sql, /ON DELETE RESTRICT/);
  });
});

describe('011_optional_user_phone.sql', () => {
  const sql = fs.readFileSync(OPTIONAL_PHONE_MIGRATION_PATH, 'utf8');

  it('makes phone_e164 optional while keeping it unique', () => {
    assert.match(
      sql,
      /ALTER TABLE users ALTER COLUMN phone_e164 DROP NOT NULL/
    );
  });
});

describe('012_applier_role.sql', () => {
  const sql = fs.readFileSync(APPLIER_ROLE_MIGRATION_PATH, 'utf8');

  it('adds the APPLIER value to the user_role enum', () => {
    assert.match(sql, /ALTER TYPE user_role ADD VALUE IF NOT EXISTS 'APPLIER'/);
  });
});

describe('013_reschedule_requests.sql', () => {
  const sql = fs.readFileSync(RESCHEDULE_REQUESTS_MIGRATION_PATH, 'utf8');

  it('creates the reschedule_request_status enum', () => {
    assert.match(
      sql,
      /CREATE TYPE reschedule_request_status AS ENUM \('Pending', 'Approved', 'Rejected'\)/
    );
  });

  it('creates the reschedule_requests table with CASCADE on appointment', () => {
    assert.match(
      sql,
      /CREATE TABLE IF NOT EXISTS reschedule_requests/
    );
    assert.match(
      sql,
      /appointment_id UUID NOT NULL REFERENCES appointments\(appointment_id\) ON DELETE CASCADE/
    );
  });

  it('enforces one pending reschedule request per appointment', () => {
    assert.match(
      sql,
      /CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_pending_reschedule_request/
    );
  });
});

describe('014_appointment_reminders.sql', () => {
  const sql = fs.readFileSync(APPOINTMENT_REMINDERS_MIGRATION_PATH, 'utf8');

  it('adds 24h and 2h reminder sent-at columns to appointments', () => {
    assert.match(
      sql,
      /ADD COLUMN IF NOT EXISTS reminder_24h_sent_at TIMESTAMPTZ/
    );
    assert.match(
      sql,
      /ADD COLUMN IF NOT EXISTS reminder_2h_sent_at TIMESTAMPTZ/
    );
  });
});

describe('015_device_tokens.sql', () => {
  const sql = fs.readFileSync(DEVICE_TOKENS_MIGRATION_PATH, 'utf8');

  it('adds a nullable device_token column to users', () => {
    assert.match(sql, /ADD COLUMN IF NOT EXISTS device_token TEXT/);
  });

  it('indexes registered device tokens', () => {
    assert.match(sql, /CREATE INDEX IF NOT EXISTS idx_users_device_token/);
    assert.match(sql, /WHERE device_token IS NOT NULL/);
  });
});

describe('016_facility_no_show_policy.sql', () => {
  const sql = fs.readFileSync(FACILITY_NO_SHOW_POLICY_MIGRATION_PATH, 'utf8');

  it('adds per-facility missed grace with bounds', () => {
    assert.match(sql, /ADD COLUMN IF NOT EXISTS missed_grace_minutes INTEGER/);
    assert.match(sql, /missed_grace_minutes <= 1440/);
  });

  it('adds opt-in no-show cooldown threshold and window', () => {
    assert.match(
      sql,
      /ADD COLUMN IF NOT EXISTS no_show_cooldown_threshold INTEGER/
    );
    assert.match(
      sql,
      /ADD COLUMN IF NOT EXISTS no_show_cooldown_window_hours INTEGER/
    );
    assert.match(sql, /no_show_cooldown_threshold >= 1/);
    assert.match(sql, /no_show_cooldown_window_hours <= 8760/);
  });
});

describe('017_payments.sql', () => {
  const sql = fs.readFileSync(PAYMENTS_MIGRATION_PATH, 'utf8');

  it('adds the opt-in deposit_required flag defaulting to false', () => {
    assert.match(
      sql,
      /ADD COLUMN IF NOT EXISTS deposit_required BOOLEAN NOT NULL DEFAULT FALSE/
    );
  });

  it('creates payment provider and status enums', () => {
    assert.match(
      sql,
      /CREATE TYPE payment_provider_type AS ENUM \('TELEBIRR', 'CBE_BIRR', 'MOCK'\)/
    );
    assert.match(
      sql,
      /CREATE TYPE payment_status_type AS ENUM \('CREATED', 'PENDING', 'SUCCEEDED', 'FAILED', 'EXPIRED'\)/
    );
  });

  it('creates the payments table linked to appointments, users, and facilities', () => {
    assert.match(sql, /CREATE TABLE IF NOT EXISTS payments/);
    assert.match(
      sql,
      /appointment_id UUID NOT NULL REFERENCES appointments\(appointment_id\) ON DELETE CASCADE/
    );
    assert.match(sql, /amount_etb DECIMAL\(12, 2\) NOT NULL CHECK \(amount_etb > 0\)/);
  });

  it('indexes appointment lookups and unique provider references', () => {
    assert.match(sql, /CREATE INDEX IF NOT EXISTS idx_payments_appointment_id/);
    assert.match(sql, /CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_provider_ref/);
    assert.match(sql, /WHERE provider_ref IS NOT NULL/);
  });
});

describe('018_waitlist_entries.sql', () => {
  const sql = fs.readFileSync(WAITLIST_ENTRIES_MIGRATION_PATH, 'utf8');

  it('creates the waitlist status enum and entries table', () => {
    assert.match(
      sql,
      /CREATE TYPE waitlist_status AS ENUM \('Waiting', 'Offered', 'Accepted', 'Declined', 'Expired', 'Cancelled'\)/
    );
    assert.match(sql, /CREATE TABLE IF NOT EXISTS waitlist_entries/);
    assert.match(sql, /doctor_id UUID NOT NULL REFERENCES doctors\(doctor_id\)/);
    assert.match(sql, /patient_id UUID NOT NULL REFERENCES patients\(patient_id\)/);
    assert.match(
      sql,
      /slot_id UUID REFERENCES appointment_slots\(slot_id\)/
    );
    assert.match(
      sql,
      /appointment_id UUID REFERENCES appointments\(appointment_id\)/
    );
  });

  it('enforces one active entry per patient per doctor and one offer per slot', () => {
    assert.match(
      sql,
      /CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_active_waitlist_entry/
    );
    assert.match(
      sql,
      /CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_offered_waitlist_slot/
    );
    assert.match(sql, /WHERE status = 'Offered' AND slot_id IS NOT NULL/);
  });

  it('indexes queue order and offer expiry sweeps', () => {
    assert.match(sql, /CREATE INDEX IF NOT EXISTS idx_waitlist_queue/);
    assert.match(sql, /CREATE INDEX IF NOT EXISTS idx_waitlist_offer_expiry/);
    assert.match(sql, /CREATE INDEX IF NOT EXISTS idx_waitlist_patient/);
  });
});
