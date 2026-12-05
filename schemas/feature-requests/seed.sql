-- Seed data for the Feature Requests schema, from section 14 of the blueprint. Load after feature-requests.sql.
-- Quill, a writing app for teams. Only the rows the spec fully defines are loaded: see the seedNote on the schema page.

-- The spec gives no From address, so from_email is empty.
INSERT INTO settings (id, company_name, board_title, from_email, company_domain, posts_per_day_limit) VALUES
  (1, 'Quill', 'Quill ideas', NULL, 'quill.example', 5);

INSERT INTO team_members (id, name, email, role, active) VALUES
  ('nina', 'Nina Shah', 'nina@quill.example', 'admin', TRUE),
  ('omar', 'Omar Ali', 'omar@quill.example', 'member', TRUE);

-- Monthly revenue in cents: $2,400 a month is 240000.
INSERT INTO accounts (id, company, domain, mrr_cents) VALUES
  ('acme-books', 'Acme Books', 'acmebooks.example', 240000),
  ('bluebird', 'Bluebird', 'bluebird.example', 90000),
  ('pine-labs', 'Pine Labs', 'pinelabs.example', 30000),
  ('harbor-studio', 'Harbor Studio', 'harborstudio.example', 150000);
