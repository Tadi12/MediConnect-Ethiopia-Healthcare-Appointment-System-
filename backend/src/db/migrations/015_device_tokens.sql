-- Real push notifications (FR-049): latest FCM device token per user.
-- Registered by the mobile app after sign-in (POST /notifications/device-token)
-- and cleared on sign-out. A newer registration overwrites the previous token,
-- so at most one active device receives pushes per account.

ALTER TABLE users
  ADD COLUMN IF NOT EXISTS device_token TEXT;

CREATE INDEX IF NOT EXISTS idx_users_device_token
  ON users (device_token)
  WHERE device_token IS NOT NULL;
