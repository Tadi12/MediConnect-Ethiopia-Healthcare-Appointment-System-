-- Add a wide cover image for patient discovery cards and facility headers.
ALTER TABLE healthcare_facilities
  ADD COLUMN IF NOT EXISTS cover_image_url TEXT;
