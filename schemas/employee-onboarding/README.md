# Employee onboarding system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/employee-onboarding . Free to copy and adapt (MIT). -->

Ten tables. tasks carries the design: each onboarding copies its base template and add-ons once, resolving every task's owner from a role (manager, IT, people team, buddy or new hire) and fixing its due date from an offset that skips weekends. onboardings copies the manager, title and template names at creation, so later changes to people or templates never rewrite an onboarding, and check-in notes sit on tasks with CHECKs that limit them to manager and people-team check-ins.

- 10 tables, 7 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 97 seed rows from the blueprint
- The blueprint's test build passed 20 of 20 acceptance checks

Files: [schema.sql](schema.sql) (10 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/employee-onboarding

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
    TEXT it_owner_id FK
    TEXT people_owner_id FK
  }
  templates {
    TEXT id PK
  }
  template_tasks {
    TEXT id PK
    TEXT template_id FK
  }
  onboardings {
    TEXT id PK
    TEXT new_hire_id FK
    TEXT manager_id FK
    TEXT buddy_id FK
    TEXT created_by FK
  }
  onboarding_templates {
    TEXT onboarding_id PK, FK
    INTEGER position PK
  }
  tasks {
    TEXT id PK
    TEXT onboarding_id FK
    TEXT owner_id FK
    TEXT done_by FK
  }
  events {
    TEXT id PK
    TEXT onboarding_id FK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT onboarding_id FK
  }
  digest_runs {
    TEXT person_id PK, FK
    DATE date PK
  }
  people |o--o{ people : "manager_id"
  people ||--o{ settings : "it_owner_id"
  people ||--o{ settings : "people_owner_id"
  templates ||--o{ template_tasks : "template_id"
  people ||--o{ onboardings : "new_hire_id"
  people ||--o{ onboardings : "manager_id"
  people |o--o{ onboardings : "buddy_id"
  people ||--o{ onboardings : "created_by"
  onboardings ||--o{ onboarding_templates : "onboarding_id"
  onboardings ||--o{ tasks : "onboarding_id"
  people ||--o{ tasks : "owner_id"
  people |o--o{ tasks : "done_by"
  onboardings ||--o{ events : "onboarding_id"
  people |o--o{ events : "actor_id"
  people ||--o{ notifications : "person_id"
  onboardings |o--o{ notifications : "onboarding_id"
  people ||--o{ digest_runs : "person_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | A person at the company: team member, manager, buddy or new hire. |
| `settings` | Settings | The single row with the company, time zone, IT owner, people owner and digest hour. |
| `templates` | Template | A base template or an add-on. |
| `template_tasks` | TemplateTask | One task in a template, with its owner role and day offset. |
| `onboardings` | Onboarding | One new hire's onboarding with its manager, buddy, start date and status. |
| `onboarding_templates` | child table of Onboarding | One template name copied onto an onboarding, base first. |
| `tasks` | Task | One task on an onboarding, with its resolved owner, due date and status. |
| `events` | Event | One append-only activity entry on an onboarding. |
| `notifications` | Notification | One outgoing email in the outbox. |
| `digest_runs` | DigestRun | One daily digest already queued for a person on a date. |

## Load it

```sh
# SQLite
sqlite3 employee_onboarding.db < schema.sql && sqlite3 employee_onboarding.db < seed.sql
# PostgreSQL
createdb employee_onboarding && psql -v ON_ERROR_STOP=1 -d employee_onboarding -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Owners are roles in templates and people in tasks.** Template tasks name a role; R3 resolves it once, at creation, to the new hire's manager, the IT or people owner from settings, the buddy or the new hire. tasks keeps both owner_role and owner_id, so a reassigned task still knows what kind of task it is, and changing settings or a person's manager never moves existing tasks (section 13).
- **Onboardings copy what they were created from.** manager_id, title and the template names are copied at creation. The build test found Onboarding.title had no source; it is now the new hire's title at creation. manager_id stays as created even if the new hire's manager changes, because R11 and R8 use it to decide who reads check-in notes. The template names are a child table in copy order rather than a delimited string, since names may contain any character.
- **Tasks keep a position.** Tasks are copied from the base template and then each add-on in name order, each in its template's order (section 7). The build test found Task had no position field, so that order was lost after copying; tasks.position stores it.
- **Check-ins are limited to manager and people tasks.** Only the manager and the people team may read a check-in note (R8), so the build test fix limits check-ins to those roles. A CHECK on both template_tasks and tasks enforces it, another keeps notes on check-ins only, and a third requires a note on a done check-in. A reopened check-in keeps its note, so an open check-in may still have one.
- **One live onboarding per new hire.** Section 7 lets the people team pick only a person with no upcoming or in-progress onboarding. A partial unique index on new_hire_id WHERE status IN ('upcoming', 'in_progress') enforces it, while completed and cancelled onboardings stay as history. The build test found the form didn't say who can be picked or whether a person can have two live onboardings; section 7 now limits it to one.
- **Digest runs make the job safe to repeat.** Section 11 runs hourly and must never send a digest twice. digest_runs has the primary key (person_id, date) and is written in the same transaction as the queued digest, so a late or doubled run fails the insert instead of emailing again.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Employee Onboarding blueprint](https://personalsoftwarefactory.com/blueprints/employee-onboarding), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/employee-onboarding.md](../../blueprints/employee-onboarding.md).
