-- Creative Proofing database schema
-- Source: https://personalsoftwarefactory.com/blueprints/creative-proofing (data model, section 5 of the blueprint)
-- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite). All timestamps are UTC.
-- License: MIT. Free to copy and adapt.

-- The single settings row. id is fixed at 1 so the table can never hold a second row.
CREATE TABLE settings (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  company_name TEXT NOT NULL CHECK (length(company_name) BETWEEN 1 AND 80),
  company_domain TEXT NOT NULL, -- addresses on this domain are staff and can't be added as outside reviewers
  time_zone TEXT NOT NULL, -- IANA name; due dates, Overdue, reminders and the export use this zone
  reminder_time TEXT NOT NULL DEFAULT '09:00' CHECK (length(reminder_time) = 5 AND substr(reminder_time, 3, 1) = ':'), -- HH:MM; the job sends reminders on runs at or after it
  from_name TEXT NOT NULL
);

-- A staff member with an account.
-- App rule (R10): the last active admin can't be deactivated or made a member; deactivating an owner of open assets, or the only reviewer of one, is refused.
CREATE TABLE people (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL CHECK (length(name) BETWEEN 2 AND 80),
  email TEXT NOT NULL UNIQUE CHECK (email = lower(email)), -- stored lowercase
  role TEXT NOT NULL CHECK (role IN ('admin', 'member')),
  active BOOLEAN NOT NULL DEFAULT TRUE
);

-- A group of assets, usually one client job.
CREATE TABLE projects (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL CHECK (length(name) BETWEEN 1 AND 80),
  client_name TEXT NOT NULL CHECK (length(client_name) BETWEEN 1 AND 80),
  created_at TIMESTAMP NOT NULL
);
CREATE UNIQUE INDEX projects_name ON projects (lower(name));

-- One thing being reviewed (a menu board, a brochure). Its status is worked out from decisions, not stored.
-- App rule (section 6): Archived, Draft (no version), Changes requested, Approved (every active reviewer approved), otherwise In review.
-- App rule (section 7): the owner is an active person who is not an active internal reviewer of the asset.
CREATE TABLE assets (
  id TEXT PRIMARY KEY,
  project_id TEXT NOT NULL REFERENCES projects(id),
  title TEXT NOT NULL CHECK (length(title) BETWEEN 1 AND 80),
  owner_id TEXT NOT NULL REFERENCES people(id),
  approved_at TIMESTAMP, -- set when the status becomes Approved, cleared when it goes back to In review or Changes requested
  archived_at TIMESTAMP, -- archived assets are read-only and their links stop working
  created_at TIMESTAMP NOT NULL
);
CREATE UNIQUE INDEX assets_title ON assets (project_id, lower(title));

-- One uploaded file of an asset. The current version is the one with the highest number.
-- App rule (R1): PNG, JPEG or PDF by content, at most 26,214,400 bytes; page_count is read from the PDF on upload.
-- App rule (R2): due_on is today or later in the company time zone when it is set.
CREATE TABLE versions (
  id TEXT PRIMARY KEY,
  asset_id TEXT NOT NULL REFERENCES assets(id),
  number INTEGER NOT NULL CHECK (number >= 1), -- 1, 2, 3 per asset, never reused
  file_name TEXT NOT NULL, -- as uploaded
  file_type TEXT NOT NULL CHECK (file_type IN ('png', 'jpeg', 'pdf')),
  page_count INTEGER CHECK (page_count >= 1), -- PDFs only
  storage_key TEXT NOT NULL UNIQUE, -- assets/<asset id>/v<number>.<png, jpg or pdf> in private storage
  note TEXT CHECK (note IS NULL OR length(note) <= 500), -- what changed
  due_on DATE NOT NULL,
  due_set_at TIMESTAMP NOT NULL, -- when due_on was last set; no due-tomorrow reminder if this falls on or after the day before due_on
  uploaded_by TEXT NOT NULL REFERENCES people(id),
  uploaded_at TIMESTAMP NOT NULL,
  UNIQUE (asset_id, number),
  CHECK ((file_type = 'pdf') = (page_count IS NOT NULL))
);

