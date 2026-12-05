# Client onboarding system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/client-onboarding-tracker . Free to copy and adapt (MIT). -->

Ten tables. projects and tasks carry the design: each project copies its template's tasks at creation, so later template edits never change it, and moves through kickoff, setup, training and live with every stage change recorded in handoffs. Progress, overdue counts and days in stage are computed from tasks and dates, never stored, and table CHECKs keep the hold, cancel, live and closed fields consistent with the status.

- 10 tables, 11 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 73 seed rows from the blueprint
- The blueprint's test build passed 28 of 28 acceptance checks

Files: [schema.sql](schema.sql) (10 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/client-onboarding-tracker

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  settings {
    INTEGER id PK
  }
  people {
    TEXT id PK
  }
  templates {
    TEXT id PK
  }
  template_tasks {
    TEXT id PK
    TEXT template_id FK
    TEXT default_owner_id FK
  }
  projects {
    TEXT id PK
    TEXT template_id FK
    TEXT owner_id FK
    TEXT created_by_id FK
  }
  tasks {
    TEXT id PK
    TEXT project_id FK
    TEXT template_task_id FK
    TEXT owner_id FK
    TEXT closed_by_id FK
  }
  handoffs {
    TEXT id PK
    TEXT project_id FK
    TEXT from_owner_id FK
    TEXT to_owner_id FK
    TEXT by_id FK
  }
  events {
    TEXT id PK
    TEXT project_id FK
    TEXT task_id FK
    TEXT actor_id FK
  }
  client_links {
    TEXT id PK
    TEXT project_id FK
    TEXT token UK
    TEXT created_by_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT project_id FK
  }
  templates ||--o{ template_tasks : "template_id"
  people |o--o{ template_tasks : "default_owner_id"
  templates ||--o{ projects : "template_id"
  people ||--o{ projects : "owner_id"
  people ||--o{ projects : "created_by_id"
  projects ||--o{ tasks : "project_id"
  template_tasks |o--o{ tasks : "template_task_id"
  people ||--o{ tasks : "owner_id"
  people |o--o{ tasks : "closed_by_id"
  projects ||--o{ handoffs : "project_id"
  people ||--o{ handoffs : "from_owner_id"
  people ||--o{ handoffs : "to_owner_id"
  people ||--o{ handoffs : "by_id"
  projects ||--o{ events : "project_id"
  tasks |o--o{ events : "task_id"
  people |o--o{ events : "actor_id"
  projects ||--o{ client_links : "project_id"
  people ||--o{ client_links : "created_by_id"
  people ||--o{ notifications : "person_id"
  projects |o--o{ notifications : "project_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The single row with the company name, team time zone and the last digest date. |
| `people` | Person | A team member who can own projects and tasks. |
| `templates` | Template | A reusable onboarding checklist. |
| `template_tasks` | TemplateTask | One checklist item in a template, with its stage, default owner and day offset. |
| `projects` | Project | One client engagement with its stage, status and current owner. |
| `tasks` | Task | A project's copy of a template task, or a task added to one project. |
| `handoffs` | Handoff | One stage change in a project's history. |
| `events` | Event | One append-only activity log entry. |
| `client_links` | ClientLink | A read-only progress link for the client, active until revoked. |
| `notifications` | Notification | One outgoing email in the outbox. |

## Load it

```sh
# SQLite
sqlite3 client_onboarding_tracker.db < schema.sql && sqlite3 client_onboarding_tracker.db < seed.sql
# PostgreSQL
createdb client_onboarding_tracker && psql -v ON_ERROR_STOP=1 -d client_onboarding_tracker -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Projects copy their template.** R9 says creating a project copies the template's tasks and stores the template's name, and editing a template never changes existing projects. tasks keep their own stage, position, title, description and visibility, and projects.template_name keeps the name at creation. template_task_id is only a back-reference, set to NULL if that template task is later removed.
- **A handoff moves exactly one stage.** R4 says a handoff moves one stage forward and never skips or moves back. handoffs has a CHECK that allows only kickoff to setup, setup to training and training to live. The gate itself (every task in the current stage done or skipped, R3) spans rows, so it stays in the app, checked in the same transaction as the stage change.
- **Status fields are tied together with CHECKs.** on_hold_since and hold_reason are set exactly when a project is on hold, cancelled_at and cancel_reason exactly when it is cancelled, and live_at exactly when the stage is live, which also requires status active (section 8 makes live final). On tasks, skip_reason is set only when skipped (R12) and closed_at and closed_by_id only when done or skipped. Reasons are 3 to 1,000 characters, a limit the build test found missing from section 5.
- **Names are unique among projects that are not cancelled.** Section 5 makes (client_name, name) unique, case-insensitively, among projects that are not cancelled. A partial unique index on LOWER(client_name), LOWER(name) WHERE status <> 'cancelled' does exactly that, so a cancelled project's name can be reused. Template names and person emails use the same LOWER() unique index.
- **Progress and overdue are never stored.** Section 5 says progress, overdue counts and days in stage are computed from tasks and dates. Progress is (done + skipped) / all tasks rounded half up (R8), which integer SQL can do as (200 * closed + total) / (2 * total). Storing these would go stale every midnight in the team time zone, when tasks become overdue without any write.
- **One active client link per project.** Section 12 allows one active link per project; replacing a link revokes the old one. A partial unique index on project_id WHERE revoked_at IS NULL enforces it while keeping revoked links for the record. The token is UNIQUE and at least 128 random bits.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Client Onboarding Tracker blueprint](https://personalsoftwarefactory.com/blueprints/client-onboarding-tracker), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/client-onboarding-tracker.md](../../blueprints/client-onboarding-tracker.md).
