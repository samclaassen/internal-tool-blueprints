# Employee training system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/training-manual . Free to copy and adapt (MIT). -->

Sixteen tables. Subjects carry the design: a process or policy with an owner, a status, how many days people get to complete it, a verification interval and, for policies, the current version. Assignments are stored per person with their own due date, so a role assignment, assign_to_all and a re-signing policy version can each set due dates, and policy versions keep the exact text every signature points to through a two-column foreign key.

- 16 tables
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-05
- 78 seed rows from the blueprint
- The blueprint's test build passed 15 of 15 acceptance checks

Files: [schema.sql](schema.sql) (16 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/training-manual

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
    TEXT manager_id FK
  }
  roles {
    TEXT id PK
    TEXT name UK
  }
  person_roles {
    TEXT person_id PK, FK
    TEXT role_id PK, FK
  }
  subjects {
    TEXT id PK
    TEXT owner_id FK
    TEXT verified_by FK
  }
  steps {
    TEXT id PK
    TEXT subject_id FK
  }
  questions {
    TEXT id PK
    TEXT subject_id FK
  }
  question_options {
    TEXT question_id PK, FK
    INTEGER position PK
  }
  role_assignments {
    TEXT subject_id PK, FK
    TEXT role_id PK, FK
  }
  person_assignments {
    TEXT subject_id PK, FK
    TEXT person_id PK, FK
  }
  step_reads {
    TEXT person_id PK, FK
    TEXT step_id PK, FK
    TIMESTAMP read_at PK
  }
  quiz_attempts {
    TEXT id PK
    TEXT person_id FK
    TEXT subject_id FK
  }
  policy_versions {
    TEXT subject_id PK, FK
    INTEGER version PK
  }
  signatures {
    TEXT id PK
    TEXT person_id FK
    TEXT subject_id FK
    INTEGER version FK
  }
  events {
    TEXT id PK
    TEXT actor FK
  }
  notifications {
    TEXT id PK
  }
  people |o--o{ people : "manager_id"
  people ||--o{ person_roles : "person_id"
  roles ||--o{ person_roles : "role_id"
  people ||--o{ subjects : "owner_id"
  people |o--o{ subjects : "verified_by"
  subjects ||--o{ steps : "subject_id"
  subjects ||--o{ questions : "subject_id"
  questions ||--o{ question_options : "question_id"
  subjects ||--o{ role_assignments : "subject_id"
  roles ||--o{ role_assignments : "role_id"
  subjects ||--o{ person_assignments : "subject_id"
  people ||--o{ person_assignments : "person_id"
  people ||--o{ step_reads : "person_id"
  steps ||--o{ step_reads : "step_id"
  people ||--o{ quiz_attempts : "person_id"
  subjects ||--o{ quiz_attempts : "subject_id"
  subjects ||--o{ policy_versions : "subject_id"
  people ||--o{ signatures : "person_id"
  policy_versions ||--o{ signatures : "subject_id, version"
  people |o--o{ events : "actor"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The single row with the company name, time zone, due-soon days, verification default and email domain. |
| `people` | Person | Someone who works at the company, with their manager and start date. |
| `roles` | Role | A job role, such as Barista. |
| `person_roles` | PersonRole | A role a person holds. |
| `subjects` | Subject | A process or policy, with its owner, status, due days, verification and version. |
| `steps` | Step | One step of a subject, in order, with soft deletion. |
| `questions` | Question | One multiple-choice quiz question and the position of its correct option. |
| `question_options` | child table of Question | One answer option of a question. |
| `role_assignments` | RoleAssignment | A subject assigned to a role. |
| `person_assignments` | PersonAssignment | A subject assigned to one person, with its due date. |
| `step_reads` | StepRead | A person reading a step, kept as an audit trail. |
| `quiz_attempts` | QuizAttempt | One finished quiz attempt with its answers, score and result. |
| `policy_versions` | PolicyVersion | One published version of a policy with the text people signed. |
| `signatures` | Signature | A person signing one version of a policy. |
| `events` | Event | One line of the append-only activity log. |
| `notifications` | Notification | One email in the outbox, with its send status. |

## Load it

```sh
# SQLite
sqlite3 training_manual.db < schema.sql && sqlite3 training_manual.db < seed.sql
# PostgreSQL
createdb training_manual && psql -v ON_ERROR_STOP=1 -d training_manual -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Assignments are stored per person, with their own due date.** R1 assigns a role subject to everyone with the role, now and later, and keeps existing assignments when a role assignment is removed. So role_assignments records the rule and person_assignments the result, one row per subject and person with assigned_at and due_on. Section 7 can move one person's due date when a re-signing version is published, which a computed due date could not do.
- **Signatures point at the exact policy version.** Section 7 says every signature shows the exact text of the version signed. policy_versions keeps each published version's full text, keyed by subject and version, and signatures has a two-column foreign key to it, so a signature can never name a version that was not published. Signatures, step reads and quiz attempts are append-only (R9).
- **Quiz options are a child table, the answer is a position.** Section 5 gives each question 2 to 5 options and a correct option. Options are a child table keyed by question and position (1 to 5), and correct_option stores the position, so renaming an option does not break the answer key. The 2-option minimum counts rows, so it is an app rule.
- **Version only on policies.** Section 5 gives subjects a version for policies. A CHECK keeps version empty on processes and at least 1 on policies that have one; publishing a policy for the first time makes it version 1 (section 7). pass_mark is an optional percent from 0 to 100.
- **Steps are soft-deleted.** Section 5 says a deleted step leaves the reader and the progress count, but its reads stay in history under its title. deleted_at marks it instead of removing the row, so step_reads keeps a valid foreign key and the training record stays an audit trail. created_at lets the app count steps added later as unread (R5).
- **Progress is computed, not stored.** Section 6 derives a status (Completed, Overdue, Needs signature, In progress, Not started) and a percent from reads, attempts and signatures, the same way everywhere (R2). There is no status column on person_assignments, because a re-signing version or a new step changes it without anyone touching the assignment.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Training Manual blueprint](https://personalsoftwarefactory.com/blueprints/training-manual), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/training-manual.md](../../blueprints/training-manual.md).
