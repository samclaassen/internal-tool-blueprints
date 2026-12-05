-- Seed data for the Timesheets schema, from section 14 of the blueprint. Load after timesheets.sql.
-- The seed day in the spec is Tue 13 Oct 2026; the current week starts Mon 12 Oct. Times are New York time (EDT, UTC-4), stored in UTC.

INSERT INTO people (id, name, email, manager_id, is_admin, active, weekly_capacity_minutes) VALUES
  ('p-dana', 'Dana Ruiz', 'dana@fernway.example', NULL, TRUE, TRUE, 2400),
  ('p-maya', 'Maya Chen', 'maya@fernway.example', 'p-dana', FALSE, TRUE, 2400),
  ('p-sam', 'Sam Okafor', 'sam@fernway.example', 'p-dana', FALSE, TRUE, 2400),
  ('p-jo', 'Jo Park', 'jo@fernway.example', 'p-maya', FALSE, TRUE, 2400),
  ('p-lee', 'Lee Park', 'lee@fernway.example', 'p-maya', FALSE, TRUE, 2400),
  ('p-ben', 'Ben Cho', 'ben@fernway.example', 'p-sam', FALSE, TRUE, 2400);

INSERT INTO settings (id, company_name, email_domain, time_zone, reminder_weekday, reminder_time) VALUES
  (1, 'Fernway', 'fernway.example', 'America/New_York', 'Friday', '15:00');

INSERT INTO clients (id, name, archived) VALUES
  ('cl-acme', 'Acme Corp', FALSE),
  ('cl-bluebird', 'Bluebird', FALSE);

-- The 80% warning for Website redesign went when Jo submitted the week of Oct 5 (Fri 9 Oct, 17:00).
INSERT INTO projects (id, client_id, name, owner_id, billable, rate_cents, budget_minutes, archived, warned_80_at, warned_100_at) VALUES
  ('prj-website', 'cl-acme', 'Website redesign', 'p-maya', TRUE, 15000, 7200, FALSE, '2026-10-09 21:00:00', NULL),
  ('prj-brand', 'cl-bluebird', 'Brand refresh', 'p-sam', TRUE, 14000, 3600, FALSE, NULL, NULL),
  ('prj-admin', NULL, 'Admin and meetings', 'p-dana', FALSE, NULL, NULL, FALSE, NULL, NULL);

INSERT INTO assignments (project_id, person_id) VALUES
  ('prj-website', 'p-jo'), ('prj-website', 'p-lee'), ('prj-website', 'p-maya'),
  ('prj-brand', 'p-ben'), ('prj-brand', 'p-jo'), ('prj-brand', 'p-sam'),
  ('prj-admin', 'p-dana'), ('prj-admin', 'p-maya'), ('prj-admin', 'p-sam'),
  ('prj-admin', 'p-jo'), ('prj-admin', 'p-lee'), ('prj-admin', 'p-ben');

-- Submitted weeks were submitted on their Friday at 17:00. Week versions: 1 draft, 2 submitted, 3 approved.
INSERT INTO weeks (id, person_id, week_start, status, submitted_at, approved_at, approved_by, approver_id, empty_note, reminded_on, version) VALUES
  ('wk-lee-0928', 'p-lee', '2026-09-28', 'approved', '2026-10-02 21:00:00', '2026-10-05 13:00:00', 'p-maya', 'p-maya', NULL, NULL, 3),
  ('wk-jo-0928', 'p-jo', '2026-09-28', 'approved', '2026-10-02 21:00:00', '2026-10-05 13:00:00', 'p-maya', 'p-maya', NULL, NULL, 3),
  ('wk-lee-1005', 'p-lee', '2026-10-05', 'approved', '2026-10-09 21:00:00', '2026-10-13 12:30:00', 'p-maya', 'p-maya', NULL, NULL, 3),
  ('wk-jo-1005', 'p-jo', '2026-10-05', 'submitted', '2026-10-09 21:00:00', NULL, NULL, 'p-maya', NULL, NULL, 2),
  ('wk-ben-1005', 'p-ben', '2026-10-05', 'draft', NULL, NULL, NULL, NULL, NULL, NULL, 1),
  ('wk-lee-1012', 'p-lee', '2026-10-12', 'draft', NULL, NULL, NULL, NULL, NULL, NULL, 1),
  ('wk-jo-1012', 'p-jo', '2026-10-12', 'draft', NULL, NULL, NULL, NULL, NULL, NULL, 1);

