# IT asset management database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/equipment-tracker . Free to copy and adapt (MIT). -->

Nine tables. items carries the design: a permanent tag, a status, and a holder that is set exactly when the status is assigned, enforced by a CHECK. Every period an item is held is a row in assignments, with a partial unique index allowing one open assignment per item, so the history of who had what is never overwritten. Serial numbers are unique only among items that are not retired, ignoring case, through a partial expression index.

- 9 tables, 7 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 42 seed rows from the blueprint
- The blueprint's test build passed 21 of 21 acceptance checks

Files: [schema.sql](schema.sql) (9 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/equipment-tracker

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  people {
    TEXT id PK
    TEXT email UK
  }
  settings {
    INTEGER id PK
  }
  item_types {
    TEXT id PK
  }
  items {
    TEXT id PK
    TEXT tag UK
    TEXT type_id FK
    TEXT holder_id FK
  }
  assignments {
    TEXT id PK
    TEXT item_id FK
    TEXT person_id FK
    TEXT checked_out_by FK
    TEXT checked_in_by FK
  }
  asset_checks {
    TEXT id PK
    TEXT started_by FK
  }
  check_responses {
    TEXT id PK
    TEXT check_id FK
    TEXT person_id FK
    TEXT item_id FK
  }
  events {
    TEXT id PK
    TEXT item_id FK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT item_id FK
  }
  item_types ||--o{ items : "type_id"
  people |o--o{ items : "holder_id"
  items ||--o{ assignments : "item_id"
  people ||--o{ assignments : "person_id"
  people ||--o{ assignments : "checked_out_by"
  people |o--o{ assignments : "checked_in_by"
  people ||--o{ asset_checks : "started_by"
  asset_checks ||--o{ check_responses : "check_id"
  people ||--o{ check_responses : "person_id"
  items ||--o{ check_responses : "item_id"
  items |o--o{ events : "item_id"
  people |o--o{ events : "actor_id"
  people |o--o{ notifications : "person_id"
  items |o--o{ notifications : "item_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | A person who can sign in and hold items, with an IT admin flag. |
| `settings` | Settings | The one row with the company name, IT email, time zone, warranty notice days and tag numbering. |
| `item_types` | ItemType | A kind of item such as Laptop or Monitor; never deleted, only made inactive. |
| `items` | Item | A tagged piece of equipment with its cost, warranty end, status and current holder. |
| `assignments` | Assignment | One period an item was held by one person, with who checked it out and in and the condition. |
| `asset_checks` | AssetCheck | A round of asking holders to confirm the items they have. |
| `check_responses` | CheckResponse | One item to confirm in a check, with the holder's answer and note. |
| `events` | Event | One append-only entry in an item's history, or a check's start or close. |
| `notifications` | Notification | One email in the outbox with its status and last error. |

## Load it

```sh
# SQLite
sqlite3 equipment_tracker.db < schema.sql && sqlite3 equipment_tracker.db < seed.sql
# PostgreSQL
createdb equipment_tracker && psql -v ON_ERROR_STOP=1 -d equipment_tracker -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Holder is set exactly when the item is assigned.** R2 says an item has a holder exactly when its status is assigned, so a CHECK ties holder_id to status in both directions. Without it, an item in repair could keep a stale holder and still count toward that person's value in R9, or block their deactivation under R3.
- **Assignments are history rows, one open per item.** Each period an item is held is its own row, closed with checked_in_at, checked_in_by and condition_in; a transfer is a check-in plus a check-out, so both show in the history (section 6). A partial unique index on item_id WHERE checked_in_at IS NULL allows at most one open assignment per item, as section 5 requires. The build test found that sending to repair from assigned didn't say what it records; the repair note is now the closed assignment's condition_in.
- **Serials are unique only among items not retired.** R4 frees a serial when its item is retired, but a lost item keeps it. The build test found the spec didn't say whether serials compare ignoring case or what a lost item does; they compare trimmed and ignoring case, so the unique index is on lower(trim(serial_number)) WHERE status <> 'retired'.
- **Warranty state is computed, not stored.** items stores only warranty_end; Expired, Ending soon and Covered (R7) depend on today and warranty_notice_days, so a stored state would be wrong the next morning. The build test found the end date itself was unclear: it is Ending soon, and the day after is Expired, which is what the query below uses.
- **Costs are optional integer cents.** cost_cents is NULL when the cost is unknown and otherwise 0 to 10,000,000 (R6's $0 to $100,000). R9 counts unknown costs as $0 and lists them as cost unknown, which COALESCE does in the totals; storing 0 for unknown would hide which items need a cost.
- **One open asset check at a time.** R10 allows only one open check. A unique index on the expression (closed_at IS NULL), limited to rows WHERE closed_at IS NULL, lets the database refuse a second open check while closed checks pile up freely. Each item appears once per check, addressed to the person who held it when the check started.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Equipment Tracker blueprint](https://personalsoftwarefactory.com/blueprints/equipment-tracker), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/equipment-tracker.md](../../blueprints/equipment-tracker.md).
