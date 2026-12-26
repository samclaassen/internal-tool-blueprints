-- Seed data for the Document Sharing schema, from section 14 of the blueprint. Load after document-sharing.sql.
-- Today is Thursday 2026-10-15 in America/New_York (UTC-4 on every date below), so 09:00 local is 13:00 UTC.
-- The link tokens and visitor keys are the fixed seed values the spec gives. Storage keys follow the format in section 5.
-- Each visit's last_seen_at is started_at plus its total seconds, and each page's first_seen_at adds the seconds of the pages before it (section 14).

INSERT INTO settings (id, company_name, company_domain, time_zone, reminder_time, unopened_after_days) VALUES
  (1, 'Ledgerline', 'ledgerline.example', 'America/New_York', '09:00', 3);

INSERT INTO people (id, name, email, role, active) VALUES
  ('person_nina', 'Nina Alvarez', 'nina@ledgerline.example', 'admin', TRUE),
  ('person_marcus', 'Marcus Lee', 'marcus@ledgerline.example', 'member', TRUE),
  ('person_hana', 'Hana Sato', 'hana@ledgerline.example', 'member', TRUE),
  ('person_owen', 'Owen Price', 'owen@ledgerline.example', 'member', TRUE);

INSERT INTO documents (id, title, owner_id, archived_at, created_at) VALUES
  ('doc_deck', 'Ledgerline overview deck', 'person_owen', NULL, '2026-09-14 13:00:00'),
  ('doc_proposal', 'Brightway proposal', 'person_marcus', NULL, '2026-10-09 13:30:00'),
  ('doc_security', 'Security overview', 'person_nina', NULL, '2026-10-01 17:00:00');

INSERT INTO versions (id, document_id, number, file_name, page_count, storage_key, note, uploaded_by, uploaded_at) VALUES
  ('ver_deck_1', 'doc_deck', 1, 'ledgerline-overview-v1.pdf', 10, 'documents/doc_deck/v1.pdf', NULL, 'person_owen', '2026-09-14 13:00:00'),
  ('ver_deck_2', 'doc_deck', 2, 'ledgerline-overview-v2.pdf', 12, 'documents/doc_deck/v2.pdf', 'New pricing slide on page 4.', 'person_owen', '2026-10-05 14:00:00'),
  ('ver_proposal_1', 'doc_proposal', 1, 'brightway-proposal.pdf', 8, 'documents/doc_proposal/v1.pdf', NULL, 'person_marcus', '2026-10-09 13:30:00'),
  ('ver_security_1', 'doc_security', 1, 'security-overview.pdf', 4, 'documents/doc_security/v1.pdf', NULL, 'person_nina', '2026-10-01 17:00:00');

INSERT INTO links (id, document_id, name, recipient_name, recipient_email, token, require_email, allow_download, expires_on, notify_on_open, created_by, created_at, disabled_at, last_open_email_at, unopened_reminder_at) VALUES
  ('link_l1', 'doc_deck', 'Brightway: Ella Ford', 'Ella Ford', 'ella@brightway.example', 'brightway-deck-seedlink-000000000001', TRUE, FALSE, NULL, TRUE, 'person_marcus', '2026-10-09 14:00:00', NULL, NULL, NULL),
  ('link_l2', 'doc_proposal', 'Brightway: Ella Ford', 'Ella Ford', 'ella@brightway.example', 'brightway-prop-seedlink-000000000002', TRUE, TRUE, '2026-10-30', TRUE, 'person_marcus', '2026-10-09 14:05:00', NULL, NULL, NULL),
  ('link_l3', 'doc_deck', 'Website: demo request page', NULL, NULL, 'website-deck-seedlink-00000000000003', FALSE, TRUE, NULL, TRUE, 'person_owen', '2026-09-14 13:10:00', NULL, NULL, NULL),
  ('link_l4', 'doc_security', 'Kestrel Labs: Raj Mehta', 'Raj Mehta', 'raj@kestrel.example', 'kestrel-security-seedlink-0000000004', TRUE, FALSE, NULL, TRUE, 'person_hana', '2026-10-12 15:00:00', NULL, NULL, NULL),
  ('link_l5', 'doc_deck', 'Pinecrest: Tom Ruiz', 'Tom Ruiz', 'tom@pinecrest.example', 'pinecrest-deck-seedlink-000000000005', FALSE, FALSE, '2026-10-14', TRUE, 'person_hana', '2026-10-13 19:00:00', NULL, NULL, NULL);

