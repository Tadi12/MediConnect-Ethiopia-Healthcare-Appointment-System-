ALTER TABLE appointments
  ADD COLUMN IF NOT EXISTS consultation_summary TEXT,
  ADD COLUMN IF NOT EXISTS follow_up_recommendation TEXT
    CHECK (follow_up_recommendation IS NULL OR follow_up_recommendation IN ('NONE', '2_WEEKS', '1_MONTH'));
