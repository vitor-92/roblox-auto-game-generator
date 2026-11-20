-- App releases for the auto-updater (F5.4). One row per version and platform:
-- where the signed package is and its updater signature (minisign, made with
-- our updater key at build time). Rows are added by `npm run release:add`.
CREATE TABLE app_releases (
  version text NOT NULL,
  target text NOT NULL CHECK (target IN ('windows', 'linux', 'darwin')),
  arch text NOT NULL,
  channel text NOT NULL DEFAULT 'stable',
  url text NOT NULL CHECK (url LIKE 'https://%'),
  signature text NOT NULL,
  notes text NOT NULL DEFAULT '',
  published_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (version, target, arch, channel)
);
