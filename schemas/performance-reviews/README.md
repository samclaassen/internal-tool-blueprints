# Performance review system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/performance-reviews . Free to copy and adapt (MIT). -->

Eleven tables. Reviews carry the design: one row per employee per cycle, with the manager fixed at launch, separate self and manager statuses, the overall rating copied in only when the manager submits, and a calibrated rating that needs a reason. Answers are one row per question per section, and template questions are a child table whose question with id overall is the overall rating.

- 11 tables, 1 index
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-05
- 32 seed rows from the blueprint
- The blueprint's test build passed 17 of 17 acceptance checks

Files: [schema.sql](schema.sql) (11 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/performance-reviews

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  settings {
    TEXT key PK
  }
  people {
    TEXT id PK
    TEXT email UK
    TEXT manager_id FK
  }
  templates {
    TEXT id PK
  }
  template_questions {
    TEXT template_id PK, FK
    TEXT id PK
  }
  cycles {
    TEXT id PK
    TEXT template_id FK
  }
  reviews {
    TEXT id PK
    TEXT cycle_id FK
    TEXT employee_id FK
    TEXT manager_id FK
  }
  answers {
    TEXT id PK
    TEXT review_id FK
    TEXT author_id FK
  }
  peer_requests {
    TEXT id PK
    TEXT review_id FK
    TEXT peer_id FK
    TEXT decided_by FK
  }
  events {
    TEXT id PK
    TEXT actor FK
  }
  notifications {
    TEXT id PK
  }
  reminders_sent {
    TEXT cycle_id PK, FK
    TEXT step PK
    DATE due_date PK
    TEXT reminder_day PK
    TEXT person_id PK, FK
  }
  people |o--o{ people : "manager_id"
  templates ||--o{ template_questions : "template_id"
  templates ||--o{ cycles : "template_id"
  cycles ||--o{ reviews : "cycle_id"
  people ||--o{ reviews : "employee_id"
  people ||--o{ reviews : "manager_id"
  reviews ||--o{ answers : "review_id"
  people ||--o{ answers : "author_id"
  reviews ||--o{ peer_requests : "review_id"
  people ||--o{ peer_requests : "peer_id"
  people |o--o{ peer_requests : "decided_by"
  people |o--o{ events : "actor"
  cycles ||--o{ reminders_sent : "cycle_id"
  people ||--o{ reminders_sent : "person_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Setting | One company setting per row, such as the company name and time zone. |
| `people` | Person | Someone in the company, with their manager, team, start date and pronouns. |
| `templates` | Template | A named review form. |
| `template_questions` | child table of Template | One question of a template, with its kind, audience and whether it is required. |
| `cycles` | Cycle | A review cycle with its cutoff, due dates, release date and peer-sharing setting. |
| `reviews` | Review | One employee in one cycle, with self and manager status, ratings, release and acknowledgement. |
| `answers` | Answer | One answer, text or rating, to one question in one section of a review. |
| `peer_requests` | PeerRequest | A peer proposed for a review, with the manager decision and the peer response. |
| `events` | Event | One line of the append-only activity log. |
| `notifications` | Notification | One email in the outbox, with its send status. |
| `reminders_sent` | ReminderSent | A reminder already sent, so each goes out at most once. |

## Load it

```sh
# SQLite
sqlite3 performance_reviews.db < schema.sql && sqlite3 performance_reviews.db < seed.sql
# PostgreSQL
createdb performance_reviews && psql -v ON_ERROR_STOP=1 -d performance_reviews -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Template questions are a child table, and overall is a fixed id.** Section 5 gives a template a list of questions, each with an id, text, kind, audience and required flag. They are a child table keyed by template and question id, because the build test found the overall rating question and Review.overall_rating were never linked; the spec now says every template has the question with id overall (rating, manager, required), which a CHECK enforces on that row.
- **The overall rating is copied only on manager submit.** Section 5 keeps a draft overall rating as an answer that only the manager sees and copies it to reviews.overall_rating when the manager submits. A CHECK ties overall_rating to manager_status = submitted, so reopening the manager review, which clears the rating, cannot leave a stale one behind. A calibrated rating needs a reason of 10 to 500 characters (R6).
- **Release and acknowledgement follow the manager section.** Section 7 releases only reviews whose manager section is submitted, and acknowledgement happens after release, once, with an optional comment of up to 1,000 characters. CHECKs make released_at need a submitted manager section and acknowledged_at need released_at; an empty comment is stored as NULL, as the spec says.
- **One active cycle at a time.** Section 7 refuses a launch while another cycle is active. A partial unique index on status WHERE status = 'active' allows any number of draft and closed cycles but only one active one. Launch also needs every date, in order, which table CHECKs enforce once the cycle leaves draft.
- **Peer requests keep their reason and decider.** Section 5 requires a reason of 1 to 500 characters for declined, peer_declined and cancelled requests, and only the manager on the review decides. CHECKs require the reason and decided_by for those statuses. UNIQUE (review_id, peer_id) also stops a declined peer from being proposed again. The build test found that decline reasons had no length and that the decision rules were missing; both are now in the spec.
- **The reminder log is the idempotency key.** R9 sends each reminder at most once per cycle, step, due date, reminder day and person, so those five columns are the primary key of reminders_sent and a second run of the job fails to insert a duplicate. The spec names the reminder-day field when, a reserved word in both engines, so it is reminder_day here.
- **Settings are key and value rows; sessions are left out.** Section 5 says Setting holds the company settings and the development clock offset without naming fields, so settings is a key and value table rather than columns made up here. Session is named but has no fields in the spec, so it is not a table here; use your sign-in library session table.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Performance Reviews blueprint](https://personalsoftwarefactory.com/blueprints/performance-reviews), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/performance-reviews.md](../../blueprints/performance-reviews.md).
