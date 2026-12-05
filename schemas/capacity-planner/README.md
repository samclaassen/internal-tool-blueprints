# Resource planning system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/capacity-planner . Free to copy and adapt (MIT). -->

Nine tables, and no table of totals: capacity, booked hours, utilization and budget use are computed from the rows every time. bookings carries the design, with one row per person, phase and run of whole weeks, at so many minutes a day or a week, and a CHECK that ties the allowed range to that unit. people holds working hours as seven per-weekday minute columns, and holidays and time off reduce them day by day in the app.

- 9 tables, 5 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 66 seed rows from the blueprint
- The blueprint's test build passed 33 of 33 acceptance checks

Files: [schema.sql](schema.sql) (9 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/capacity-planner

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  people {
    TEXT id PK
    TEXT email UK
  }
  skills {
    TEXT id PK
  }
  person_skills {
    TEXT person_id PK, FK
    TEXT skill_id PK, FK
  }
  holidays {
    TEXT id PK
    DATE date UK
  }
  time_off_entries {
    TEXT id PK
    TEXT person_id FK
    TEXT created_by FK
  }
  projects {
    TEXT id PK
    TEXT created_by FK
    TEXT status_changed_by FK
  }
  phases {
    TEXT id PK
    TEXT project_id FK
  }
  bookings {
    TEXT id PK
    TEXT person_id FK
    TEXT phase_id FK
    TEXT created_by FK
    TEXT updated_by FK
  }
  notifications {
    TEXT id PK
    TEXT recipient_id FK
  }
  people ||--o{ person_skills : "person_id"
  skills ||--o{ person_skills : "skill_id"
  people ||--o{ time_off_entries : "person_id"
  people ||--o{ time_off_entries : "created_by"
  people ||--o{ projects : "created_by"
  people |o--o{ projects : "status_changed_by"
  projects ||--o{ phases : "project_id"
  people ||--o{ bookings : "person_id"
  phases ||--o{ bookings : "phase_id"
  people ||--o{ bookings : "created_by"
  people ||--o{ bookings : "updated_by"
  people ||--o{ notifications : "recipient_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | Someone who can sign in, with a role, whether they are on the schedule, and working minutes for each weekday. |
| `skills` | Skill | A skill used to search for people who have time. |
| `person_skills` | PersonSkill | One skill a person has. |
| `holidays` | Holiday | A company holiday on one date, which gives everyone 0 capacity that day. |
| `time_off_entries` | TimeOff | A recorded run of days off for one person, full days or a part day on each working day. |
| `projects` | Project | A project, tentative, confirmed, closed or lost, with who changed its status and when. |
| `phases` | Phase | A phase of a project with an optional budget in whole hours, stored as minutes. |
| `bookings` | Booking | One person booked on one phase from a first to a last week, at so many minutes a day or a week. |
| `notifications` | Notification | A notification to one person in the outbox, with its kind, status and send attempts. |

## Load it

```sh
# SQLite
sqlite3 capacity_planner.db < schema.sql && sqlite3 capacity_planner.db < seed.sql
# PostgreSQL
createdb capacity_planner && psql -v ON_ERROR_STOP=1 -d capacity_planner -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Nothing is totaled in the database.** R11 says every number in sections 6 to 8 (capacity, booked and free hours, utilization, budget left and used) is computed from the rows each time by the same server-side functions, and section 5 says there is no table of totals. So the schema has none, and no stored column depends on another row. A cached total would drift the moment a holiday, time off or someone's working hours changed, because those change past weeks too.
- **Bookings store a unit and minutes, checked together.** Section 5 books whole weeks at per_day or per_week minutes, in multiples of 15, from 15 to 1440 a day or 15 to 10080 a week (R3). One CHECK ties the range to the unit, so 30 hours a day is refused while 30 hours a week is allowed. The unit matters for capacity: section 6 shrinks a per-day booking by holidays and full days off, while a per-week booking keeps its hours, which is how Ben's week of 23 Nov goes Over.
- **Working hours are seven columns, with one working day required.** Person holds mon_minutes to sun_minutes, 0 to 1440 in multiples of 15, defaulting to 480 on weekdays and 0 at the weekend (section 5). R8 says someone on the schedule needs at least one working day; that fits in one row, so it is a CHECK that the seven columns add up to more than 0 whenever on_schedule is true.
- **Names are unique ignoring case through expression indexes.** Skill and project names are unique ignoring case, and phase names are unique within their project ignoring case (R9, R10). Unique indexes on lower(name), and on (project_id, lower(name)) for phases, enforce this on both engines. The build test found the spec didn't say whether renaming a project or phase to its own name in another case was allowed; it is, and these indexes allow it because a row never clashes with itself.
- **Status stamps follow the project's lifecycle.** Section 7 sets status_changed_by and status_changed_at on Confirm, Mark lost and Close, and only those. CHECKs keep the pair set together, empty while a project is tentative, and present on every closed or lost project. A project created as confirmed has no stamp, which is how the seed's confirmed projects load.
- **Deleting a skill removes it from everyone.** R9 deletes a skill after asking "Remove Illustration from 1 person?" and then removes it from everyone who has it, active or not. The foreign key from person_skills to skills is ON DELETE CASCADE so that happens in the same statement. Other foreign keys have no cascade, because people are deactivated rather than deleted and a phase with bookings cannot be deleted (R10).
- **Week and range rules that need date arithmetic stay in the app.** first_week and last_week must be Mondays, a booking covers at most 52 weeks and time off at most 366 days (R2, R7). Portable SQL has no shared date functions, so the database checks only that the last week or day is not before the first, and the app checks the rest. The build test found "at most 52 weeks" didn't say whether both ends count; they do, so 16 Nov 2026 to 8 Nov 2027 is allowed.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Capacity Planner blueprint](https://personalsoftwarefactory.com/blueprints/capacity-planner), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/capacity-planner.md](../../blueprints/capacity-planner.md).
