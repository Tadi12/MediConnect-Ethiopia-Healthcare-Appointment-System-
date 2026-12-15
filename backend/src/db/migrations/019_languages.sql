-- Add Afaan Oromo (om) and Tigrigna (ti) to supported languages.
ALTER TABLE users
  DROP CONSTRAINT IF EXISTS users_preferred_lang_check,
  ADD CONSTRAINT users_preferred_lang_check
    CHECK (preferred_lang IN ('en', 'am', 'om', 'ti'));
