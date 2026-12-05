# Bug tracking system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/bug-tracker . Free to copy and adapt (MIT). -->

Ten tables. The bugs table carries the design: one row per bug with a severity, a priority set at triage, a status from a fixed list of nine, a fix-due time and a pointer to the bug it duplicates, with table checks that keep the reporter, closed time, fix fields and duplicate pointer consistent with the status. An append-only events table is the activity log and the source of the weekly summary counts.

- 10 tables, 5 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-05
- 102 seed rows from the blueprint
- The blueprint's test build passed 31 of 31 acceptance checks

Files: [schema.sql](schema.sql) (10 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/bug-tracker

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
  areas {
    TEXT id PK
  }
  bugs {
    TEXT id PK
    INTEGER number UK
    TEXT area_id FK
    TEXT reporter_id FK
    TEXT assignee_id FK
    TEXT duplicate_of_id FK
    TEXT fixed_by_id FK
  }
  watchers {
    TEXT bug_id PK, FK
    TEXT person_id PK, FK
  }
  comments {
    TEXT id PK
    TEXT bug_id FK
    TEXT author_id FK
  }
  events {
    TEXT id PK
    INTEGER seq UK
    TEXT bug_id FK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT bug_id FK
  }
  summary_runs {
    DATE week_start PK
  }
  form_attempts {
    TEXT id PK
  }
  areas |o--o{ bugs : "area_id"
  people |o--o{ bugs : "reporter_id"
  people |o--o{ bugs : "assignee_id"
  bugs |o--o{ bugs : "duplicate_of_id"
  people |o--o{ bugs : "fixed_by_id"
  bugs ||--o{ watchers : "bug_id"
  people ||--o{ watchers : "person_id"
  bugs ||--o{ comments : "bug_id"
  people ||--o{ comments : "author_id"
  bugs ||--o{ events : "bug_id"
  people |o--o{ events : "actor_id"
  people |o--o{ notifications : "person_id"
  bugs |o--o{ notifications : "bug_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The single row with the company name, time zone, fix targets per severity, reopen window, form switch and the bug number counter. |
| `people` | Person | Someone who can sign in, with admin, triager and QA flags. |
| `areas` | Area | A part of the product, such as Web app or Payments. |
| `bugs` | Bug | One reported bug with its status, severity, priority, reporter, assignee, fix and due times. |
| `watchers` | Watcher | A person who gets notifications about one bug. |
| `comments` | Comment | A comment on a bug; never edited or deleted. |
| `events` | Event | One line of a bug's append-only activity log. |
| `notifications` | Notification | One email in the outbox, with its send status and attempts. |
| `summary_runs` | SummaryRun | A week whose summary has been queued, so it is sent once. |
| `form_attempts` | FormAttempt | One accepted public-form report, keyed by a hash of the IP, for the rate limit. |

## Load it

```sh
# SQLite
sqlite3 bug_tracker.db < schema.sql && sqlite3 bug_tracker.db < seed.sql
# PostgreSQL
createdb bug_tracker && psql -v ON_ERROR_STOP=1 -d bug_tracker -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Bug numbers come from a counter on the settings row.** R2 says a new bug takes Settings.last_bug_number + 1 and stores it back in the same transaction, so numbers are sequential and never reused. bugs.number is UNIQUE, which also stops two concurrent reports from getting the same number. MAX(number) + 1 would hand out a number twice under load.
- **The status decides which other columns must be set.** Section 5 says closed_at is set exactly while a bug is closed, R4 requires a priority and an area before triage, R6 lets only the assignee do the work and R7 makes Mark fixed set fixed_by, fixed_at and the fix note. Each of these is a table CHECK on bugs written so a NULL cannot slip through. The transitions themselves (who may move a bug from which status) stay in the app.
- **Team and form reporters share one table, with a check.** Section 5 gives team reports a reporter_id and form reports a name and email instead. A CHECK makes those two shapes the only ones allowed, and another makes where it happened required, with at least 2 characters, on team reports only, as R3 and R19 say. Outside reporters are not people rows, because they never sign in.
- **Duplicates point at one canonical bug.** duplicate_of_id references bugs and is set exactly while the status is duplicate. Section 8 moves every duplicate of D to C when D itself becomes a duplicate, so chains never form and the reports count is 1 plus a single COUNT of rows pointing at the bug. That move is a multi-row update, so it stays an app rule.
- **Fix targets are nullable hours, due time is stored.** Section 7 gives each severity a target of 1 to 8,760 hours or none (S4 has none by default), so the four target columns are nullable with a range CHECK. fix_due_at is stored on the bug, because changing a target in Settings must not move existing due times; a severity change recalculates it from created_at.
- **A version column for stale screens.** R17 sends the version a person saw with every action and saves nothing if it changed. version starts at 1 and the app adds 1 inside the same transaction as the update. Comments, watching and the side effects of Mark duplicate on other bugs leave it alone.
- **Events are the source of the weekly counts.** Section 12 counts Fixed, Verified, Closed without a fix and Reopened from events in the week, not from the current status, because a bug can be fixed, reopened and fixed again in one week. events.seq orders events written at the same moment, and data is JSON stored as TEXT, because JSON types are not portable.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Bug Tracker blueprint](https://personalsoftwarefactory.com/blueprints/bug-tracker), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/bug-tracker.md](../../blueprints/bug-tracker.md).
