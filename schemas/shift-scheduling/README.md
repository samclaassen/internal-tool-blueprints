# Employee shift scheduling system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/shift-scheduling . Free to copy and adapt (MIT). -->

Thirteen tables. Shifts carry the design: each is a pair of UTC instants in a week, with an empty person meaning an open shift, while templates and recurring unavailability stay as local "HH:MM" times. Claims, swaps and drops live in one shift_requests table whose CHECK constraints tie the target, the reason and the pending_target status to the request kind, and a partial unique index allows one pending swap or drop per shift.

- 13 tables, 4 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 105 seed rows from the blueprint
- The blueprint's test build passed 20 of 20 acceptance checks

Files: [schema.sql](schema.sql) (13 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/shift-scheduling

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  settings {
    INTEGER id PK
  }
  positions {
    TEXT id PK
  }
  people {
    TEXT id PK
    TEXT email UK
    TEXT calendar_token UK
  }
  person_positions {
    TEXT person_id PK, FK
    TEXT position_id PK, FK
  }
  availability_entries {
    TEXT id PK
    TEXT person_id FK
  }
  time_off_requests {
    TEXT id PK
    TEXT person_id FK
    TEXT decided_by FK
  }
  templates {
    TEXT id PK
    TEXT position_id FK
  }
  template_weekdays {
    TEXT template_id PK, FK
    INTEGER weekday PK
  }
  weeks {
    TEXT id PK
    DATE week_start UK
    TEXT published_by FK
  }
  shifts {
    TEXT id PK
    TEXT week_id FK
    TEXT position_id FK
    TEXT person_id FK
  }
  shift_requests {
    TEXT id PK
    TEXT shift_id FK
    TEXT requested_by FK
    TEXT target_person_id FK
    TEXT decided_by FK
  }
  events {
    TEXT id PK
    TEXT actor_id FK
    TEXT week_id FK
  }
  notifications {
    TEXT id PK
  }
  people ||--o{ person_positions : "person_id"
  positions ||--o{ person_positions : "position_id"
  people ||--o{ availability_entries : "person_id"
  people ||--o{ time_off_requests : "person_id"
  people |o--o{ time_off_requests : "decided_by"
  positions ||--o{ templates : "position_id"
  templates ||--o{ template_weekdays : "template_id"
  people |o--o{ weeks : "published_by"
  weeks ||--o{ shifts : "week_id"
  positions ||--o{ shifts : "position_id"
  people |o--o{ shifts : "person_id"
  shifts ||--o{ shift_requests : "shift_id"
  people ||--o{ shift_requests : "requested_by"
  people |o--o{ shift_requests : "target_person_id"
  people |o--o{ shift_requests : "decided_by"
  people |o--o{ events : "actor_id"
  weeks |o--o{ events : "week_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The single row of location settings: name, time zone and minimum rest between shifts. |
| `positions` | Position | A job a shift needs, such as Barista, Kitchen or Shift lead. |
| `people` | Person | A staff member or manager, with hourly wage, weekly maximum and calendar feed token. |
| `person_positions` | PersonPosition | One position a person holds; only holders can work or claim that position's shifts. |
| `availability_entries` | Availability | A recurring weekly period, on one weekday, when a person is unavailable. |
| `time_off_requests` | TimeOff | A request for a date range off, with its decision. |
| `templates` | Template | A reusable shift pattern with a position and local start and end times. |
| `template_weekdays` | child table of Template | One weekday, 1 (Monday) to 7 (Sunday), that a template applies to. |
| `weeks` | Week | A Monday-to-Sunday schedule week, draft or published. |
| `shifts` | Shift | One shift in a week: position, UTC start and end, and the assigned person or none for an open shift. |
| `shift_requests` | ShiftRequest | A claim on an open shift, or a swap or drop of an assigned one, with its status and decision. |
| `events` | Event | An append-only audit entry for a change, linked to a shift or week where there is one. |
| `notifications` | Notification | An email in the outbox, written before it is sent, with its status. |

## Load it

```sh
# SQLite
sqlite3 shift_scheduling.db < schema.sql && sqlite3 shift_scheduling.db < seed.sql
# PostgreSQL
createdb shift_scheduling && psql -v ON_ERROR_STOP=1 -d shift_scheduling -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Shifts are UTC instants; patterns are local clock times.** Section 5 stores shift starts and ends as UTC timestamps and enters and shows them in the location's time zone, so a daylight-saving night still counts real elapsed hours (R1). Templates and availability are recurring local times, so they are "HH:MM" text with CHECKs for 15-minute steps. The build test found nothing said what changing the time zone does to existing shifts; the spec now says shifts stay at the same UTC instants, so their local times move with it.
- **Template weekdays are a child table.** A template applies to a list of weekdays, at least one (section 5). The build test found Template.weekdays was just "list", with no type. template_weekdays holds one row per weekday number 1 to 7 with a composite primary key, so a day can't repeat; "at least one" spans rows and stays an app rule.
- **Template length is checked in the database.** Templates follow R1: an end at or before the start ends the next day, and the length is 2 to 12 hours. The build test found templates had no rules for names, overnight times, length, weekdays or deleting. A CHECK turns both "HH:MM" values into minutes and requires the wrapped difference to be 120 to 720, so 22:00 to 06:00 passes and 06:00 to 06:30 is refused. Shift length uses real elapsed time across daylight saving, which needs date arithmetic, so it stays in the app.
- **One request table, with columns tied to the kind.** Section 5 gives claims, swaps and drops one ShiftRequest entity: only swaps have a target (someone other than the requester) and the pending_target status, and only drops have a reason, which they require. CHECKs enforce each of these, and a partial unique index on shift_id for pending swaps and drops enforces section 7's "at most one pending swap or drop" while letting several claims wait on one open shift.
- **Every finished request records who and when.** The build test found decided_by and decided_at were described only for decisions, not for declines by the swap target, cancels by the requester or the automatic decline of competing claims. The spec now sets both on all of them, so a CHECK requires both on approved, declined and cancelled requests and neither on pending ones. created_at, which the build also found missing, orders claims in line and the manager's Requests list.
- **Events keep a shift id without a foreign key.** R9 writes an event for every change and never deletes events, while section 7 lets a manager delete a shift that has no request history. A foreign key from events to shifts would block every such delete, so events.shift_id is a plain column. week_id keeps its foreign key, because weeks are never deleted.
- **Conflict checks stay in the app.** The hard conflicts and warnings in section 6 (overlap, approved time off, position held, active person, unavailability, rest and weekly hours) compare rows across tables and need local-time date arithmetic, so the schema leaves them to the app and names them in comments. The schema stores what they need: override_note on the shift, 5 to 200 characters after trimming (R4), and min_rest_minutes in settings.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Shift Scheduling blueprint](https://personalsoftwarefactory.com/blueprints/shift-scheduling), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/shift-scheduling.md](../../blueprints/shift-scheduling.md).
