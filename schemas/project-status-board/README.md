# Project status tracking database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/project-status-board . Free to copy and adapt (MIT). -->

A weekly project status board needs six tables: people, settings, projects, updates, activities and notifications. The design is carried by updates, with a unique key on (project_id, week_start) so each project has at most one health and note per week and a second save revises it. A missing update is never stored: it is a week where an active project that had started has no row.

- 6 tables, 5 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 42 seed rows from the blueprint
- The blueprint's test build passed 28 of 28 acceptance checks

Files: [schema.sql](schema.sql) (6 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/project-status-board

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
  projects {
    TEXT id PK
    TEXT owner_id FK
    TEXT created_by FK
  }
  updates {
    TEXT id PK
    TEXT project_id FK
    TEXT posted_by FK
  }
  activities {
    TEXT id PK
    TEXT project_id FK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
  }
  people ||--o{ projects : "owner_id"
  people ||--o{ projects : "created_by"
  projects ||--o{ updates : "project_id"
  people ||--o{ updates : "posted_by"
  projects ||--o{ activities : "project_id"
  people ||--o{ activities : "actor_id"
  people |o--o{ notifications : "person_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | One row per person on the team, with their admin flag and whether they are active. |
| `settings` | Settings | The single row of team settings: name, time zone, update day, reminder and report times, report recipients. |
| `projects` | Project | One row per project, with its owner, target date, start week and archive time. |
| `updates` | Update | One row per project per week: the owner's health, note and revision count. |
| `activities` | Activity | One row per action on a project, in an append-only log. |
| `notifications` | Notification | One row per reminder, report or owner-change email, written before sending. |

## Load it

```sh
# SQLite
sqlite3 project_status_board.db < schema.sql && sqlite3 project_status_board.db < seed.sql
# PostgreSQL
createdb project_status_board && psql -v ON_ERROR_STOP=1 -d project_status_board -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **One update per project per week, enforced by a unique key.** Rule R3 says one update per project per week, enforced by the database, and that saving again revises it. The unique key on (project_id, week_start) does that, and the revision column counts saves (section 7). Section 14 relies on it: when an owner saves from two tabs at once, the key and an upsert in one transaction leave one row, and the second save counts as a revision.
- **Missing updates are computed, never stored.** Rule R6 defines a missing update as an active project whose start_week is on or before the week and that has no update row for it, and R5 forbids the app from writing or copying a health on its own. So there is no placeholder row and no status column for missing. The board shows No update from the absence of a row, and weeks before start_week are Not started rather than missing.
- **Weeks are stored as their Monday.** Section 6 identifies a week by its Monday in the team time zone, so updates.week_start and projects.start_week are plain dates. Computing that Monday needs a time-zone library, because Sunday 23:30 in New York is already Monday in UTC; the app does it, and the database only stores the result. Checking that a date is a Monday needs engine-specific date functions, so that check is left to the app.
- **Archiving is a timestamp, not a flag.** Section 9 shows an archived project's squares as Archived only for weeks after the week it was archived, and the CSV export runs to that week. A boolean flag would lose when that happened, so projects.archived_at holds the time and is cleared on Restore. Rule R7 then keeps archived projects out of the board, the counts, the reminders and every report.
- **Notifications count their send attempts.** Section 12 retries a failed email on the next run of the job, up to 3 attempts in all, and the attempts column, checked to stay between 0 and 3, carries that. The build test found that failed emails were retried forever, with nothing counting the attempts (gap 5); the spec now counts attempts and stops after 3.
- **The report time must be later than the reminder time.** Section 5 refuses a report_time that is not later than reminder_time. Both are stored as zero-padded HH:MM text, so a plain text comparison orders them correctly and the rule fits in one table check. The settings table has a single row, pinned by a primary key that can only be 1.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Project Status Board blueprint](https://personalsoftwarefactory.com/blueprints/project-status-board), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/project-status-board.md](../../blueprints/project-status-board.md).