-- Visit 6 is Marcus testing his own link: internal, so it is left out of every count.
INSERT INTO visits (id, link_id, version_id, visitor_key, visitor_email, internal, other_viewer, started_at, last_seen_at, total_seconds, downloaded_at) VALUES
  ('visit_1', 'link_l1', 'ver_deck_2', 'seed-visitor-1', 'ella@brightway.example', FALSE, FALSE, '2026-10-12 18:02:00', '2026-10-12 18:05:25', 205, NULL),
  ('visit_2', 'link_l1', 'ver_deck_2', 'seed-visitor-2', 'dan@brightway.example', FALSE, TRUE, '2026-10-14 20:30:00', '2026-10-14 20:34:35', 275, NULL),
  ('visit_3', 'link_l2', 'ver_proposal_1', 'seed-visitor-3', 'ella@brightway.example', FALSE, FALSE, '2026-10-13 13:15:00', '2026-10-13 13:20:20', 320, '2026-10-13 13:18:00'),
  ('visit_4', 'link_l3', 'ver_deck_1', 'seed-visitor-4', NULL, FALSE, FALSE, '2026-09-30 15:00:00', '2026-09-30 15:00:24', 24, NULL),
  ('visit_5', 'link_l3', 'ver_deck_2', 'seed-visitor-5', NULL, FALSE, FALSE, '2026-10-14 00:10:00', '2026-10-14 00:10:30', 30, NULL),
  ('visit_6', 'link_l1', 'ver_deck_2', 'seed-visitor-6', 'marcus@ledgerline.example', TRUE, FALSE, '2026-10-09 14:01:00', '2026-10-09 14:01:05', 5, NULL);

INSERT INTO page_views (id, visit_id, page, seconds, first_seen_at) VALUES
  ('pv_1_1', 'visit_1', 1, 20, '2026-10-12 18:02:00'),
  ('pv_1_2', 'visit_1', 2, 35, '2026-10-12 18:02:20'),
  ('pv_1_3', 'visit_1', 3, 15, '2026-10-12 18:02:55'),
  ('pv_1_4', 'visit_1', 4, 62, '2026-10-12 18:03:10'),
  ('pv_1_5', 'visit_1', 5, 40, '2026-10-12 18:04:12'),
  ('pv_1_6', 'visit_1', 6, 8, '2026-10-12 18:04:52'),
  ('pv_1_7', 'visit_1', 7, 25, '2026-10-12 18:05:00'),
  ('pv_2_1', 'visit_2', 1, 10, '2026-10-14 20:30:00'),
  ('pv_2_2', 'visit_2', 2, 12, '2026-10-14 20:30:10'),
  ('pv_2_3', 'visit_2', 3, 9, '2026-10-14 20:30:22'),
  ('pv_2_4', 'visit_2', 4, 95, '2026-10-14 20:30:31'),
  ('pv_2_5', 'visit_2', 5, 30, '2026-10-14 20:32:06'),
  ('pv_2_6', 'visit_2', 6, 14, '2026-10-14 20:32:36'),
  ('pv_2_7', 'visit_2', 7, 22, '2026-10-14 20:32:50'),
  ('pv_2_8', 'visit_2', 8, 18, '2026-10-14 20:33:12'),
  ('pv_2_9', 'visit_2', 9, 11, '2026-10-14 20:33:30'),
  ('pv_2_10', 'visit_2', 10, 7, '2026-10-14 20:33:41'),
  ('pv_2_11', 'visit_2', 11, 6, '2026-10-14 20:33:48'),
  ('pv_2_12', 'visit_2', 12, 41, '2026-10-14 20:33:54'),
  ('pv_3_1', 'visit_3', 1, 15, '2026-10-13 13:15:00'),
  ('pv_3_2', 'visit_3', 2, 30, '2026-10-13 13:15:15'),
  ('pv_3_3', 'visit_3', 3, 48, '2026-10-13 13:15:45'),
  ('pv_3_4', 'visit_3', 4, 120, '2026-10-13 13:16:33'),
  ('pv_3_5', 'visit_3', 5, 64, '2026-10-13 13:18:33'),
  ('pv_3_6', 'visit_3', 6, 20, '2026-10-13 13:19:37'),
  ('pv_3_7', 'visit_3', 7, 9, '2026-10-13 13:19:57'),
  ('pv_3_8', 'visit_3', 8, 14, '2026-10-13 13:20:06'),
  ('pv_4_1', 'visit_4', 1, 8, '2026-09-30 15:00:00'),
  ('pv_4_2', 'visit_4', 2, 6, '2026-09-30 15:00:08'),
  ('pv_4_3', 'visit_4', 3, 10, '2026-09-30 15:00:14'),
  ('pv_5_1', 'visit_5', 1, 6, '2026-10-14 00:10:00'),
  ('pv_5_2', 'visit_5', 2, 4, '2026-10-14 00:10:06'),
  ('pv_5_3', 'visit_5', 3, 3, '2026-10-14 00:10:10'),
  ('pv_5_4', 'visit_5', 4, 12, '2026-10-14 00:10:13'),
  ('pv_5_5', 'visit_5', 5, 5, '2026-10-14 00:10:25'),
  ('pv_6_1', 'visit_6', 1, 5, '2026-10-09 14:01:00');

-- The outbox and the events log start empty (section 14).
