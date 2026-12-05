-- Seed data for the Maintenance Requests schema, from section 14 of the blueprint. Load after maintenance-requests.sql.
-- Today is Thursday 2026-10-15 (America/Chicago). The spec gives dates only, so times are 12:00 UTC (07:00 in Chicago).
-- qr_code and status_token values are readable placeholders; the app generates random ones.

INSERT INTO settings (id, org_name, time_zone, due_days_high, due_days_medium, due_days_low, pm_lead_days) VALUES
  (1, 'Juniper Kitchens', 'America/Chicago', 0, 3, 7, 7);

INSERT INTO people (id, name, email, role, active) VALUES
  ('person_nora', 'Nora Diaz', 'nora@juniperkitchens.example', 'admin', TRUE),
  ('person_raj', 'Raj Patel', 'raj@juniperkitchens.example', 'technician', TRUE),
  ('person_mia', 'Mia Chen', 'mia@juniperkitchens.example', 'technician', TRUE);

INSERT INTO locations (id, name, address) VALUES
  ('loc_downtown', 'Downtown', '210 Main St'),
  ('loc_eastside', 'Eastside', '45 East Ave');

INSERT INTO assets (id, location_id, name, category, make_model, serial_number, qr_code, active) VALUES
  ('asset_walk_in_cooler', 'loc_downtown', 'Walk-in cooler', NULL, NULL, NULL, 'qr-placeholder-walk-in-cooler', TRUE),
  ('asset_ice_machine', 'loc_downtown', 'Ice machine', NULL, NULL, NULL, 'qr-placeholder-ice-machine', TRUE),
  ('asset_rooftop_hvac', 'loc_downtown', 'Rooftop HVAC unit', NULL, NULL, NULL, 'qr-placeholder-rooftop-hvac', TRUE),
  ('asset_dish_machine', 'loc_eastside', 'Dish machine', NULL, NULL, NULL, 'qr-placeholder-dish-machine', TRUE),
  ('asset_hood_exhaust', 'loc_eastside', 'Hood and exhaust', NULL, NULL, NULL, 'qr-placeholder-hood-exhaust', TRUE);

INSERT INTO checklist_templates (id, name) VALUES
  ('tpl_walk_in', 'Walk-in cooler check'),
  ('tpl_ice', 'Ice machine cleaning');

INSERT INTO checklist_template_items (template_id, position, label, kind, unit, min, max) VALUES
  ('tpl_walk_in', 1, 'Temperature', 'number', '°F', 33, 40),
  ('tpl_walk_in', 2, 'Door seal intact', 'pass_fail', NULL, NULL, NULL),
  ('tpl_walk_in', 3, 'Evaporator coils clean', 'check', NULL, NULL, NULL),
  ('tpl_ice', 1, 'Drain and sanitize', 'check', NULL, NULL, NULL),
  ('tpl_ice', 2, 'Replace water filter', 'check', NULL, NULL, NULL),
  ('tpl_ice', 3, 'Test ice quality', 'pass_fail', NULL, NULL, NULL);

-- The weekly walk-in check is paused. Its last work order was due Sep 24, so the fixed rule moves next_due_on to Oct 1.
INSERT INTO schedules (id, title, asset_id, location_id, checklist_template_id, every_n, every_unit, mode, next_due_on, assignee_id, priority, active) VALUES
  ('sched_hvac_filters', 'Change HVAC filters', 'asset_rooftop_hvac', 'loc_downtown', NULL, 3, 'months', 'fixed', '2026-10-10', 'person_raj', 'medium', TRUE),
  ('sched_clean_ice', 'Clean ice machine', 'asset_ice_machine', 'loc_downtown', 'tpl_ice', 1, 'months', 'after_completion', '2026-10-20', 'person_mia', 'low', TRUE),
  ('sched_hood', 'Hood inspection', 'asset_hood_exhaust', 'loc_eastside', NULL, 6, 'months', 'fixed', '2027-01-15', 'person_raj', 'medium', TRUE),
  ('sched_weekly_walk_in', 'Weekly walk-in check', 'asset_walk_in_cooler', 'loc_downtown', 'tpl_walk_in', 1, 'weeks', 'fixed', '2026-10-01', 'person_mia', 'medium', FALSE);

INSERT INTO requests (id, number, location_id, asset_id, title, description, requester_name, requester_email, status_token, status, decline_reason, work_order_id, created_at) VALUES
  ('req_0030', 'REQ-0030', 'loc_downtown', 'asset_walk_in_cooler', 'Walk-in cooler warm', NULL, 'Tara Lane', 'tara@juniperkitchens.example', 'status-placeholder-0030', 'converted', NULL, 'wo_0101', '2026-10-15 12:00:00'),
  ('req_0031', 'REQ-0031', 'loc_eastside', NULL, 'Mop sink drains slowly', NULL, 'Leo Park', 'leo@example.com', 'status-placeholder-0031', 'new', NULL, NULL, '2026-10-14 12:00:00');

