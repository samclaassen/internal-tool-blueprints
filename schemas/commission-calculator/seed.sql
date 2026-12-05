-- Seed data for the Commission Calculator schema, from section 13 of the blueprint. Load after commission-calculator.sql.
-- Placeholders, because section 13 does not give them: sign-in emails (name@example.com), approval and creation
-- times (12:00 UTC on the date given), deals created by Ana Lima on their close date, and the SPIF dated 1 Oct.

INSERT INTO plans (id, name) VALUES
  ('plan-ae', 'AE Standard'),
  ('plan-am', 'Account Manager');

INSERT INTO plan_tiers (plan_id, tier, from_pct, rate_bps) VALUES
  ('plan-ae', 1, 0, 500),
  ('plan-ae', 2, 50, 1000),
  ('plan-ae', 3, 100, 1500),
  ('plan-am', 1, 0, 400),
  ('plan-am', 2, 100, 600);

INSERT INTO people (id, name, email, title, role, plan_id, quota_cents, active) VALUES
  ('p-ana', 'Ana Lima', 'ana.lima@example.com', 'Finance lead', 'finance', NULL, NULL, TRUE),
  ('p-dana', 'Dana Ruiz', 'dana.ruiz@example.com', 'Head of Ops', 'finance', NULL, NULL, TRUE),
  ('p-cy', 'Cy Ward', 'cy.ward@example.com', 'Senior Account Executive', 'rep', 'plan-ae', 6000000, TRUE),
  ('p-rosa', 'Rosa Diaz', 'rosa.diaz@example.com', 'Account Executive', 'rep', 'plan-ae', 5000000, TRUE),
  ('p-tom', 'Tom Reed', 'tom.reed@example.com', 'Account Executive', 'rep', 'plan-ae', 4000000, TRUE),
  ('p-lena', 'Lena Fox', 'lena.fox@example.com', 'Account Manager', 'rep', 'plan-am', 8000000, TRUE);

-- Snapshots are produced by the app itself when a period is approved, so they are NULL here.
INSERT INTO periods (id, status, approved_by, approved_at, snapshot) VALUES
  ('2026-08', 'approved', 'p-ana', '2026-09-03 12:00:00', NULL),
  ('2026-09', 'approved', 'p-ana', '2026-10-02 12:00:00', NULL),
  ('2026-10', 'open', NULL, NULL, NULL);

INSERT INTO deals (id, number, name, amount_cents, close_date, period_id, owner_id, split_rep_id, split_pct, status, cancel_reason, cancelled_at, created_by, created_at) VALUES
  ('deal-1001', 1001, 'Acme new logo', 3200000, '2026-08-06', '2026-08', 'p-cy', NULL, NULL, 'closed', NULL, NULL, 'p-ana', '2026-08-06 12:00:00'),
  ('deal-1002', 1002, 'Harbor new logo', 1850000, '2026-08-14', '2026-08', 'p-rosa', NULL, NULL, 'cancelled', 'Customer cancelled within the 60-day out clause', '2026-10-03 12:00:00', 'p-ana', '2026-08-14 12:00:00'),
  ('deal-1003', 1003, 'Olsen & Co upsell', 2200000, '2026-08-20', '2026-08', 'p-tom', NULL, NULL, 'closed', NULL, NULL, 'p-ana', '2026-08-20 12:00:00'),
  ('deal-1004', 1004, 'Bluebird renewal', 6400000, '2026-08-27', '2026-08', 'p-lena', NULL, NULL, 'closed', NULL, NULL, 'p-ana', '2026-08-27 12:00:00'),
  ('deal-1005', 1005, 'Ridgeway new logo', 4000000, '2026-08-28', '2026-08', 'p-cy', 'p-rosa', 30, 'closed', NULL, NULL, 'p-ana', '2026-08-28 12:00:00'),
  ('deal-1006', 1006, 'Pine Labs new logo', 2700000, '2026-09-03', '2026-09', 'p-rosa', NULL, NULL, 'closed', NULL, NULL, 'p-ana', '2026-09-03 12:00:00'),
  ('deal-1007', 1007, 'Kestrel new logo', 2161245, '2026-09-10', '2026-09', 'p-rosa', NULL, NULL, 'closed', NULL, NULL, 'p-ana', '2026-09-10 12:00:00'),
  ('deal-1008', 1008, 'Bluebird upsell', 4500000, '2026-09-15', '2026-09', 'p-cy', NULL, NULL, 'closed', NULL, NULL, 'p-ana', '2026-09-15 12:00:00'),
  ('deal-1009', 1009, 'Acme renewal', 8800000, '2026-09-18', '2026-09', 'p-lena', NULL, NULL, 'closed', NULL, NULL, 'p-ana', '2026-09-18 12:00:00'),
  ('deal-1010', 1010, 'Olsen & Co renewal', 1900000, '2026-09-24', '2026-09', 'p-tom', NULL, NULL, 'closed', NULL, NULL, 'p-ana', '2026-09-24 12:00:00'),
  ('deal-1011', 1011, 'Northwind add-on', 2650000, '2026-09-29', '2026-09', 'p-tom', 'p-cy', 40, 'closed', NULL, NULL, 'p-ana', '2026-09-29 12:00:00'),
  ('deal-1012', 1012, 'Northwind renewal', 4800000, '2026-10-01', '2026-10', 'p-lena', NULL, NULL, 'closed', NULL, NULL, 'p-ana', '2026-10-01 12:00:00'),
  ('deal-1013', 1013, 'Acme upsell', 3180000, '2026-10-05', '2026-10', 'p-tom', NULL, NULL, 'closed', NULL, NULL, 'p-ana', '2026-10-05 12:00:00'),
  ('deal-1014', 1014, 'Bluebird new logo', 7250000, '2026-10-08', '2026-10', 'p-cy', 'p-rosa', 20, 'closed', NULL, NULL, 'p-ana', '2026-10-08 12:00:00'),
  ('deal-1015', 1015, 'Ridgeway upsell', 1240000, '2026-10-09', '2026-10', 'p-rosa', NULL, NULL, 'closed', NULL, NULL, 'p-ana', '2026-10-09 12:00:00');

-- The Harbor clawback is minus exactly what #1002 paid Rosa in August: $18,500 at 5% = $925 (R10).
INSERT INTO adjustments (id, period_id, rep_id, kind, amount_cents, reason, deal_id, source_period_id, created_by, created_at) VALUES
  ('adj-1', '2026-10', 'p-rosa', 'clawback', -92500, 'Customer cancelled within the 60-day out clause', 'deal-1002', '2026-08', 'p-ana', '2026-10-03 12:00:00'),
  ('adj-2', '2026-10', 'p-tom', 'manual', 30000, 'Q4 kickoff SPIF: first multi-year deal of the quarter', NULL, NULL, 'p-dana', '2026-10-01 12:00:00');
