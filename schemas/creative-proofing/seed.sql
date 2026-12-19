-- Seed data for the Creative Proofing schema, from section 14 of the blueprint. Load after creative-proofing.sql.
-- Today is Thursday 2026-10-15 in America/Denver (UTC-6 on every date below), so 09:00 local is 15:00 UTC.
-- The link tokens are the fixed seed tokens the spec gives. Storage keys follow the format in section 5.

INSERT INTO settings (id, company_name, company_domain, time_zone, reminder_time, from_name) VALUES
  (1, 'Fernhill Creative', 'fernhill.example', 'America/Denver', '09:00', 'Fernhill Creative');

INSERT INTO people (id, name, email, role, active) VALUES
  ('person_maya', 'Maya Chen', 'maya@fernhill.example', 'admin', TRUE),
  ('person_rafael', 'Rafael Ortiz', 'rafael@fernhill.example', 'member', TRUE),
  ('person_theo', 'Theo Banks', 'theo@fernhill.example', 'member', TRUE),
  ('person_iris', 'Iris Novak', 'iris@fernhill.example', 'member', TRUE);

INSERT INTO projects (id, name, client_name, created_at) VALUES
  ('project_alder', 'Alder Coffee: spring launch', 'Alder Coffee', '2026-10-01 15:00:00'),
  ('project_brightside', 'Brightside Dental: brochure', 'Brightside Dental', '2026-10-12 15:00:00');

-- Each asset was created when its first version was uploaded; the banner has no version yet.
INSERT INTO assets (id, project_id, title, owner_id, approved_at, archived_at, created_at) VALUES
  ('asset_menu_board', 'project_alder', 'Spring menu board', 'person_theo', NULL, NULL, '2026-10-08 16:00:00'),
  ('asset_email_header', 'project_alder', 'Spring launch email header', 'person_iris', NULL, NULL, '2026-10-09 17:00:00'),
  ('asset_loyalty_card', 'project_alder', 'Loyalty card', 'person_theo', '2026-10-05 14:30:00', NULL, '2026-10-02 15:00:00'),
  ('asset_patient_brochure', 'project_brightside', 'Patient brochure', 'person_iris', NULL, NULL, '2026-10-12 15:30:00'),
  ('asset_trade_show_banner', 'project_brightside', 'Trade show banner', 'person_theo', NULL, NULL, '2026-10-14 22:00:00');

-- due_set_at is each version's upload time.
INSERT INTO versions (id, asset_id, number, file_name, file_type, page_count, storage_key, note, due_on, due_set_at, uploaded_by, uploaded_at) VALUES
  ('version_menu_board_1', 'asset_menu_board', 1, 'menu-board-v1.png', 'png', NULL, 'assets/asset_menu_board/v1.png', NULL, '2026-10-12', '2026-10-08 16:00:00', 'person_theo', '2026-10-08 16:00:00'),
  ('version_menu_board_2', 'asset_menu_board', 2, 'menu-board-v2.png', 'png', NULL, 'assets/asset_menu_board/v2.png', 'Oat milk price fixed.', '2026-10-16', '2026-10-13 20:00:00', 'person_theo', '2026-10-13 20:00:00'),
  ('version_email_header_1', 'asset_email_header', 1, 'email-header-v1.png', 'png', NULL, 'assets/asset_email_header/v1.png', NULL, '2026-10-14', '2026-10-09 17:00:00', 'person_iris', '2026-10-09 17:00:00'),
  ('version_loyalty_card_1', 'asset_loyalty_card', 1, 'loyalty-card.pdf', 'pdf', 2, 'assets/asset_loyalty_card/v1.pdf', NULL, '2026-10-06', '2026-10-02 15:00:00', 'person_theo', '2026-10-02 15:00:00'),
  ('version_patient_brochure_1', 'asset_patient_brochure', 1, 'patient-brochure.pdf', 'pdf', 4, 'assets/asset_patient_brochure/v1.pdf', NULL, '2026-10-14', '2026-10-12 15:30:00', 'person_iris', '2026-10-12 15:30:00');

