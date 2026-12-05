# Applicant tracking system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/hiring-pipeline . Free to copy and adapt (MIT). -->

Thirteen tables. Applications carry the design: one row per candidate per role, with a stage from a fixed list, the stage it closed from, a reject reason that exists only while rejected, consent from the careers form and a private withdraw token. Interviews hold one scorecard per interviewer, and ratings sit in their own table keyed by scorecard and role attribute, so the app can show feedback without ever turning it into a score.

- 13 tables, 4 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-05
- 56 seed rows from the blueprint
- The blueprint's test build passed 29 of 29 acceptance checks

Files: [schema.sql](schema.sql) (13 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/hiring-pipeline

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
  roles {
    TEXT id PK
    TEXT hiring_manager_id FK
  }
  role_attributes {
    TEXT id PK
    TEXT role_id FK
  }
  candidates {
    TEXT id PK
  }
  applications {
    TEXT id PK
    TEXT candidate_id FK
    TEXT role_id FK
    TEXT withdraw_token UK
  }
  interviews {
    TEXT id PK
    TEXT application_id FK
    TEXT created_by FK
  }
  scorecards {
    TEXT id PK
    TEXT interview_id FK
    TEXT interviewer_id FK
  }
  attribute_ratings {
    TEXT scorecard_id PK, FK
    TEXT attribute_id PK, FK
  }
  notes {
    TEXT id PK
    TEXT application_id FK
    TEXT author_id FK
  }
  events {
    TEXT id PK
    TEXT application_id FK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT application_id FK
  }
  apply_attempts {
    TEXT id PK
  }
  people |o--o{ roles : "hiring_manager_id"
  roles ||--o{ role_attributes : "role_id"
  candidates ||--o{ applications : "candidate_id"
  roles ||--o{ applications : "role_id"
  applications ||--o{ interviews : "application_id"
  people |o--o{ interviews : "created_by"
  interviews ||--o{ scorecards : "interview_id"
  people ||--o{ scorecards : "interviewer_id"
  scorecards ||--o{ attribute_ratings : "scorecard_id"
  role_attributes ||--o{ attribute_ratings : "attribute_id"
  applications ||--o{ notes : "application_id"
  people ||--o{ notes : "author_id"
  applications |o--o{ events : "application_id"
  people |o--o{ events : "actor_id"
  people |o--o{ notifications : "person_id"
  applications |o--o{ notifications : "application_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | A member of the hiring team who can sign in. |
| `settings` | Settings | The single row with the company name, privacy notice and version, retention days and rejection template. |
| `roles` | Role | A job with its hiring manager, location, description and status. |
| `role_attributes` | RoleAttribute | One scorecard criterion of a role, in display order. |
| `candidates` | Candidate | A person who applied or was added, matched by email. |
| `applications` | Application | One candidate for one role, with its stage, source, consent and close details. |
| `interviews` | Interview | A scheduled screen or interview on an application. |
| `scorecards` | Scorecard | One interviewer feedback form for one interview. |
| `attribute_ratings` | AttributeRating | One 1 to 4 rating, or Not assessed, for one attribute on a scorecard. |
| `notes` | Note | An internal comment on an application, hidden from interviewers. |
| `events` | Event | One line of the append-only activity log, with no candidate personal data. |
| `notifications` | Notification | One email in the outbox, with its send status and attempts. |
| `apply_attempts` | ApplyAttempt | One accepted careers-form submission, keyed by a hash of the IP, for the rate limit. |

## Load it

```sh
# SQLite
sqlite3 hiring_pipeline.db < schema.sql && sqlite3 hiring_pipeline.db < seed.sql
# PostgreSQL
createdb hiring_pipeline && psql -v ON_ERROR_STOP=1 -d hiring_pipeline -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **One application per candidate per role.** Section 5 and R3 allow one application per candidate per role, so applications has UNIQUE (candidate_id, role_id); applying again creates nothing. Candidates are matched by lowercased email, unique among candidates that are not anonymized, which is a partial unique index so anonymized rows with a cleared email never collide.
- **The stage decides which close fields are set.** Section 6 sets closed_at on hire, reject and withdraw and clears it on reopen, and Reject requires a reason that Reopen clears. Table checks make closed_at present exactly in the three final stages, the reject reason present exactly while rejected, and stage_before_close present for rejected and withdrawn. Moving one stage at a time (R6) and the Offer gate (R7) are cross-row rules left to the app.
- **Ratings are their own table, and no score is stored.** Each scorecard rates the role's 3 to 6 attributes 1 to 4 or Not assessed, so attribute_ratings is keyed by scorecard and attribute with a nullable rating (NULL means Not assessed). Section 7 says the app never combines ratings into a score, so there is no total or average column. An attribute that has ratings can be renamed but not removed, which the build test found was unspecified.
- **Anonymization clears fields, so some required fields are nullable.** R14 clears a candidate's email, phone and link, an application's answer and close note, interview locations and scorecard takeaways. Those columns are nullable with length checks, and the form rules (answer required on the careers form, location required when scheduling, takeaways required to submit) stay in the app. The build test found applications had no field to mark this, and anonymized_at was added.
- **A submitted scorecard always has a recommendation.** Section 7 makes the recommendation required to submit with no default, and No decision is an explicit value. A table check requires a recommendation and submitted_at whenever status is submitted, and no submitted_at otherwise. One scorecard per interviewer per interview is UNIQUE (interview_id, interviewer_id).
- **Role titles are unique only among roles that are not closed.** Section 5 makes a title unique ignoring case among roles that are not closed, so a closed Product Designer role does not block a new one. A partial unique index on LOWER(title) WHERE status <> 'closed' does exactly that. An open role also needs a hiring manager and an opened_at, which a table check enforces.
- **The digest stores a timestamp, the outbox counts attempts.** The build test found that the digest stored only the date of its last run, while listing applications received since the previous digest needs the time, and that retries had nothing to count. settings.last_digest_at is a timestamp and notifications.attempts counts send attempts, with retries stopping at 5.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Hiring Pipeline blueprint](https://personalsoftwarefactory.com/blueprints/hiring-pipeline), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/hiring-pipeline.md](../../blueprints/hiring-pipeline.md).
