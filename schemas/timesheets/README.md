# Timesheet management system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/timesheets . Free to copy and adapt (MIT). -->

Nine tables. weeks holds one timesheet per person per Monday with its status, the approver fixed at submission and a version for stale-action checks; entries hold minutes in 15-minute steps on one project and date. Rates live on projects and are copied onto entries only when a week is approved, so later rate changes never change approved hours. Budget burn counts only submitted and approved weeks.

- 9 tables, 3 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 62 seed rows from the blueprint
- The blueprint's test build passed 21 of 21 acceptance checks

Files: [schema.sql](schema.sql) (9 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/timesheets

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  people {
    TEXT id PK
    TEXT email UK
    TEXT manager_id FK
  }
  settings {
    INTEGER id PK
  }
  clients {
    TEXT id PK
    TEXT name UK
  }
  projects {
    TEXT id PK
    TEXT client_id FK
    TEXT owner_id FK
  }
  assignments {
    TEXT project_id PK, FK
    TEXT person_id PK, FK
  }
  weeks {
    TEXT id PK
    TEXT person_id FK
    TEXT approved_by FK
    TEXT approver_id FK
  }
  entries {
    TEXT id PK
    TEXT week_id FK
    TEXT person_id FK
    TEXT project_id FK
  }
  events {
    TEXT id PK
    TEXT actor_id FK
    TEXT week_id FK
    TEXT project_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
  }
  people |o--o{ people : "manager_id"
  clients |o--o{ projects : "client_id"
  people ||--o{ projects : "owner_id"
  projects ||--o{ assignments : "project_id"
  people ||--o{ assignments : "person_id"
  people ||--o{ weeks : "person_id"
  people |o--o{ weeks : "approved_by"
  people |o--o{ weeks : "approver_id"
  projects ||--o{ entries : "project_id"
  weeks ||--o{ entries : "week_id, person_id"
  people |o--o{ events : "actor_id"
  weeks |o--o{ events : "week_id"
  projects |o--o{ events : "project_id"
  people |o--o{ notifications : "person_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | A person who logs time, with their manager, admin flag and weekly capacity. |
| `settings` | Settings | The one row with the company name, sign-in domain, time zone and reminder day and time. |
| `clients` | Client | A client that projects belong to. |
| `projects` | Project | A project with its owner, billable rate, optional budget and budget warning times. |
| `assignments` | Assignment | A person allowed to log time to a project. |
| `weeks` | Week | One person's timesheet for one Monday-to-Sunday week, from draft to approved. |
| `entries` | Entry | Minutes on one project on one date, with the rate copied at approval. |
| `events` | Event | One action kept for the activity log, never edited or deleted. |
| `notifications` | Notification | One email in the outbox with its status and attempt count. |

## Load it

```sh
# SQLite
sqlite3 timesheets.db < schema.sql && sqlite3 timesheets.db < seed.sql
# PostgreSQL
createdb timesheets && psql -v ON_ERROR_STOP=1 -d timesheets -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Durations are integer minutes in 15-minute steps.** entries.minutes is checked to 15 to 1,440 and a multiple of 15, as R1 says, and budgets are minutes in 0.25-hour steps (R8). Storing decimal hours would let 1.33 h through and make sums drift; the build test found the form also has to accept typed values, so the database is the last line that refuses 1:40.
- **The rate is copied onto entries at approval.** entries.rate_cents is NULL until the week is approved and then holds the project's rate at that moment (R9). Reports use the entry's rate when it is set and the project's current rate otherwise, so a rate change to $160 leaves Lee's approved week at $150. Withdrawing approval clears it again.
- **Week status and its fields must agree.** One CHECK ties status to submitted_at, approver_id, approved_at and approved_by: a draft has none, a submitted week has the first two, an approved week has all four. The build test found R13 never said what reject and withdraw clear; they now clear submitted_at and approver_id, and withdraw approval also clears approved_at and approved_by, which is what the CHECK expects.
- **The approver is fixed at submission.** weeks.approver_id is set when the week is submitted and is never the week's own person, enforced by a CHECK. The build test found it unclear whether a manager assigned later could decide a week; R6 now says only the approver recorded at submission can, so it is a column on the week, not a lookup of the current manager.
- **Entries can't point at someone else's week.** Entry has both week_id and person_id, so a composite foreign key from (week_id, person_id) to weeks(id, person_id) makes the two agree. Without it an entry could sit on Jo's week with Lee as its person, and R7's rule that nobody edits another person's entries would have nothing to stand on.
- **Budget warnings are timestamps that never re-arm on their own.** projects.warned_80_at and warned_100_at record when each warning went (R10). The build test found nothing said whether a warning can be sent again: rejections and withdrawals never re-arm it, and only changing budget_minutes clears a timestamp when burn under the new budget is below that level.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Timesheets blueprint](https://personalsoftwarefactory.com/blueprints/timesheets), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/timesheets.md](../../blueprints/timesheets.md).
