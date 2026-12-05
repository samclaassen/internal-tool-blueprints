# Editorial calendar database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/content-calendar . Free to copy and adapt (MIT). -->

Seven tables. pieces carries the design: one row per piece of content with its status, publish date, reviewer and approval, plus two date columns that remember which publish date a reminder or overdue notice was already sent for. Table CHECKs keep the approval present exactly while a piece is scheduled or published, and overdue is computed from the date and status, never stored.

- 7 tables, 7 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 37 seed rows from the blueprint
- The blueprint's test build passed 27 of 27 acceptance checks

Files: [schema.sql](schema.sql) (7 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/content-calendar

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
    TEXT default_reviewer_id FK
  }
  channels {
    TEXT id PK
  }
  campaigns {
    TEXT id PK
    TEXT created_by FK
  }
  pieces {
    TEXT id PK
    TEXT channel_id FK
    TEXT owner_id FK
    TEXT campaign_id FK
    TEXT reviewer_id FK
    TEXT approved_by FK
    TEXT created_by FK
  }
  activities {
    TEXT id PK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT piece_id FK
  }
  people ||--o{ settings : "default_reviewer_id"
  people ||--o{ campaigns : "created_by"
  channels ||--o{ pieces : "channel_id"
  people ||--o{ pieces : "owner_id"
  campaigns |o--o{ pieces : "campaign_id"
  people |o--o{ pieces : "reviewer_id"
  people |o--o{ pieces : "approved_by"
  people ||--o{ pieces : "created_by"
  people |o--o{ activities : "actor_id"
  people ||--o{ notifications : "person_id"
  pieces |o--o{ notifications : "piece_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | A writer or editor on the content team. |
| `settings` | Settings | The single row with the team time zone, default reviewer and last digest date. |
| `channels` | Channel | A place content is published, with its calendar color. |
| `campaigns` | Campaign | A named date range that groups pieces. |
| `pieces` | Piece | One piece of content with its status, publish date and review state. |
| `activities` | Activity | One append-only log entry for a piece. |
| `notifications` | Notification | One in-app notification, also sent by email. |

## Load it

```sh
# SQLite
sqlite3 content_calendar.db < schema.sql && sqlite3 content_calendar.db < seed.sql
# PostgreSQL
createdb content_calendar && psql -v ON_ERROR_STOP=1 -d content_calendar -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **The approval is tied to the status.** R1 makes an editor's approval the only way into Scheduled, and section 6 clears it on Reopen and Request changes. A CHECK requires approved_by and approved_at exactly when the status is scheduled or published. The rule that nobody approves their own piece (R3) is not a CHECK, because the owner may change after approval: an editor can take over a scheduled piece.
- **Reminders remember the date they were for.** R11 and R12 send one due-soon reminder and one overdue notice per publish date. reminded_for and overdue_notified_for store that date; moving a piece clears them (R10), so the daily job reminds again for the new date. This also makes the job safe to run twice on the same day.
- **Overdue is not a column.** Section 5 says overdue is computed from publish_on, today and status (R12): a date before today on anything not published, including scheduled pieces nobody marked published. Storing it would be wrong every morning until a job rewrote it, and the flag must disappear the moment a piece is published or moved.
- **Pieces past writing keep a date and a draft link.** R8 refuses to unschedule a piece in review or scheduled, and R4 needs a draft link to send for review. R7 then refuses edits to in-review and scheduled pieces, and published pieces can't be edited. CHECKs require publish_on and draft_url for every status after writing. The build test found that a piece in review or scheduled could still be edited without another review; R7 now refuses that, so the draft link can't be removed after submission.
- **Activity outlives deleted ideas.** Deleting an idea writes a deleted activity with the title (section 6), and activity rows are never deleted (R17). activities.piece_id is therefore a plain column, not a foreign key, so the log survives the piece. Notifications about a deleted idea keep their text and lose only the link (ON DELETE SET NULL).
- **Names unique ignoring case.** Channel names (up to 30 characters) and campaign names (up to 80) are unique ignoring case in section 5. Unique indexes on LOWER(name) enforce it on both engines, so Blog and blog can't both exist.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Content Calendar blueprint](https://personalsoftwarefactory.com/blueprints/content-calendar), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/content-calendar.md](../../blueprints/content-calendar.md).