-- Dana Price is a reviewer on three assets, so she has three rows and three links.
INSERT INTO asset_reviewers (id, asset_id, kind, person_id, name, email, token, added_at, removed_at) VALUES
  ('reviewer_menu_rafael', 'asset_menu_board', 'internal', 'person_rafael', NULL, NULL, NULL, '2026-10-08 16:00:00', NULL),
  ('reviewer_menu_dana', 'asset_menu_board', 'external', NULL, 'Dana Price', 'dana@aldercoffee.example', 'dana-menuboard-seedlink-000000000001', '2026-10-08 16:00:00', NULL),
  ('reviewer_header_dana', 'asset_email_header', 'external', NULL, 'Dana Price', 'dana@aldercoffee.example', 'dana-emailheader-seedlink-0000000002', '2026-10-09 17:00:00', NULL),
  ('reviewer_header_leo', 'asset_email_header', 'external', NULL, 'Leo Park', 'leo@aldercoffee.example', 'leo-emailheader-seedlink-00000000003', '2026-10-09 17:00:00', NULL),
  ('reviewer_loyalty_rafael', 'asset_loyalty_card', 'internal', 'person_rafael', NULL, NULL, NULL, '2026-10-02 15:00:00', NULL),
  ('reviewer_loyalty_dana', 'asset_loyalty_card', 'external', NULL, 'Dana Price', 'dana@aldercoffee.example', 'dana-loyaltycard-seedlink-0000000004', '2026-10-02 15:00:00', NULL),
  ('reviewer_brochure_maya', 'asset_patient_brochure', 'internal', 'person_maya', NULL, NULL, NULL, '2026-10-12 15:30:00', NULL),
  ('reviewer_brochure_ana', 'asset_patient_brochure', 'external', NULL, 'Ana Brooks', 'ana@brightsidedental.example', 'ana-brochure-seedlink-00000000000005', '2026-10-12 15:30:00', NULL),
  ('reviewer_banner_ana', 'asset_trade_show_banner', 'external', NULL, 'Ana Brooks', 'ana@brightsidedental.example', 'ana-banner-seedlink-0000000000000006', '2026-10-14 22:00:00', NULL);

-- Dana and Leo were sent the due-tomorrow reminder for the email header on Tue Oct 13 at 09:00 Denver time.
INSERT INTO decisions (id, version_id, reviewer_id, value, decided_at, reminded_due_soon_at, reminded_overdue_at) VALUES
  ('decision_menu_1_rafael', 'version_menu_board_1', 'reviewer_menu_rafael', 'approved', '2026-10-08 21:20:00', NULL, NULL),
  ('decision_menu_1_dana', 'version_menu_board_1', 'reviewer_menu_dana', 'changes_requested', '2026-10-09 17:05:00', NULL, NULL),
  ('decision_menu_2_rafael', 'version_menu_board_2', 'reviewer_menu_rafael', 'approved', '2026-10-14 15:40:00', NULL, NULL),
  ('decision_menu_2_dana', 'version_menu_board_2', 'reviewer_menu_dana', 'pending', NULL, NULL, NULL),
  ('decision_header_1_dana', 'version_email_header_1', 'reviewer_header_dana', 'pending', NULL, '2026-10-13 15:00:00', NULL),
  ('decision_header_1_leo', 'version_email_header_1', 'reviewer_header_leo', 'pending', NULL, '2026-10-13 15:00:00', NULL),
  ('decision_loyalty_1_rafael', 'version_loyalty_card_1', 'reviewer_loyalty_rafael', 'approved', '2026-10-02 21:00:00', NULL, NULL),
  ('decision_loyalty_1_dana', 'version_loyalty_card_1', 'reviewer_loyalty_dana', 'approved', '2026-10-05 14:30:00', NULL, NULL),
  ('decision_brochure_1_maya', 'version_patient_brochure_1', 'reviewer_brochure_maya', 'approved', '2026-10-12 22:00:00', NULL, NULL),
  ('decision_brochure_1_ana', 'version_patient_brochure_1', 'reviewer_brochure_ana', 'changes_requested', '2026-10-12 23:30:00', NULL, NULL);

INSERT INTO comments (id, version_id, visibility, number, author_person_id, author_reviewer_id, body, pin_x, pin_y, page, resolved_at, resolved_by, created_at) VALUES
  ('comment_menu_1_1', 'version_menu_board_1', 'shared', 1, NULL, 'reviewer_menu_dana', 'The oat milk price is $0.75 now, not $0.50.', 62, 40, NULL, '2026-10-13 20:00:00', 'person_theo', '2026-10-09 17:00:00'),
  ('comment_menu_1_2', 'version_menu_board_1', 'shared', 2, NULL, 'reviewer_menu_dana', 'Can the logo be a little bigger?', 20, 85, NULL, NULL, NULL, '2026-10-09 17:02:00'),
  ('comment_menu_1_3', 'version_menu_board_1', 'shared', 3, NULL, 'reviewer_menu_dana', 'Two fixes, see #1 and #2.', NULL, NULL, NULL, '2026-10-13 20:00:00', 'person_theo', '2026-10-09 17:05:00'),
  ('comment_menu_1_note', 'version_menu_board_1', 'internal', NULL, 'person_theo', NULL, 'Logo size is set by their brand guide. Ask Rafael before changing it.', NULL, NULL, NULL, NULL, NULL, '2026-10-09 19:30:00'),
  ('comment_brochure_1_1', 'version_patient_brochure_1', 'shared', 1, NULL, 'reviewer_brochure_ana', 'Our phone number is now 555-0142.', NULL, NULL, 2, NULL, NULL, '2026-10-12 20:10:00'),
  ('comment_brochure_1_2', 'version_patient_brochure_1', 'shared', 2, NULL, 'reviewer_brochure_ana', 'Please update the phone number on page 2.', NULL, NULL, NULL, NULL, NULL, '2026-10-12 23:30:00');
