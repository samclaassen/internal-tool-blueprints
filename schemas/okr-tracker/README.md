# OKR software database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/okr-tracker . Free to copy and adapt (MIT). -->

Ten tables. Objectives belong to a cycle at company or team level, and key results store start, target and current values as integer hundredths, with CHECKs that make a lower-is-better target sit below its start and pin milestones to 0 and 100. Check-ins and target changes are append-only logs that keep their key result id without a foreign key, so history survives a deleted key result. Progress is computed, not stored, until a cycle closes and freezes it in basis points.

- 10 tables, 4 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 30 seed rows from the blueprint
- The blueprint's test build passed 19 of 19 acceptance checks

Files: [schema.sql](schema.sql) (10 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/okr-tracker

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  settings {
    INTEGER id PK
  }
  teams {
    TEXT id PK
  }
  people {
    TEXT id PK
    TEXT email UK
    TEXT team_id FK
  }
  cycles {
    TEXT id PK
    TEXT closed_by FK
  }
  objectives {
    TEXT id PK
    TEXT cycle_id FK
    TEXT team_id FK
    TEXT owner_id FK
    TEXT aligned_to_id FK
    TEXT carried_from_id FK
  }
  key_results {
    TEXT id PK
    TEXT objective_id FK
    TEXT owner_id FK
    TEXT carried_from_id FK
  }
  check_ins {
    TEXT id PK
    TEXT by_id FK
  }
  target_changes {
    TEXT id PK
    TEXT by_id FK
  }
  events {
    TEXT id PK
    TEXT actor FK
  }
  notifications {
    TEXT id PK
  }
  teams |o--o{ people : "team_id"
  people |o--o{ cycles : "closed_by"
  cycles ||--o{ objectives : "cycle_id"
  teams |o--o{ objectives : "team_id"
  people ||--o{ objectives : "owner_id"
  objectives |o--o{ objectives : "aligned_to_id"
  objectives |o--o{ objectives : "carried_from_id"
  objectives ||--o{ key_results : "objective_id"
  people ||--o{ key_results : "owner_id"
  key_results |o--o{ key_results : "carried_from_id"
  people ||--o{ check_ins : "by_id"
  people ||--o{ target_changes : "by_id"
  people |o--o{ events : "actor"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The single row of company settings: domain, currency, time zone and reminder and summary schedule. |
| `teams` | Team | A team with an optional lead. |
| `people` | Person | Someone who can sign in, an admin or a member, with an optional team. |
| `cycles` | Cycle | A goal-setting period, usually a quarter, in planning, active or closed. |
| `objectives` | Objective | A company or team objective in a cycle, with its owner, alignment and final score. |
| `key_results` | KeyResult | A measurable result of an objective, with start, target and current values in hundredths. |
| `check_ins` | CheckIn | One append-only check-in: a new value, a confidence and a comment. |
| `target_changes` | TargetChange | One append-only change to a key result's start or target in an active cycle, with its reason. |
| `events` | Event | An append-only audit entry for a change. |
| `notifications` | Notification | An email in the outbox, written before it is sent, with its status. |

## Load it

```sh
# SQLite
sqlite3 okr_tracker.db < schema.sql && sqlite3 okr_tracker.db < seed.sql
# PostgreSQL
createdb okr_tracker && psql -v ON_ERROR_STOP=1 -d okr_tracker -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Values are integer hundredths; milestones store 0 and 100.** Section 3 stores key result values as integer hundredths and never as floats, so 8.5% is 850 and $40,000 is 4000000. The build test found that "milestones: 0 and 100" sat among fields stored in hundredths, so 100 could mean 1; the spec now says milestones store 0 and 100 literally, and a CHECK pins a milestone to start 0, target 100, current 0 or 100 and direction increase. INTEGER is 4 bytes in PostgreSQL, so values must stay within about 21.4 million units.
- **The target must lie in the key result's direction.** R2 needs a target different from the start, and section 13 refuses a lower-is-better key result whose target is above its start (and the reverse). One CHECK covers both: an increase needs target above start and a decrease needs target below start. With that, the single progress formula in section 6, (current - start) / (target - start), works for both directions.
- **Check-ins and target changes outlive their key result.** R1 lets objectives and key results be deleted while their check-ins, target changes and events stay. The build test found the spec had not said whether they could be deleted or what happened to their check-ins. A foreign key would block the delete or remove the history, so check_ins.key_result_id and target_changes.key_result_id are plain columns with an index.
- **Final scores are stored in basis points at close.** Progress is computed every time (section 6), but R7 freezes it when a cycle closes: final_progress_bp on each key result and final_score_bp on each objective. The build test found final_score had no stored unit; the spec now stores basis points (6875 shows as 0.7), and CHECKs keep both between 0 and 10000.
- **Alignment is a self-reference that blocks deletes.** A team objective may align to one company objective in the same cycle, and deleting a company objective that has aligned team objectives is refused (R6). aligned_to_id references objectives with no ON DELETE action, so the database refuses that delete by itself, and a CHECK allows alignment only on team objectives. "Same cycle" spans two rows and stays an app rule.
- **One active cycle, unique names.** Section 7 allows only one active cycle at a time and makes cycle names unique ignoring case, up to 50 characters. A partial unique index on cycles (status) WHERE status = 'active' and a unique index on lower(name) enforce both. Non-overlapping dates compare rows and stay in the app.
- **A team's lead has no foreign key.** people.team_id points to teams and teams.lead_id points to people, a true cycle. PostgreSQL cannot create a reference to a table that does not exist yet, so lead_id keeps the column without a foreign key, and the app checks it is an existing person. A lead need not be a member of the team (section 4).

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [OKR Tracker blueprint](https://personalsoftwarefactory.com/blueprints/okr-tracker), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/okr-tracker.md](../../blueprints/okr-tracker.md).
