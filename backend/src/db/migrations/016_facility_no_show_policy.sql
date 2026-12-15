-- OQ-02/OQ-03 resolution (SRS 7.2):
-- * Auto-Missed grace is configurable per facility; NULL falls back to the
--   global MISSED_GRACE_MINUTES environment default (30 minutes).
-- * Repeat no-shows can trigger a temporary booking cooldown, opt-in per
--   facility. NULL threshold disables the cooldown (Missed stays
--   informational); a NULL window defaults to 720 hours (30 days) in the
--   booking service.

ALTER TABLE healthcare_facilities
  ADD COLUMN IF NOT EXISTS missed_grace_minutes INTEGER
    CHECK (missed_grace_minutes IS NULL OR (missed_grace_minutes >= 0 AND missed_grace_minutes <= 1440));

ALTER TABLE healthcare_facilities
  ADD COLUMN IF NOT EXISTS no_show_cooldown_threshold INTEGER
    CHECK (no_show_cooldown_threshold IS NULL OR (no_show_cooldown_threshold >= 1 AND no_show_cooldown_threshold <= 100));

ALTER TABLE healthcare_facilities
  ADD COLUMN IF NOT EXISTS no_show_cooldown_window_hours INTEGER
    CHECK (no_show_cooldown_window_hours IS NULL OR (no_show_cooldown_window_hours >= 1 AND no_show_cooldown_window_hours <= 8760));
