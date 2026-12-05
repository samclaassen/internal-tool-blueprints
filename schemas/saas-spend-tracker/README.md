# SaaS management system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/saas-spend-tracker . Free to copy and adapt (MIT). -->

Six tables, with tools carrying the design: one row per subscription with its cycle price for the whole subscription, billing cycle, renewal date, notice days, seats and status. Annualized cost, unused seat cost, notice deadline and reminder date are computed, never stored, and a unique dedupe key on notifications makes the daily reminder job safe to run twice.

- 6 tables, 8 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 27 seed rows from the blueprint
- The blueprint's test build passed 31 of 31 acceptance checks

Files: [schema.sql](schema.sql) (6 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/saas-spend-tracker

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  people {
    TEXT id PK
  }
  departments {
    TEXT id PK
  }
  tools {
    TEXT id PK
    TEXT owner_id FK
    TEXT department_id FK
  }
  history_events {
    TEXT id PK
    TEXT tool_id FK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT recipient_id FK
    TEXT tool_id FK
    TEXT dedupe_key UK
  }
  settings {
    INTEGER id PK
  }
  people ||--o{ tools : "owner_id"
  departments ||--o{ tools : "department_id"
  tools ||--o{ history_events : "tool_id"
  people |o--o{ history_events : "actor_id"
  people ||--o{ notifications : "recipient_id"
  tools |o--o{ notifications : "tool_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | A team member, who may own tools and may be a finance admin. |
| `departments` | Department | The budget that pays for a tool. |
| `tools` | Tool | One paid subscription or contract, with its price per billing cycle, renewal date, notice period, seats and status. |
| `history_events` | HistoryEvent | One append-only change to a tool, by a person, a CSV import or the daily job. |
| `notifications` | Notification | One renewal reminder or owner notice in the outbox, with its dedupe key and send status. |
| `settings` | Settings | The single row with the currency, time zone and development clock offset. |

## Load it

```sh
# SQLite
sqlite3 saas_spend_tracker.db < schema.sql && sqlite3 saas_spend_tracker.db < seed.sql
# PostgreSQL
createdb saas_spend_tracker && psql -v ON_ERROR_STOP=1 -d saas_spend_tracker -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **The price is per billing cycle for the whole subscription.** tools.cycle_price_cents is the total charged each cycle, never a per-seat price (section 5, R1). Annualized cost is the cycle price times 12, 4 or 1, so a $1,000-a-month plan with 100 seats is $12,000 a year. Storing a per-seat price invites multiplying by seats and reporting $1,200,000.
- **Money and dates that follow from the row are never stored.** Annualized cost, unused seat cost, the notice deadline (renews_on minus notice_days) and the reminder date are computed in one shared module (section 5), so a changed price or notice period can never leave a stale total. Date arithmetic differs between SQLite and PostgreSQL, so the deadline belongs in the app, not in a portable query.
- **Names are unique among current tools only.** R13 makes names unique ignoring case among active and cancelling tools, and lets a cancelled tool's name be reused. A partial unique index on LOWER(name) WHERE status IN ('active', 'cancelling') enforces exactly that; restoring a cancelled tool while a current one has its name fails on the same index.
- **Status, reason and end date must agree.** CHECK constraints require a reason for cancelling and cancelled tools (R19), an ended_on exactly when the tool is cancelled (section 8), and seats_used no higher than seats_purchased (R14). Tools are never deleted; a mistake is marked cancelled with that reason, so the history stays complete.
- **A unique dedupe key makes reminders idempotent.** notifications.dedupe_key is reminder:{tool_id}:{renews_on}:{notice_deadline}:{recipient_id} and is UNIQUE (R7). Two overlapping job runs cannot queue the same reminder; the second insert fails and is treated as already queued. A new renewal date, notice period or owner makes a new key, so the next reminder is queued when it is due.
- **Late notice lives in the history event's changes.** Our build test found that cancelling after the notice deadline was supposed to record late_notice, but the history model had no place for it. Section 5 now puts "late_notice": true in the changes JSON of that status_changed event, which history_events.changes holds as text.
- **Every edit carries a version.** tools.version starts at 1 and goes up on every change (R18). A save sends the version the form was opened with, and the update is refused when the row has moved on, so a person and the daily job can't overwrite each other's changes.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [SaaS Spend Tracker blueprint](https://personalsoftwarefactory.com/blueprints/saas-spend-tracker), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/saas-spend-tracker.md](../../blueprints/saas-spend-tracker.md).
