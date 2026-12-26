-- Document Sharing database schema
-- Source: https://personalsoftwarefactory.com/blueprints/document-sharing (data model, section 5 of the blueprint)
-- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite). All timestamps are UTC.
-- License: MIT. Free to copy and adapt.

-- The single settings row. id is fixed at 1 so the table can never hold a second row.
CREATE TABLE settings (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  company_name TEXT NOT NULL CHECK (length(company_name) BETWEEN 1 AND 80),
  company_domain TEXT NOT NULL, -- addresses on this domain are staff: their visits are internal and they can't be link recipients
  time_zone TEXT NOT NULL, -- IANA name; dates on screens, expiry, the 7-day count, reminders and the export use this zone
  reminder_time TEXT NOT NULL DEFAULT '09:00' CHECK (length(reminder_time) = 5 AND substr(reminder_time, 3, 1) = ':'), -- HH:MM; the job sends reminders on runs at or after it
  unopened_after_days INTEGER NOT NULL DEFAULT 3 CHECK (unopened_after_days BETWEEN 1 AND 30)
);

-- A staff member with an account.
-- App rule (R11): the last active admin can't be deactivated or made a member; deactivating the owner of a document that is not archived is refused.
CREATE TABLE people (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL CHECK (length(name) BETWEEN 2 AND 80),
  email TEXT NOT NULL UNIQUE CHECK (email = lower(email)), -- stored lowercase
  role TEXT NOT NULL CHECK (role IN ('admin', 'member')),
  active BOOLEAN NOT NULL DEFAULT TRUE
);

-- One document that is shared, for example a deck or a proposal. Its current version is the one with the highest number.
-- App rule (section 7): an archived document stops all its links and refuses new versions, new links and owner changes.
CREATE TABLE documents (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL CHECK (length(title) BETWEEN 1 AND 80),
  owner_id TEXT NOT NULL REFERENCES people(id), -- an active person
  archived_at TIMESTAMP,
  created_at TIMESTAMP NOT NULL
);
CREATE UNIQUE INDEX documents_title ON documents (lower(title));

-- One uploaded PDF of a document. A new version is shown behind every link at once.
-- App rule (R1): a PDF by its contents, at most 26,214,400 bytes; page_count is read from the PDF on upload.
CREATE TABLE versions (
  id TEXT PRIMARY KEY,
  document_id TEXT NOT NULL REFERENCES documents(id),
  number INTEGER NOT NULL CHECK (number >= 1), -- 1, 2, 3 per document, never reused
  file_name TEXT NOT NULL, -- as uploaded; the download uses this name
  page_count INTEGER NOT NULL CHECK (page_count >= 1),
  storage_key TEXT NOT NULL UNIQUE, -- documents/<document id>/v<number>.pdf in private storage
  note TEXT CHECK (note IS NULL OR length(note) <= 200), -- what changed
  uploaded_by TEXT NOT NULL REFERENCES people(id),
  uploaded_at TIMESTAMP NOT NULL,
  UNIQUE (document_id, number)
);

-- One shareable link to a document, usually one per recipient or place. The address is /l/<token>.
-- App rule (section 7): status is Archived, Off, Expired (expires_on before today in the company time zone) or Active, in that order.
-- App rule (R3): recipient_email is never on company_domain; expires_on is today or later when it is set.
CREATE TABLE links (
  id TEXT PRIMARY KEY,
  document_id TEXT NOT NULL REFERENCES documents(id),
  name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 80),
  recipient_name TEXT CHECK (recipient_name IS NULL OR length(recipient_name) <= 80),
  recipient_email TEXT CHECK (recipient_email IS NULL OR recipient_email = lower(recipient_email)),
  token TEXT NOT NULL UNIQUE CHECK (length(token) >= 32), -- random, URL-safe, never changed
  require_email BOOLEAN NOT NULL DEFAULT TRUE, -- the visitor types an email before anything is shown
  allow_download BOOLEAN NOT NULL DEFAULT FALSE,
  expires_on DATE, -- the link works through the whole of this day
  notify_on_open BOOLEAN NOT NULL DEFAULT TRUE,
  created_by TEXT NOT NULL REFERENCES people(id),
  created_at TIMESTAMP NOT NULL,
  disabled_at TIMESTAMP, -- set while the link is turned off
  last_open_email_at TIMESTAMP, -- at most one open email per link per 60 minutes
  unopened_reminder_at TIMESTAMP -- set when the one not-opened reminder is sent
);
CREATE UNIQUE INDEX links_name ON links (document_id, lower(name));

-- One visit to a link from one browser, on one version.
-- App rule (section 6): a visit from the same browser on the same link and version within 30 minutes of last_seen_at continues this row.
-- App rule (R6): internal = the email is on company_domain; other_viewer = the link has a recipient_email and the visitor's email differs.
CREATE TABLE visits (
  id TEXT PRIMARY KEY,
  link_id TEXT NOT NULL REFERENCES links(id),
  version_id TEXT NOT NULL REFERENCES versions(id), -- the version shown
  visitor_key TEXT NOT NULL, -- random id kept in a cookie, one per browser
  visitor_email TEXT CHECK (visitor_email IS NULL OR visitor_email = lower(visitor_email)), -- empty when the link did not ask
  internal BOOLEAN NOT NULL DEFAULT FALSE, -- internal visits are listed but left out of every count, email and export
  other_viewer BOOLEAN NOT NULL DEFAULT FALSE,
  started_at TIMESTAMP NOT NULL,
  last_seen_at TIMESTAMP NOT NULL,
  total_seconds INTEGER NOT NULL DEFAULT 0 CHECK (total_seconds >= 0), -- the sum of this visit's page seconds
  downloaded_at TIMESTAMP,
  CHECK (NOT (internal AND other_viewer)),
  CHECK (visitor_email IS NOT NULL OR (internal = FALSE AND other_viewer = FALSE))
);
CREATE INDEX visits_link ON visits (link_id, started_at);

-- Time spent on one page during one visit. The row is created when the page is first shown.
-- App rule (section 6): each report adds a whole number of seconds from 0 to 10, only while the tab is visible.
CREATE TABLE page_views (
  id TEXT PRIMARY KEY,
  visit_id TEXT NOT NULL REFERENCES visits(id),
  page INTEGER NOT NULL CHECK (page >= 1), -- App rule (R7): at most the visit version's page_count
  seconds INTEGER NOT NULL DEFAULT 0 CHECK (seconds >= 0),
  first_seen_at TIMESTAMP NOT NULL,
  UNIQUE (visit_id, page)
);

-- Append-only log of every change. Never edited or deleted. Page reports write no event.
CREATE TABLE events (
  id TEXT PRIMARY KEY,
  at TIMESTAMP NOT NULL,
  actor TEXT NOT NULL, -- a person id, a link token for visitor actions, or 'system' for the job
  type TEXT NOT NULL,
  data TEXT -- details of the change, as text
);

-- Every email, written here first and then sent. With no email provider, status is logged.
CREATE TABLE notifications (
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL, -- for example opened, other_viewer, not_opened
  to_email TEXT NOT NULL,
  subject TEXT NOT NULL,
  body TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'queued' CHECK (status IN ('queued', 'sent', 'failed', 'logged')),
  error TEXT,
  created_at TIMESTAMP NOT NULL
);
