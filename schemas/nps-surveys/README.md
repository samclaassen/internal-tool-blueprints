# NPS survey system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/nps-surveys . Free to copy and adapt (MIT). -->

Eleven tables. responses carries the design: one response per survey send through a unique send_id, a score CHECKed from 0 to 10, a category CHECKed against the score, and the plan and account owner copied from the contact at the first click so past segment reports never move. Each detractor response gets exactly one follow-up, with notes as append-only child rows. Tags are a join table of tag ids, so renaming a tag keeps it on its responses.

- 11 tables, 7 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-05
- 11 seed rows from the blueprint
- The blueprint's test build passed 17 of 17 acceptance checks

Files: [schema.sql](schema.sql) (11 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/nps-surveys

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
  contacts {
    TEXT id PK
    TEXT email UK
    TEXT account_owner_id FK
  }
  survey_sends {
    TEXT id PK
    TEXT contact_id FK
    TEXT token UK
  }
  responses {
    TEXT id PK
    TEXT send_id FK, UK
    TEXT contact_id FK
    TEXT account_owner_id FK
  }
  tags {
    TEXT id PK
    TEXT name UK
  }
  response_tags {
    TEXT response_id PK, FK
    TEXT tag_id PK, FK
  }
  follow_ups {
    TEXT id PK
    TEXT response_id FK, UK
    TEXT owner_id FK
  }
  follow_up_notes {
    TEXT id PK
    TEXT follow_up_id FK
    TEXT by FK
  }
  events {
    TEXT id PK
  }
  notifications {
    TEXT id PK
  }
  people |o--o{ contacts : "account_owner_id"
  contacts ||--o{ survey_sends : "contact_id"
  survey_sends ||--o| responses : "send_id"
  contacts ||--o{ responses : "contact_id"
  people |o--o{ responses : "account_owner_id"
  responses ||--o{ response_tags : "response_id"
  tags ||--o{ response_tags : "tag_id"
  responses ||--o| follow_ups : "response_id"
  people ||--o{ follow_ups : "owner_id"
  follow_ups ||--o{ follow_up_notes : "follow_up_id"
  people ||--o{ follow_up_notes : "by"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The one row of survey settings: question, sending time and limits, throttle, internal domain and the sending switch. |
| `people` | Person | An admin or member who signs in and can own accounts and follow-ups. |
| `contacts` | Contact | A customer who can be surveyed, with plan, account owner and survey and unsubscribe state. |
| `survey_sends` | SurveySend | One survey email to one contact, with the token its score links carry. |
| `responses` | Response | One answer to one survey email: score, category, comment and the segment copied at the first click. |
| `tags` | Tag | A comment theme with a unique name. |
| `response_tags` | join table | A tag applied to a response; stores the response's list of tag ids. |
| `follow_ups` | FollowUp | The follow-up on one detractor response, with its owner, status and due date. |
| `follow_up_notes` | child table of FollowUp | One append-only note on a follow-up, with who wrote it and when. |
| `events` | Event | An append-only record of one change, including each day's send. |
| `notifications` | Notification | One email in the outbox, with headers such as List-Unsubscribe and its delivery status. |

## Load it

```sh
# SQLite
sqlite3 nps_surveys.db < schema.sql && sqlite3 nps_surveys.db < seed.sql
# PostgreSQL
createdb nps_surveys && psql -v ON_ERROR_STOP=1 -d nps_surveys -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **The category is stored, and checked against the score.** Section 6 fixes the categories: 9 and 10 promoters, 7 and 8 passives, 0 to 6 detractors, and R2 says they are calculated the same way everywhere. category is stored so NPS is a plain count, and a CHECK ties it to the score, so a changed score cannot leave a stale category behind. NPS itself is computed per query, never stored.
- **One response per send, one follow-up per response.** R1 allows at most one response per send, so responses.send_id is UNIQUE. R5 cancels a follow-up when the score rises to 7 or more and reopens it if the score falls back, so follow_ups.response_id is UNIQUE and the row is updated rather than recreated. The build test found nothing said whether a reopened follow-up gets a new due date or a second alert; it keeps its due date and sends no second email, which a single row per response makes natural.
- **Plan and owner are copied onto the response.** Section 5 copies plan and account_owner_id from the contact at the first click, and section 13 says a contact who changes plan keeps the old plan on past responses, so segment reports never move. The two columns duplicate contact data on purpose; reading them through the contact would rewrite last month's NPS by plan whenever someone upgrades.
- **Tags are a join table of tag ids.** The build test found Response.tags had no stated form. It is a list of Tag ids, so renaming a tag keeps it on its responses; here that list is the response_tags join table with a composite primary key, which also stops the same tag being applied twice. Theme counts (R7) are a GROUP BY on it.
- **Notes are append-only rows.** FollowUp.notes is a list of { at, by, text }, and R6 says notes are never edited or deleted. Each note is a follow_up_notes row with those three columns, by being a foreign key to people, so the history of a follow-up is a plain ordered query. The build test found R6 did not say whether every change needs a note; it does, so the app writes a note row with every status change. Both engines accept by and text as column names, so the spec names are kept.
- **Unsubscribe has a reason, and held sends still count.** The build test found bounced contacts were unsubscribed with a reason but Contact had no reason field; unsubscribe_reason now exists, and a CHECK allows it only alongside unsubscribed_at. It also found held surveys were unclear: they count as surveyed and are never released, so survey_sends and notifications both have a held status and last_surveyed_at is set for them.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [NPS Surveys blueprint](https://personalsoftwarefactory.com/blueprints/nps-surveys), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/nps-surveys.md](../../blueprints/nps-surveys.md).
