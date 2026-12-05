# Leave management system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/pto-tracker . Free to copy and adapt (MIT). -->

Twelve tables. The design rests on requests, leave_days and allowances: every booking is a request, every half-day it takes is a leave_days row whose unique key makes double booking impossible, and each person has one allowance row per year. Day amounts are stored as integer half-days, and balances are computed from the requests every time instead of being kept as a running total.

- 12 tables, 7 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 275 seed rows from the blueprint
- The blueprint's test build passed 32 of 32 acceptance checks

Files: [schema.sql](schema.sql) (12 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/pto-tracker

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  settings {
    INTEGER id PK
  }
  teams {
    TEXT id PK
    TEXT name UK
  }
  people {
    TEXT id PK
    TEXT email UK
    TEXT team_id FK
    TEXT approver_id FK
    TEXT calendar_token UK
  }
  leave_types {
    TEXT id PK
    TEXT name UK
    TEXT code UK
  }
  public_holidays {
    TEXT id PK
    DATE date UK
  }
  allowances {
    TEXT id PK
    TEXT person_id FK
  }
  year_closes {
    INTEGER year PK
    TEXT closed_by FK
  }
  requests {
    TEXT id PK
    TEXT person_id FK
    TEXT leave_type_id FK
    TEXT created_by FK
    TEXT decided_by FK
    TEXT cancelled_by FK
  }
  leave_days {
    TEXT id PK
    TEXT request_id FK
    TEXT person_id FK
  }
  events {
    TEXT id PK
    TEXT request_id FK
    TEXT person_id FK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT request_id FK
  }
  digest_runs {
    DATE week_start PK
  }
  teams ||--o{ people : "team_id"
  people |o--o{ people : "approver_id"
  people ||--o{ allowances : "person_id"
  people ||--o{ year_closes : "closed_by"
  people ||--o{ requests : "person_id"
  leave_types ||--o{ requests : "leave_type_id"
  people ||--o{ requests : "created_by"
  people |o--o{ requests : "decided_by"
  people |o--o{ requests : "cancelled_by"
  requests ||--o{ leave_days : "request_id"
  people ||--o{ leave_days : "person_id"
  requests |o--o{ events : "request_id"
  people ||--o{ events : "person_id"
  people |o--o{ events : "actor_id"
  people ||--o{ notifications : "person_id"
  requests |o--o{ notifications : "request_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The single company row: name and the carry-over cap in half-days. |
| `teams` | Team | A team or department people belong to. |
| `people` | Person | Someone who can sign in, with their team, approver, working week, yearly allowance, borrow limit and calendar feed token. |
| `leave_types` | LeaveType | A kind of leave, with whether it counts against the allowance and whether it needs approval. |
| `public_holidays` | PublicHoliday | A company public holiday, which is never charged. |
| `allowances` | Allowance | One person's entitlement, carry-over and adjustment for one leave year. |
| `year_closes` | YearClose | A closed leave year and the carry-over cap that was used to close it. |
| `requests` | Request | One booking of leave, with its half-day amount, status and decision or cancellation details. |
| `leave_days` | LeaveDay | One morning or afternoon session taken by a pending or approved request. |
| `events` | Event | One append-only history entry about a request or an allowance. |
| `notifications` | Notification | One email in the outbox, with its send status and attempt count. |
| `digest_runs` | DigestRun | One weekly digest run, keyed by the Monday it covers so it runs only once. |

## Load it

```sh
# SQLite
sqlite3 pto_tracker.db < schema.sql && sqlite3 pto_tracker.db < seed.sql
# PostgreSQL
createdb pto_tracker && psql -v ON_ERROR_STOP=1 -d pto_tracker -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Day amounts are integer half-days.** Section 5 stores every day amount as an integer number of half-days: 1 day is 2, half a day is 1. Alex's Mon 21 to Thu 24 Dec request with a morning-only last day is stored as 7, not 3.5. Decimal days invite rounding errors in balance sums, and integers make the borrow limit and carry-over cap comparisons exact.
- **One row per half-day session blocks double booking.** leave_days has a unique key on (person_id, date, half), as section 5 and R5 require. Two overlapping requests for the same person cannot both be saved, even if they arrive at the same moment, because the second insert fails. Rows exist only for pending and approved requests and are deleted on decline or cancel, so those never block a new booking.
- **Balances are computed, never stored.** R7 and section 7 say balances are computed from the rows every time. allowances holds only entitlement, carried_over and adjustment; approved, pending and available are sums over requests. A running total that actions add to and subtract from drifts as soon as one action fails halfway, and then the person and the system disagree.
- **Allowance rows are written on save, never on view.** When a year has no allowances row, the app uses the person's annual_allowance with zero carry-over and adjustment, and writes the row only when something is saved for that year (section 5). Our build test found that creating the row whenever a balance was needed meant just viewing last year created rows, which then blocked closing the current year; the spec now says viewing never writes.
- **Day counts are frozen on the request.** requests stores days and counts_against_allowance at creation, copied from the day count and the leave type (R12). Adding a public holiday or changing someone's working days later does not change existing bookings. Without the copy, editing a holiday would silently change past balances.
- **Single-row decision rules are CHECK constraints.** Rules that fit in one row are enforced by the database: nobody decides their own request (R9), a decline needs a reason of at least 3 characters (R10), an admin cancelling someone else's leave needs a reason of at least 3 characters (R11), and a one-day request cannot run from afternoon to morning (R3). The status transitions, the allowance limit (R8) and closed years (R14) span several rows and stay in the app, named in comments.
- **Working days are a short text list.** Section 5 describes working_days as a list of ISO weekday numbers with a default of Monday to Friday and at least one day. A TEXT column such as '1,2,3,4' keeps that default and the at-least-one rule in the table, and the day count in section 6 reads the whole list at once. A child table would lose both rules to app code.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Time-Off Tracker blueprint](https://personalsoftwarefactory.com/blueprints/pto-tracker), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/pto-tracker.md](../../blueprints/pto-tracker.md).