-- A reviewer of one asset: a staff member, or an outside person who reviews through a personal link.
-- App rule (R3): a person or email is an active reviewer on an asset only once; outside emails are never on company_domain.
-- App rule (R3): an asset always keeps at least one active reviewer.
CREATE TABLE asset_reviewers (
  id TEXT PRIMARY KEY,
  asset_id TEXT NOT NULL REFERENCES assets(id),
  kind TEXT NOT NULL CHECK (kind IN ('internal', 'external')),
  person_id TEXT REFERENCES people(id), -- internal reviewers only
  name TEXT CHECK (name IS NULL OR length(name) BETWEEN 2 AND 80), -- outside reviewers only
  email TEXT CHECK (email IS NULL OR email = lower(email)), -- outside reviewers only, stored lowercase
  token TEXT UNIQUE CHECK (token IS NULL OR length(token) >= 32), -- outside reviewers only; the link is /r/<token>
  added_at TIMESTAMP NOT NULL,
  removed_at TIMESTAMP, -- set when removed; the link stops working and a new add gets a new token
  CHECK ((kind = 'internal' AND person_id IS NOT NULL AND name IS NULL AND email IS NULL AND token IS NULL)
      OR (kind = 'external' AND person_id IS NULL AND name IS NOT NULL AND email IS NOT NULL AND token IS NOT NULL))
);
CREATE UNIQUE INDEX asset_reviewers_active_person ON asset_reviewers (asset_id, person_id) WHERE removed_at IS NULL AND person_id IS NOT NULL;
CREATE UNIQUE INDEX asset_reviewers_active_email ON asset_reviewers (asset_id, email) WHERE removed_at IS NULL AND email IS NOT NULL;

-- One reviewer's decision on one version.
-- App rule (R4): only an active reviewer decides, and only on the current version.
-- App rule (R6): decisions lock once the asset is Approved, until a new version or a new reviewer.
CREATE TABLE decisions (
  id TEXT PRIMARY KEY,
  version_id TEXT NOT NULL REFERENCES versions(id),
  reviewer_id TEXT NOT NULL REFERENCES asset_reviewers(id),
  value TEXT NOT NULL DEFAULT 'pending' CHECK (value IN ('pending', 'approved', 'changes_requested')),
  decided_at TIMESTAMP, -- empty while pending
  reminded_due_soon_at TIMESTAMP, -- the due-tomorrow reminder went out
  reminded_overdue_at TIMESTAMP, -- the overdue reminder went out
  UNIQUE (version_id, reviewer_id),
  CHECK ((value = 'pending') = (decided_at IS NULL))
);

-- A comment on one version: shared (numbered, seen by outside reviewers) or an internal note (staff only, never numbered or pinned).
-- App rule (R7): pins only on images, pages only on PDFs and at most page_count; comments go on the current version only and are never edited or deleted.
-- App rule (R5): a changes request note is saved here as a shared, unpinned comment by that reviewer.
CREATE TABLE comments (
  id TEXT PRIMARY KEY,
  version_id TEXT NOT NULL REFERENCES versions(id),
  visibility TEXT NOT NULL CHECK (visibility IN ('shared', 'internal')),
  number INTEGER CHECK (number >= 1), -- shared comments only: 1, 2, 3 per version in order of creation
  author_person_id TEXT REFERENCES people(id),
  author_reviewer_id TEXT REFERENCES asset_reviewers(id), -- an outside reviewer, through their link
  body TEXT NOT NULL CHECK (length(body) BETWEEN 1 AND 2000),
  pin_x INTEGER CHECK (pin_x BETWEEN 0 AND 100), -- percent of the displayed width
  pin_y INTEGER CHECK (pin_y BETWEEN 0 AND 100), -- percent of the displayed height
  page INTEGER CHECK (page >= 1),
  resolved_at TIMESTAMP,
  resolved_by TEXT REFERENCES people(id), -- only staff resolve
  created_at TIMESTAMP NOT NULL,
  UNIQUE (version_id, number),
  CHECK ((author_person_id IS NULL) <> (author_reviewer_id IS NULL)),
  CHECK ((pin_x IS NULL) = (pin_y IS NULL)),
  CHECK ((visibility = 'shared') = (number IS NOT NULL)),
  CHECK (visibility = 'shared' OR (pin_x IS NULL AND page IS NULL AND author_person_id IS NOT NULL)),
  CHECK ((resolved_at IS NULL) = (resolved_by IS NULL))
);

-- One change, written by every action. Append-only.
-- App rule (R11): events are never edited or deleted. A job run that changes nothing writes no event.
CREATE TABLE events (
  id TEXT PRIMARY KEY,
  at TIMESTAMP NOT NULL,
  actor TEXT NOT NULL, -- a person id, "reviewer:<asset reviewer id>" for an outside reviewer, or "system" for the job
  type TEXT NOT NULL, -- e.g. version_uploaded, approved, changes_requested, reviewer_removed
  data TEXT -- details as JSON text
);

-- One email in the outbox. Every email is written here first, then sent.
CREATE TABLE notifications (
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL, -- which trigger in section 10, e.g. review_requested, due_tomorrow, overdue
  to_email TEXT NOT NULL,
  subject TEXT NOT NULL,
  body TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'queued' CHECK (status IN ('queued', 'sent', 'failed', 'logged')), -- logged when no email provider is configured
  error TEXT,
  created_at TIMESTAMP NOT NULL
);
