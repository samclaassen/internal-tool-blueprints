# Knowledge base database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/knowledge-base . Free to copy and adapt (MIT). -->

Fifteen tables. The design is carried by cards, which hold one question, one owner and a review interval, plus card_versions for every publish and flags for reports that a card is wrong. Whether a card is Verified is never stored: it is computed from the owner, open flags, the edit state and the review date, so it can't go stale. Alternate questions and tags are child tables with a position column whose range caps them at 5 and 8 per card.

- 15 tables, 5 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 126 seed rows from the blueprint
- The blueprint's test build passed 31 of 31 acceptance checks

Files: [schema.sql](schema.sql) (15 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/knowledge-base

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  settings {
    INTEGER id PK
  }
  teams {
    TEXT id PK
  }
  people {
    TEXT id PK
    TEXT email UK
    TEXT team_id FK
    TEXT slack_user_id UK
  }
  collections {
    TEXT id PK
  }
  collection_teams {
    TEXT collection_id PK, FK
    TEXT team_id PK, FK
  }
  collection_editors {
    TEXT collection_id PK, FK
    TEXT person_id PK, FK
  }
  cards {
    TEXT id PK
    INTEGER number UK
    TEXT collection_id FK
    TEXT owner_id FK
    TEXT verified_by FK
    TEXT needs_verification_by FK
    TEXT created_by FK
    TEXT updated_by FK
    TEXT archived_by FK
  }
  card_questions {
    TEXT card_id PK, FK
    INTEGER position PK
  }
  card_tags {
    TEXT card_id PK, FK
    INTEGER position PK
  }
  card_versions {
    TEXT id PK
    TEXT card_id FK
    TEXT author_id FK
  }
  flags {
    TEXT id PK
    TEXT card_id FK
    TEXT person_id FK
    TEXT resolved_by FK
  }
  follows {
    TEXT card_id PK, FK
    TEXT person_id PK, FK
  }
  card_events {
    TEXT id PK
    TEXT card_id FK
    TEXT actor_id FK
  }
  search_logs {
    TEXT id PK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT card_id FK
  }
  teams ||--o{ people : "team_id"
  collections ||--o{ collection_teams : "collection_id"
  teams ||--o{ collection_teams : "team_id"
  collections ||--o{ collection_editors : "collection_id"
  people ||--o{ collection_editors : "person_id"
  collections ||--o{ cards : "collection_id"
  people |o--o{ cards : "owner_id"
  people |o--o{ cards : "verified_by"
  people |o--o{ cards : "needs_verification_by"
  people ||--o{ cards : "created_by"
  people ||--o{ cards : "updated_by"
  people |o--o{ cards : "archived_by"
  cards ||--o{ card_questions : "card_id"
  cards ||--o{ card_tags : "card_id"
  cards ||--o{ card_versions : "card_id"
  people ||--o{ card_versions : "author_id"
  cards ||--o{ flags : "card_id"
  people ||--o{ flags : "person_id"
  people |o--o{ flags : "resolved_by"
  cards ||--o{ follows : "card_id"
  people ||--o{ follows : "person_id"
  cards ||--o{ card_events : "card_id"
  people |o--o{ card_events : "actor_id"
  people ||--o{ notifications : "person_id"
  cards ||--o{ notifications : "card_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The one row holding the company name, the team time zone and when the daily job last ran. |
| `teams` | Team | A team; each person belongs to one, and collections can be limited to teams. |
| `people` | Person | A person who can sign in, with their team, admin flag, active flag and Slack user ID. |
| `collections` | Collection | A group of cards visible to everyone or to chosen teams. |
| `collection_teams` | CollectionTeam | A team that can see a collection whose visibility is teams. |
| `collection_editors` | CollectionEditor | A person who can create and edit cards in a collection. |
| `cards` | Card | One question and its answer, with its owner, review interval, last verification and status. |
| `card_questions` | child table of Card | One alternate phrasing of a card's question, in display order. |
| `card_tags` | child table of Card | One tag on a card, in display order. |
| `card_versions` | CardVersion | A published version of a card, written on every publish and never changed. |
| `flags` | Flag | A report that a card is wrong, open until verifying, archiving or withdrawing resolves it. |
| `follows` | Follow | A person following a card to hear about new versions. |
| `card_events` | CardEvent | One action on a card, append-only, shown as the card's Activity. |
| `search_logs` | SearchLog | One submitted search: the terms, the number of results and the time, never who searched. |
| `notifications` | Notification | One email in the outbox with its kind, recipient, status and send attempts. |

## Load it

```sh
# SQLite
sqlite3 knowledge_base.db < schema.sql && sqlite3 knowledge_base.db < seed.sql
# PostgreSQL
createdb knowledge_base && psql -v ON_ERROR_STOP=1 -d knowledge_base -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Trust is computed, not stored.** There is no verified or trust column. Section 6 and R12 say trust is worked out every time from the owner, open flags, needs_verification and the review date, in that order of rules. A stored flag would stay Verified the day after verified_until passes, or after the owner is deactivated, because nothing writes to the card on those days.
- **Verification fields are kept apart from the edit state.** verified_at, verified_by and verified_until record the last verification, while needs_verification (edited, not_verified or restored, NULL for empty) records why the card is waiting since. Section 6 needs both: KB-104 was verified on 3 Aug and then edited by Sam, and the trust text names the editor and the owner. Clearing verified_at on an edit would lose the review date that the scheduled job's markers compare against.
- **Alternate questions and tags are child tables.** Section 5 allows 0 to 5 alternate questions and 0 to 8 tags, and section 8 searches both as separate fields. card_questions and card_tags store one item per row with a per-item length check, a unique tag per card, and a position column checked to 1 to 5 or 1 to 8, which caps the count in the database. The tag character rule (lowercase letters, digits and hyphens) has no portable pattern check, so only lowercase and length are enforced in SQL.
- **Versions keep a text snapshot of questions and tags.** A CardVersion is written once and never changed (R6), so its questions and tags are stored as text, one item per line, as they were when published. The seed follows the rule added after the build test found that the spec gave only the old body: earlier versions keep the card's current title, questions and tags and differ only in the body.
- **One open flag per person per card is a partial unique index.** Section 5 allows at most one open flag per person per card, but a person may flag the same card again after a flag is resolved. A unique index on (card_id, person_id) WHERE status = 'open' enforces exactly that, while a plain unique constraint would block the second flag forever.
- **Verify now is one event, not two.** card_events stores one row per action with a JSON object in a text column. The build test found that publishing with Verify now could be read as two events; R19 now says it is one published or updated event whose data records the verification and the number of flags resolved, and the seed's KB-101 version 2 event does that.
- **Deleting a draft cascades, nothing else does.** Only drafts can be deleted, and section 7 says the card, its events and follows go with it, so those foreign keys use ON DELETE CASCADE. card_versions and flags have no cascade because only published cards have them. Collections and teams that are still used can't be deleted (R15), which the plain foreign keys from cards, people and collection_teams enforce.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Internal Knowledge Base blueprint](https://personalsoftwarefactory.com/blueprints/knowledge-base), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/knowledge-base.md](../../blueprints/knowledge-base.md).