INSERT INTO work_orders (id, number, title, description, location_id, asset_id, priority, assignee_id, due_on, status, hold_reason, completion_note, completed_at, request_id, schedule_id, created_by, created_at) VALUES
  ('wo_0094', 'WO-0094', 'Weekly walk-in check', NULL, 'loc_downtown', 'asset_walk_in_cooler', 'medium', 'person_mia', '2026-09-03', 'done', NULL, NULL, '2026-09-03 12:00:00', NULL, 'sched_weekly_walk_in', NULL, '2026-08-27 12:00:00'),
  ('wo_0095', 'WO-0095', 'Weekly walk-in check', NULL, 'loc_downtown', 'asset_walk_in_cooler', 'medium', 'person_mia', '2026-09-10', 'done', NULL, NULL, '2026-09-10 12:00:00', NULL, 'sched_weekly_walk_in', NULL, '2026-09-03 12:00:00'),
  ('wo_0096', 'WO-0096', 'Weekly walk-in check', NULL, 'loc_downtown', 'asset_walk_in_cooler', 'medium', 'person_mia', '2026-09-17', 'done', NULL, NULL, '2026-09-17 12:00:00', NULL, 'sched_weekly_walk_in', NULL, '2026-09-10 12:00:00'),
  ('wo_0097', 'WO-0097', 'Clean ice machine', NULL, 'loc_downtown', 'asset_ice_machine', 'low', 'person_mia', '2026-09-20', 'done', NULL, NULL, '2026-09-20 12:00:00', NULL, 'sched_clean_ice', NULL, '2026-09-13 12:00:00'),
  ('wo_0098', 'WO-0098', 'Weekly walk-in check', NULL, 'loc_downtown', 'asset_walk_in_cooler', 'medium', 'person_mia', '2026-09-24', 'done', NULL, NULL, '2026-09-26 12:00:00', NULL, 'sched_weekly_walk_in', NULL, '2026-09-17 12:00:00'),
  ('wo_0099', 'WO-0099', 'Change HVAC filters', NULL, 'loc_downtown', 'asset_rooftop_hvac', 'medium', 'person_raj', '2026-10-10', 'open', NULL, NULL, NULL, NULL, 'sched_hvac_filters', NULL, '2026-10-03 12:00:00'),
  ('wo_0100', 'WO-0100', 'Clean ice machine', NULL, 'loc_downtown', 'asset_ice_machine', 'low', 'person_mia', '2026-10-20', 'open', NULL, NULL, NULL, NULL, 'sched_clean_ice', NULL, '2026-10-13 12:00:00'),
  ('wo_0101', 'WO-0101', 'Walk-in cooler warm', NULL, 'loc_downtown', 'asset_walk_in_cooler', 'high', 'person_raj', '2026-10-15', 'in_progress', NULL, NULL, NULL, 'req_0030', NULL, NULL, '2026-10-15 12:00:00'),
  ('wo_0102', 'WO-0102', 'Weekly walk-in check', NULL, 'loc_downtown', 'asset_walk_in_cooler', 'medium', 'person_mia', '2026-10-15', 'open', NULL, NULL, NULL, NULL, NULL, 'person_nora', '2026-10-12 12:00:00'),
  ('wo_0103', 'WO-0103', 'Replace dish machine curtain', NULL, 'loc_eastside', 'asset_dish_machine', 'low', 'person_mia', '2026-10-22', 'on_hold', 'waiting for part', NULL, NULL, NULL, NULL, NULL, '2026-10-09 12:00:00'),
  ('wo_0104', 'WO-0104', 'Fix back door latch', NULL, 'loc_eastside', NULL, 'medium', 'person_raj', '2026-10-12', 'done', NULL, NULL, '2026-10-13 12:00:00', NULL, NULL, NULL, '2026-10-09 12:00:00');

INSERT INTO checklist_items (work_order_id, position, label, kind, unit, min, max, value, done, flagged, na_reason) VALUES
  ('wo_0100', 1, 'Drain and sanitize', 'check', NULL, NULL, NULL, NULL, FALSE, FALSE, NULL),
  ('wo_0100', 2, 'Replace water filter', 'check', NULL, NULL, NULL, NULL, FALSE, FALSE, NULL),
  ('wo_0100', 3, 'Test ice quality', 'pass_fail', NULL, NULL, NULL, NULL, FALSE, FALSE, NULL),
  ('wo_0102', 1, 'Temperature', 'number', '°F', 33, 40, NULL, FALSE, FALSE, NULL),
  ('wo_0102', 2, 'Door seal intact', 'pass_fail', NULL, NULL, NULL, NULL, FALSE, FALSE, NULL),
  ('wo_0102', 3, 'Evaporator coils clean', 'check', NULL, NULL, NULL, NULL, FALSE, FALSE, NULL),
  ('wo_0103', 1, 'Check door seal', 'check', NULL, NULL, NULL, NULL, FALSE, FALSE, NULL);

INSERT INTO time_entries (id, work_order_id, person_id, minutes, note) VALUES
  ('time_0104_1', 'wo_0104', 'person_raj', 50, NULL);

INSERT INTO parts_used (id, work_order_id, name, quantity, unit_cost_cents) VALUES
  ('part_0104_1', 'wo_0104', 'Latch kit', 1, 2400);
