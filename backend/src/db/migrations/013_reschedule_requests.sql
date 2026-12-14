CREATE TYPE reschedule_request_status AS ENUM ('Pending', 'Approved', 'Rejected');

CREATE TABLE IF NOT EXISTS reschedule_requests (
  request_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  appointment_id UUID NOT NULL REFERENCES appointments(appointment_id) ON DELETE CASCADE,
  old_slot_id UUID NOT NULL REFERENCES appointment_slots(slot_id),
  new_slot_id UUID NOT NULL REFERENCES appointment_slots(slot_id),
  status reschedule_request_status NOT NULL DEFAULT 'Pending',
  requested_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  responded_at TIMESTAMPTZ,
  rejection_reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- One pending reschedule request per appointment at a time.
CREATE UNIQUE INDEX IF NOT EXISTS idx_unique_pending_reschedule_request
ON reschedule_requests (appointment_id)
WHERE status = 'Pending';

CREATE INDEX IF NOT EXISTS idx_reschedule_requests_appointment ON reschedule_requests(appointment_id);
CREATE INDEX IF NOT EXISTS idx_reschedule_requests_status ON reschedule_requests(status);
