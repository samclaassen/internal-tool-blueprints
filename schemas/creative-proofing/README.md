# Proofing and approval software database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/creative-proofing . Free to copy and adapt (MIT). -->

Ten tables. decisions carries the design: one row per version and reviewer, pending until that reviewer approves or asks for changes, so a new version starts a clean round while every earlier decision stays on record. An asset's status is never stored; it is worked out from the decisions of active reviewers on the highest-numbered version. Staff and outside reviewers share one asset_reviewers table, with a CHECK that gives outside reviewers a name, an email and a link token and staff only a person.

- 10 tables, 4 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-19
- 42 seed rows from the blueprint
- The blueprint's test build passed 23 of 23 acceptance checks

Files: [schema.sql](schema.sql) (10 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/creative-proofing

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
  projects {
    TEXT id PK
  }
  assets {
    TEXT id PK
    TEXT project_id FK
    TEXT owner_id FK
  }
  versions {
    TEXT id PK
    TEXT asset_id FK
    TEXT storage_key UK
    TEXT uploaded_by FK
  }
  asset_reviewers {
    TEXT id PK
    TEXT asset_id FK
    TEXT person_id FK
    TEXT token UK
  }
  decisions {
    TEXT id PK
    TEXT version_id FK
    TEXT reviewer_id FK
  }
  comments {
    TEXT id PK
    TEXT version_id FK
    TEXT author_person_id FK
    TEXT author_reviewer_id FK
    TEXT resolved_by FK
  }
  events {
    TEXT id PK
  }
  notifications {
    TEXT id PK
  }
  projects ||--o{ assets : "project_id"
  people ||--o{ assets : "owner_id"
  assets ||--o{ versions : "asset_id"
  people ||--o{ versions : "uploaded_by"
  assets ||--o{ asset_reviewers : "asset_id"
  people |o--o{ asset_reviewers : "person_id"
  versions ||--o{ decisions : "version_id"
  asset_reviewers ||--o{ decisions : "reviewer_id"
  versions ||--o{ comments : "version_id"
  people |o--o{ comments : "author_person_id"
  asset_reviewers |o--o{ comments : "author_reviewer_id"
  people |o--o{ comments : "resolved_by"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The one row of company settings: name, staff email domain, time zone and reminder time. |
| `people` | Person | A staff member with an account, an admin or a member. |
| `projects` | Project | A group of assets, usually one client job. |
| `assets` | Asset | One thing being reviewed, with its owner and approved and archived times. |
| `versions` | Version | One uploaded file of an asset, numbered per asset, with its due date. |
| `asset_reviewers` | AssetReviewer | A staff member or an outside person who must review one asset, with a link token for outside reviewers. |
| `decisions` | Decision | One reviewer's pending, approved or changes requested decision on one version, with reminder markers. |
| `comments` | Comment | A shared, numbered comment or an internal note on one version, with an optional pin or page. |
| `events` | Event | An append-only record of one change. |
| `notifications` | Notification | One email in the outbox, with its delivery status. |

## Load it

```sh
# SQLite
sqlite3 creative_proofing.db < schema.sql && sqlite3 creative_proofing.db < seed.sql
# PostgreSQL
createdb creative_proofing && psql -v ON_ERROR_STOP=1 -d creative_proofing -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Status is worked out, not stored.** Section 6 of the spec defines the status from the current version and the decisions of active reviewers: changes requested wins, all approved means Approved, otherwise In review. Storing it would let it drift every time a reviewer is added, removed or deactivated (R10), so only approved_at is stored, for the approval summary and the approved email. The first example query computes the status in plain SQL.
- **One decision row per version and reviewer.** Uploading a version creates a pending decision for every active reviewer (section 7), so decisions is unique on version and reviewer and a new round never overwrites the last one. That is what lets the export in section 12 list every decision on every version, and lets R4 refuse a decision on an older version. A CHECK ties decided_at to every value except pending.
- **Staff and outside reviewers in one table.** Both kinds decide and comment the same way, so one asset_reviewers table holds them, with kind internal or external. A table-level CHECK requires a person for internal reviewers and a name, email and token of at least 32 characters for external ones. Partial unique indexes allow a person or email only once among an asset's active reviewers (R3), while a removed reviewer added again gets a new row and a new token.
- **Removing a reviewer keeps their history.** Remove reviewer sets removed_at instead of deleting the row, because R3 says a removed reviewer's decisions stay in history and the export includes them. Status queries filter on removed_at IS NULL. The app deletes only the removed reviewer's pending decision on the current version.
- **Comments carry their own numbering and placement rules.** R7 numbers shared comments per version and never numbers or pins internal notes, so number is unique per version and CHECKs tie number to shared visibility and keep internal notes unpinned and written by staff. A comment has exactly one author, a person or an asset reviewer, enforced with a CHECK. Pin coordinates are whole percentages from 0 to 100 and come as a pair; whether a pin or page suits the file type spans two tables, so it stays an app rule.
- **Reminders are markers on the decision.** Section 10 sends each reminder once per reviewer and version, so decisions holds reminded_due_soon_at and reminded_overdue_at, and a job run twice finds them set and sends nothing. versions.due_set_at records when the due date was last set, because no due-tomorrow reminder goes out when the date was set on or after the day before it; changing the due date clears both markers.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Creative Proofing blueprint](https://personalsoftwarefactory.com/blueprints/creative-proofing), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/creative-proofing.md](../../blueprints/creative-proofing.md).