-- Day by day: the Oct 5 week of Lee Park is laid out exactly as section 14 gives it. The other weeks follow its stated rule:
-- Monday to Friday, at most 8 h a day, filling the projects in table order. Approved entries carry the rate copied at approval (R9).
INSERT INTO entries (id, week_id, person_id, project_id, date, minutes, note, rate_cents) VALUES
  ('wk-lee-0928-1', 'wk-lee-0928', 'p-lee', 'prj-website', '2026-09-28', 480, NULL, 15000),
  ('wk-lee-0928-2', 'wk-lee-0928', 'p-lee', 'prj-website', '2026-09-29', 480, NULL, 15000),
  ('wk-lee-0928-3', 'wk-lee-0928', 'p-lee', 'prj-website', '2026-09-30', 480, NULL, 15000),
  ('wk-lee-0928-4', 'wk-lee-0928', 'p-lee', 'prj-website', '2026-10-01', 480, NULL, 15000),
  ('wk-lee-0928-5', 'wk-lee-0928', 'p-lee', 'prj-website', '2026-10-02', 360, NULL, 15000),
  ('wk-lee-0928-6', 'wk-lee-0928', 'p-lee', 'prj-admin', '2026-10-02', 120, NULL, NULL),
  ('wk-jo-0928-1', 'wk-jo-0928', 'p-jo', 'prj-website', '2026-09-28', 480, NULL, 15000),
  ('wk-jo-0928-2', 'wk-jo-0928', 'p-jo', 'prj-website', '2026-09-29', 480, NULL, 15000),
  ('wk-jo-0928-3', 'wk-jo-0928', 'p-jo', 'prj-website', '2026-09-30', 240, NULL, 15000),
  ('wk-jo-0928-4', 'wk-jo-0928', 'p-jo', 'prj-brand', '2026-09-30', 240, NULL, 14000),
  ('wk-jo-0928-5', 'wk-jo-0928', 'p-jo', 'prj-brand', '2026-10-01', 480, NULL, 14000),
  ('wk-jo-0928-6', 'wk-jo-0928', 'p-jo', 'prj-brand', '2026-10-02', 240, NULL, 14000),
  ('wk-jo-0928-7', 'wk-jo-0928', 'p-jo', 'prj-admin', '2026-10-02', 240, NULL, NULL),
  ('wk-lee-1005-1', 'wk-lee-1005', 'p-lee', 'prj-website', '2026-10-05', 420, NULL, 15000),
  ('wk-lee-1005-2', 'wk-lee-1005', 'p-lee', 'prj-admin', '2026-10-05', 60, NULL, NULL),
  ('wk-lee-1005-3', 'wk-lee-1005', 'p-lee', 'prj-website', '2026-10-06', 420, NULL, 15000),
  ('wk-lee-1005-4', 'wk-lee-1005', 'p-lee', 'prj-admin', '2026-10-06', 60, NULL, NULL),
  ('wk-lee-1005-5', 'wk-lee-1005', 'p-lee', 'prj-website', '2026-10-07', 420, NULL, 15000),
  ('wk-lee-1005-6', 'wk-lee-1005', 'p-lee', 'prj-admin', '2026-10-07', 60, NULL, NULL),
  ('wk-lee-1005-7', 'wk-lee-1005', 'p-lee', 'prj-website', '2026-10-08', 420, NULL, 15000),
  ('wk-lee-1005-8', 'wk-lee-1005', 'p-lee', 'prj-admin', '2026-10-08', 60, NULL, NULL),
  ('wk-lee-1005-9', 'wk-lee-1005', 'p-lee', 'prj-website', '2026-10-09', 480, NULL, 15000),
  ('wk-jo-1005-1', 'wk-jo-1005', 'p-jo', 'prj-website', '2026-10-05', 120, NULL, NULL),
  ('wk-jo-1005-2', 'wk-jo-1005', 'p-jo', 'prj-brand', '2026-10-05', 360, NULL, NULL),
  ('wk-jo-1005-3', 'wk-jo-1005', 'p-jo', 'prj-brand', '2026-10-06', 30, NULL, NULL),
  ('wk-jo-1005-4', 'wk-jo-1005', 'p-jo', 'prj-admin', '2026-10-06', 450, NULL, NULL),
  ('wk-jo-1005-5', 'wk-jo-1005', 'p-jo', 'prj-admin', '2026-10-07', 480, NULL, NULL),
  ('wk-jo-1005-6', 'wk-jo-1005', 'p-jo', 'prj-admin', '2026-10-08', 480, NULL, NULL),
  ('wk-jo-1005-7', 'wk-jo-1005', 'p-jo', 'prj-admin', '2026-10-09', 360, NULL, NULL),
  ('wk-lee-1012-1', 'wk-lee-1012', 'p-lee', 'prj-website', '2026-10-12', 360, NULL, NULL),
  ('wk-jo-1012-1', 'wk-jo-1012', 'p-jo', 'prj-brand', '2026-10-12', 180, NULL, NULL);
