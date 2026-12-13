-- User profile fields for role-specific Edit Profile.
-- Names and photos keep living on the role rows (patients, doctors,
-- facility_staff). The users columns are the fallback/mirror for accounts
-- without a role row (SYSTEM_ADMIN) and for unified profile reads.
ALTER TABLE users
  ADD COLUMN IF NOT EXISTS full_name VARCHAR(150),
  ADD COLUMN IF NOT EXISTS job_title VARCHAR(100),
  ADD COLUMN IF NOT EXISTS profile_picture_url TEXT;

ALTER TABLE patients
  ADD COLUMN IF NOT EXISTS profile_picture_url TEXT,
  ADD COLUMN IF NOT EXISTS emergency_contact_phone VARCHAR(30);

ALTER TABLE facility_staff
  ADD COLUMN IF NOT EXISTS job_title VARCHAR(100),
  ADD COLUMN IF NOT EXISTS profile_picture_url TEXT;

-- Backfill the users mirror from existing role rows.
UPDATE users u
SET full_name = p.full_name
FROM patients p
WHERE p.user_id = u.user_id AND u.full_name IS NULL;

UPDATE users u
SET full_name = d.full_name, profile_picture_url = d.profile_picture_url
FROM doctors d
WHERE d.user_id = u.user_id AND u.full_name IS NULL;

UPDATE users u
SET full_name = fs.full_name
FROM facility_staff fs
WHERE fs.user_id = u.user_id AND u.full_name IS NULL;
