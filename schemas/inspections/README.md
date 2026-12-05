# Inspection checklist app database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/inspections . Free to copy and adapt (MIT). -->

Fifteen tables. templates holds one row per template version, keyed by id and version, with sections and questions as child tables whose question ids carry across versions, so an inspection keeps the exact questions it used and a repeat failure can find the same question a month later. inspections, answers and actions carry the daily work: answers store whether they failed, actions are tied to the failed answer, and whether an action is a repeat failure is worked out, not stored.

- 15 tables, 7 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 101 seed rows from the blueprint
- The blueprint's test build passed 14 of 14 acceptance checks

Files: [schema.sql](schema.sql) (15 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/inspections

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
  sites {
    TEXT id PK
    TEXT manager_id FK
  }
  person_sites {
    TEXT person_id PK, FK
    TEXT site_id PK, FK
  }
  templates {
    TEXT id PK
    INTEGER version PK
  }
  template_sections {
    TEXT template_id PK, FK
    INTEGER version PK, FK
    INTEGER position PK
  }
  template_questions {
    TEXT template_id PK, FK
    INTEGER version PK, FK
    TEXT id PK
    INTEGER section_position FK
  }
  schedules {
    TEXT id PK
    TEXT site_id FK
    TEXT assignee_id FK
  }
  inspections {
    TEXT id PK
    TEXT number UK
    TEXT template_id FK
    INTEGER template_version FK
    TEXT site_id FK
    TEXT inspector_id FK
    TEXT schedule_id FK
  }
  answers {
    TEXT inspection_id PK, FK
    TEXT question_id PK
  }
  answer_photos {
    TEXT inspection_id PK, FK
    TEXT question_id PK, FK
    INTEGER position PK
  }
  actions {
    TEXT id PK
    TEXT number UK
    TEXT inspection_id FK
    TEXT question_id FK
    TEXT site_id FK
    TEXT assignee_id FK
  }
  action_photos {
    TEXT action_id PK, FK
    INTEGER position PK
  }
  events {
    TEXT id PK
    TEXT actor FK
  }
  notifications {
    TEXT id PK
    TEXT number UK
  }
  people ||--o{ sites : "manager_id"
  people ||--o{ person_sites : "person_id"
  sites ||--o{ person_sites : "site_id"
  templates ||--o{ template_sections : "template_id, version"
  template_sections ||--o{ template_questions : "template_id, version, section_position"
  sites |o--o{ schedules : "site_id"
  people |o--o{ schedules : "assignee_id"
  sites |o--o{ inspections : "site_id"
  people |o--o{ inspections : "inspector_id"
  schedules |o--o{ inspections : "schedule_id"
  templates |o--o{ inspections : "template_id, template_version"
  inspections ||--o{ answers : "inspection_id"
  answers ||--o{ answer_photos : "inspection_id, question_id"
  sites |o--o{ actions : "site_id"
  people ||--o{ actions : "assignee_id"
  answers ||--o{ actions : "inspection_id, question_id"
  actions ||--o{ action_photos : "action_id"
  people |o--o{ events : "actor"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The single row with the company, time zone and action due days. |
| `people` | Person | A person who signs in as admin, manager or inspector. |
| `sites` | Site | A store or site with its manager. |
| `person_sites` | child table of Person | One site a person works at. |
| `templates` | Template | One version of a checklist template: draft, published or archived. |
| `template_sections` | child table of Template | One section of a template version, in order. |
| `template_questions` | child table of Template | One question in a template version, with its kind, weight, range and flags. |
| `schedules` | Schedule | A recurring inspection of a template at a site. |
| `inspections` | Inspection | One inspection, scheduled or started by hand, with its status and score. |
| `answers` | Answer | One answer to one question of an inspection. |
| `answer_photos` | child table of Answer | One photo attached to an answer. |
| `actions` | Action | One corrective action raised by a failed answer. |
| `action_photos` | child table of Action | One photo of the fix when an action is closed. |
| `events` | Event | One append-only record of a change, a job run or an export. |
| `notifications` | Notification | One outgoing email in the outbox. |

## Load it

```sh
# SQLite
sqlite3 inspections.db < schema.sql && sqlite3 inspections.db < seed.sql
# PostgreSQL
createdb inspections && psql -v ON_ERROR_STOP=1 -d inspections -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Each template version is its own row.** Section 5 keys templates by id and version, and R1 says inspections keep the version they used. templates has the primary key (id, version), sections and questions hang off that pair, and partial unique indexes allow one published and one draft version per template. The build test found that template versions had no stated storage; this is the storage the spec now names.
- **Question ids carry across versions.** A repeat failure is the same question id failing at the same site in the previous completed inspection from the same template, any version (section 6). template_questions is keyed by (template_id, version, id), so Fire exit clear has the same id in versions 1, 2 and 3 even though version 3 made it high priority. The build test found the spec never said whether a question keeps its identity across versions; it does.
- **Lists are child tables.** Template.sections, Person.site_ids, Answer.photos and Action.done_photos are lists in the spec. Repeat failures, visibility and the Sites screen all filter on them, so each is a child table rather than JSON text: template_sections, template_questions, person_sites, answer_photos and action_photos (at most 5 positions, R4).
- **Actions point at the failed answer.** Every failed answer creates one action when the inspection is completed (section 6), and the same question failing twice in one inspection makes two actions. actions references answers by (inspection_id, question_id), so an action can't exist without the answer that raised it. Whether it is a repeat failure is not stored, as section 5 says; the build test found Action had no field for it and the spec now says to work it out wherever it is shown.
- **Status rules that fit one row are CHECKs.** A completed inspection has completed_at, started_at and a template version; nothing else has a score; due inspections have not started; only scheduled inspections can be missed or site closed (section 7 and section 13). A done action has a note and a time. Schedules need exactly the field their cadence uses: a weekday for weekly, a day of the month for monthly. The build test found site closed had no status in the data model; Inspection.status now includes site_closed.
- **Removing a site keeps its history.** R8 says removing a site keeps its past inspections, shown as "Removed site", pauses its schedules and takes it off everyone's site list. The data model has no removed flag, so this schema reads removal as a delete: person_sites rows cascade away, and inspections, actions and schedules keep their rows with site_id set to NULL. The app pauses those schedules in the same transaction. The build test found R8 didn't say what removing a site does besides needing no open actions.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Inspections blueprint](https://personalsoftwarefactory.com/blueprints/inspections), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/inspections.md](../../blueprints/inspections.md).
