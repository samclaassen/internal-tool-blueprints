# Maintenance work order system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/maintenance-requests . Free to copy and adapt (MIT). -->

Seventeen tables. work_orders carries the design: a status with CHECKs for the hold reason and completion time, a unique link back to the request it came from, and a partial unique index that lets a preventive schedule have only one work order that is not done. Requests and work orders reference each other, so the foreign key sits on work_orders.request_id and requests.work_order_id is a plain column that also records duplicates. Checklists are copied onto each work order as rows, so a reading, its flag and a not-applicable reason belong to that job and not to the template.

- 17 tables, 8 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-05
- 45 seed rows from the blueprint
- The blueprint's test build passed 17 of 17 acceptance checks

Files: [schema.sql](schema.sql) (17 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/maintenance-requests

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  settings {
    INTEGER id PK
  }
  people {
    TEXT id PK
    TEXT email UK
  }
  locations {
    TEXT id PK
  }
  assets {
    TEXT id PK
    TEXT location_id FK
    TEXT qr_code UK
  }
  checklist_templates {
    TEXT id PK
  }
  checklist_template_items {
    TEXT template_id PK, FK
    INTEGER position PK
  }
  schedules {
    TEXT id PK
    TEXT asset_id FK
    TEXT location_id FK
    TEXT checklist_template_id FK
    TEXT assignee_id FK
  }
  requests {
    TEXT id PK
    TEXT number UK
    TEXT location_id FK
    TEXT asset_id FK
    TEXT status_token UK
  }
  request_photos {
    TEXT request_id PK, FK
    INTEGER position PK
    TEXT file_name UK
  }
  work_orders {
    TEXT id PK
    TEXT number UK
    TEXT location_id FK
    TEXT asset_id FK
    TEXT assignee_id FK
    TEXT request_id FK, UK
    TEXT schedule_id FK
    TEXT created_by FK
  }
  checklist_items {
    TEXT work_order_id PK, FK
    INTEGER position PK
  }
  time_entries {
    TEXT id PK
    TEXT work_order_id FK
    TEXT person_id FK
  }
  parts_used {
    TEXT id PK
    TEXT work_order_id FK
  }
  comments {
    TEXT id PK
    TEXT work_order_id FK
    TEXT author_id FK
  }
  comment_photos {
    TEXT comment_id PK, FK
    INTEGER position PK
    TEXT file_name UK
  }
  events {
    TEXT id PK
  }
  notifications {
    TEXT id PK
  }
  locations ||--o{ assets : "location_id"
  checklist_templates ||--o{ checklist_template_items : "template_id"
  assets |o--o{ schedules : "asset_id"
  locations ||--o{ schedules : "location_id"
  checklist_templates |o--o{ schedules : "checklist_template_id"
  people |o--o{ schedules : "assignee_id"
  locations ||--o{ requests : "location_id"
  assets |o--o{ requests : "asset_id"
  requests ||--o{ request_photos : "request_id"
  locations ||--o{ work_orders : "location_id"
  assets |o--o{ work_orders : "asset_id"
  people |o--o{ work_orders : "assignee_id"
  requests |o--o| work_orders : "request_id"
  schedules |o--o{ work_orders : "schedule_id"
  people |o--o{ work_orders : "created_by"
  work_orders ||--o{ checklist_items : "work_order_id"
  work_orders ||--o{ time_entries : "work_order_id"
  people ||--o{ time_entries : "person_id"
  work_orders ||--o{ parts_used : "work_order_id"
  work_orders ||--o{ comments : "work_order_id"
  people ||--o{ comments : "author_id"
  comments ||--o{ comment_photos : "comment_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The one row of organization settings: name, time zone, due days per priority and the preventive lead time. |
| `people` | Person | An admin or technician with an account; requesters are not people. |
| `locations` | Location | A building or site whose id is used in the public request form address. |
| `assets` | Asset | A piece of equipment at a location, with a unique QR code token. |
| `checklist_templates` | ChecklistTemplate | A named checklist that schedules and work orders copy items from. |
| `checklist_template_items` | child table of ChecklistTemplate | One item of a template, in order, with its kind and, for number items, unit and range. |
| `schedules` | Schedule | A preventive maintenance schedule with its interval, mode and next due date. |
| `requests` | Request | A problem reported through the public form, with its requester and triage outcome. |
| `request_photos` | child table of Request | One photo on a request, stored under a random file name, at most five per request. |
| `work_orders` | WorkOrder | A job to do, with priority, assignee, due date and status. |
| `checklist_items` | ChecklistItem | One checklist item on one work order, with its reading, done mark, flag and not-applicable reason. |
| `time_entries` | TimeEntry | Whole minutes one person spent on one work order. |
| `parts_used` | PartUsed | A part used on a work order, with quantity and unit cost in cents. |
| `comments` | Comment | A comment on a work order, public only when the author chose to show it to the requester. |
| `comment_photos` | child table of Comment | One photo on a comment, stored under a random file name, at most five per comment. |
| `events` | Event | An append-only record of one change. |
| `notifications` | Notification | One email in the outbox, with its delivery status. |

## Load it

```sh
# SQLite
sqlite3 maintenance_requests.db < schema.sql && sqlite3 maintenance_requests.db < seed.sql
# PostgreSQL
createdb maintenance_requests && psql -v ON_ERROR_STOP=1 -d maintenance_requests -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Request and work order point at each other, with one foreign key.** A request records the work order it became (section 5), and a work order records the request it was converted from, which is a cycle. The foreign key is on work_orders.request_id, which is also unique because a request converts once; requests.work_order_id is a plain column. The build test found that a request linked to an existing work order as a duplicate had no status; it becomes converted with that work order, so several requests can share one work_order_id while only one is the work order's request_id. Two CHECKs make status converted exactly when work_order_id is set and declined exactly when decline_reason is set.
- **A schedule has at most one work order that is not done.** Section 7 says a schedule never has two open work orders, so a partial unique index on work_orders.schedule_id covers rows WHERE status <> 'done'. The build test found section 7 could be read as moving next_due_on when the work order is created; next_due_on now stays until the work order due on it is completed, so it is a plain date the daily job updates, and the Next due flag is computed from it rather than stored.
- **Checklists are copied onto the work order.** ChecklistItem is per work order (section 5), so each work order gets its own rows with the label, kind, unit and range copied from the template, plus value, done, flagged and na_reason. Editing a template then never changes a reading already taken. The build test found nothing said whether a Fail on a pass/fail item is flagged; it is recorded but not flagged, so a CHECK allows flagged only on number items.
- **Comments are private unless marked public.** The build test found status pages showed public comments but Comment had no public field. comments.public is a BOOLEAN that defaults to FALSE and is set by Show to the requester; the status page query filters on it, so an internal note never reaches a requester by default.
- **Photos are child rows with a position from 1 to 5.** Requests and comments take up to 5 photos (section 13), so each photo is a row with a position CHECKed between 1 and 5 and part of the primary key, which caps the count in the database. The build test found photos had no allowed types or access rule; only images are accepted and each is stored under a random name, which is the unique file_name column. The image type and the 10 MB limit are checked by the app.
- **Done needs a completion time; the note is checked by the action.** A CHECK requires completed_at whenever status is done, and hold_reason whenever status is on_hold. The Complete action also requires a completion note and a finished checklist (section 6), but that stays an app rule: the seeded past work orders are done without a note in the spec, and the checklist rule spans rows.
- **serial is stored as serial_number.** The spec names the asset field serial, but SERIAL is a PostgreSQL column type keyword and a common source of confusion in portable SQL, so the column is serial_number with a comment naming the spec field. Every other column keeps the spec's name, including at, min, max and public, which both engines accept as column names.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Maintenance Requests blueprint](https://personalsoftwarefactory.com/blueprints/maintenance-requests), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/maintenance-requests.md](../../blueprints/maintenance-requests.md).
