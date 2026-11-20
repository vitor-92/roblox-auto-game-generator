-- Terms of use and privacy policy (F4.8): the version each account accepted, and when.
ALTER TABLE accounts ADD COLUMN terms_version text;
ALTER TABLE accounts ADD COLUMN terms_accepted_at timestamptz;
