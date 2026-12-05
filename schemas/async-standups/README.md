# Async standup app database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/async-standups . Free to copy and adapt (MIT). -->

Twelve tables. check_ins carries the design: one row per member, standup and report date, with the prompt, due and close instants computed once in the member's schedule zone and stored in UTC, so a clock change never moves an old deadline. answers copy the question text so questions stay editable, and blockers live in their own table with a partial unique index that allows one open blocker per person per standup.

- 12 tables, 9 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 303 seed rows from the blueprint
- The blueprint's test build passed 32 of 32 acceptance checks

Files: [schema.sql](schema.sql) (12 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/async-standups

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  people {
    TEXT id PK
    TEXT email UK
  }
  standups {
    TEXT id PK
    TEXT created_by FK
  }
  standup_days {
    TEXT standup_id PK, FK
    INTEGER weekday PK
  }
  questions {
    TEXT id PK
    TEXT standup_id FK
  }
  question_options {
    TEXT question_id PK, FK
    INTEGER position PK
  }
  members {
    TEXT id PK
    TEXT standup_id FK
    TEXT person_id FK
  }
  check_ins {
    TEXT id PK
    TEXT standup_id FK
    TEXT person_id FK
    TEXT nudged_by FK
  }
  answers {
    TEXT id PK
    TEXT check_in_id FK
    TEXT question_id FK
  }
  blockers {
    TEXT id PK
    TEXT standup_id FK
    TEXT person_id FK
    TEXT opened_check_in_id FK
    TEXT resolved_by FK
    TEXT resolved_check_in_id FK
  }
  out_of_office {
    TEXT id PK
    TEXT person_id FK
  }
  notifications {
    TEXT id PK
    TEXT standup_id FK
    TEXT person_id FK
    TEXT check_in_id FK
  }
  summary_runs {
    TEXT id PK
    TEXT standup_id FK
  }
  people ||--o{ standups : "created_by"
  standups ||--o{ standup_days : "standup_id"
  standups ||--o{ questions : "standup_id"
  questions ||--o{ question_options : "question_id"
  standups ||--o{ members : "standup_id"
  people ||--o{ members : "person_id"
  standups ||--o{ check_ins : "standup_id"
  people ||--o{ check_ins : "person_id"
  people |o--o{ check_ins : "nudged_by"
  check_ins ||--o{ answers : "check_in_id"
  questions ||--o{ answers : "question_id"
  standups ||--o{ blockers : "standup_id"
  people ||--o{ blockers : "person_id"
  check_ins ||--o{ blockers : "opened_check_in_id"
  people |o--o{ blockers : "resolved_by"
  check_ins |o--o{ blockers : "resolved_check_in_id"
  people ||--o{ out_of_office : "person_id"
  standups ||--o{ notifications : "standup_id"
  people |o--o{ notifications : "person_id"
  check_ins |o--o{ notifications : "check_in_id"
  standups ||--o{ summary_runs : "standup_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | A person on the team, with their time zone and admin flag. |
| `standups` | Standup | One standup with its schedule, reminder, summary time and Slack webhook. |
| `standup_days` | child table of Standup | One ISO weekday a standup runs on. |
| `questions` | Question | One question on a standup's form, in position order. |
| `question_options` | child table of Question | One option of a choice question, in button order. |
| `members` | Member | A person's place in a standup, with the reports, manager and email summary flags. |
| `check_ins` | CheckIn | One member's check-in for one standup and report date, with its stored instants and status. |
| `answers` | Answer | One answer to one question in a check-in, with a copy of the question text. |
| `blockers` | Blocker | One blocker a person reported in a standup, open until resolved. |
| `out_of_office` | OutOfOffice | One out-of-office period of a person, inclusive report dates. |
| `notifications` | Notification | One outgoing email or Slack post in the outbox. |
| `summary_runs` | SummaryRun | One daily summary already sent for a standup and report date. |

## Load it

```sh
# SQLite
sqlite3 async_standups.db < schema.sql && sqlite3 async_standups.db < seed.sql
# PostgreSQL
createdb async_standups && psql -v ON_ERROR_STOP=1 -d async_standups -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Check-in instants are stored, not recalculated.** Section 6 computes prompt_at, due_at and closes_at once, with the time zone database for the report date, and never recalculates them. Storing them in UTC on check_ins lets the job, the feed and Insights compare against now with plain SQL. Code that stores one offset per person gets the week of Mon 26 Oct 2026 wrong, when London is four hours ahead of New York instead of five.
- **Unique keys make the job safe to repeat.** Section 13 says running the job twice creates nothing new because of the unique keys on CheckIn and SummaryRun. check_ins is UNIQUE on (standup_id, person_id, report_date) and summary_runs on (standup_id, report_date), so a second run, or two at once, fails the insert instead of sending a second prompt or summary.
- **One open blocker is a partial unique index.** R10 allows at most one open blocker per person per standup, enforced with a unique key. A plain UNIQUE would also forbid a second resolved blocker, so the index covers only rows WHERE status = 'open'. The build test found a gap here: R10 covered a blocker resolved after the form loaded but not one opened meanwhile; the index is what makes the second case fail safely.
- **Answers copy the question text and kind.** Section 5 lets a question's text, required flag and options change after it has answers, because each answer keeps its own copy. answers.question_text and answers.kind are copied on save, so the feed, the export and the Last time line show what the person was actually asked. A blocker answer stores its section 8 text ("Blocked: ...") in text and the action in blocker_action. The build test found the seed didn't say what text a blocker answer stores; it is now the section 8 text.
- **Days and options are child tables.** Standup.days and Question.options are lists in the spec. standup_days stores one ISO weekday per row with a 1 to 7 CHECK, and question_options one label per row with a unique index on LOWER(label), which enforces R3's "different options, compared ignoring case" in the database. The counts (at least one day, 2 to 6 options) are cross-row rules and stay in the app. The build test found "different" options didn't say whether Good and good differ; they are compared trimmed and ignoring case.
- **Outbox rows outlive deleted check-ins.** R4 deletes a removed member's open, unsubmitted check-ins, and section 5 says the notification row stays with check_in_id cleared. ON DELETE SET NULL on notifications.check_in_id does exactly that. The build test found that nothing said what happened to those outbox rows; this is the fix.
- **The spec's "to" column is to_address.** Notification has a field named to, which is a reserved word in PostgreSQL and would need quoting everywhere. It is stored as to_address with the same meaning: an email address, or "Slack: <standup name>" for a Slack post.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Async Standups blueprint](https://personalsoftwarefactory.com/blueprints/async-standups), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/async-standups.md](../../blueprints/async-standups.md).
