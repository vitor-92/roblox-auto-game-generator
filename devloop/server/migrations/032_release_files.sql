-- The installers themselves, served by the API (GET /downloads/<name>) so
-- the update feed and the site's download link need no other host. The
-- release script uploads them with the release token. A mandatory release
-- makes every app below it update before going on.
CREATE TABLE app_release_files (
  name text PRIMARY KEY,
  content bytea NOT NULL,
  sha256 text NOT NULL,
  size int NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE app_releases ADD COLUMN mandatory boolean NOT NULL DEFAULT false;
-- A local server under test serves its own downloads over http.
ALTER TABLE app_releases DROP CONSTRAINT app_releases_url_check;
ALTER TABLE app_releases ADD CONSTRAINT app_releases_url_check CHECK (url LIKE 'https://%' OR url LIKE 'http://127.0.0.1:%' OR url LIKE 'http://localhost:%');
