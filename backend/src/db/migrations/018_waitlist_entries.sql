-- Waitlist queue: patients queue per doctor; when a Confirmed appointment is
-- cancelled (or an offer is declined/expired), the freed slot is held (its
-- appointment_slots row stays BOOKED) and offered to the next patient in line.

CREATE TYPE waitlist_status AS ENUM ('Waiting', 'Offered', 'Accepted', 'Declined', 'Expired', 'Cancelled');

CREATE TABLE IF NOT EXISTS waitlist_entries (
  waitlist_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  doctor_id UUID NOT NULL REFERENCES doctors(doctor_id) ON DELETE RESTRICT,
  facility_id UUID NOT NULL REFERENCES healthcare_facilities(facility_id) ON DELETE RESTRICT,
  patient_id UUID NOT NULL REFERENCES patients(patient_id) ON DELETE RESTRICT,
  status waitlist_status NOT NULL DEFAULT 'Waiting',
  visit_type visit_classification NOT NULL DEFAULT 'INITIAL',
  reason_for_visit TEXT,
  slot_id UUID REFERENCES appointment_slots(slot_id) ON DELETE RESTRICT,
  appointment_id UUID REFERENCES appointments(appointment_id) ON DELETE RESTRICT,
  offered_at TIMESTAMPTZ,
  offer_expires_at TIMESTAMPTZ,
  responded_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- One active queue position per patient per doctor.
CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_active_waitlist_entry
ON waitlist_entries (doctor_id, patient_id)
WHERE status IN ('Waiting', 'Offered');

-- A freed slot can be on offer to at most one patient at a time.
CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_offered_waitlist_slot
ON waitlist_entries (slot_id)
WHERE status = 'Offered' AND slot_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_waitlist_queue
ON waitlist_entries (doctor_id, facility_id, status, created_at);

CREATE INDEX IF NOT EXISTS idx_waitlist_offer_expiry
ON waitlist_entries (offer_expires_at)
WHERE status = 'Offered';

CREATE INDEX IF NOT EXISTS idx_waitlist_patient
ON waitlist_entries (patient_id, created_at DESC);
