# Visitor management system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/visitor-sign-in . Free to copy and adapt (MIT). -->

Eleven tables. visits carries the design: one row per sign-in, on site while signed_out_at is NULL, with an optional host, a unique invite link so an invite is used once, and an anonymized_at stamp for retention. Documents are versioned, and each signature references the exact document version through a composite foreign key, so the visit page can show the text that was signed. Visitors have no table of their own; a returning visitor is found by email in past visits and signatures.

- 11 tables, 5 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-05
- 32 seed rows from the blueprint
- The blueprint's test build passed 17 of 17 acceptance checks

Files: [schema.sql](schema.sql) (11 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/visitor-sign-in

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
  devices {
    TEXT id PK
    TEXT token UK
  }
  documents {
    TEXT id PK
  }
  document_versions {
    TEXT document_id PK, FK
    INTEGER version PK
  }
  visit_types {
    TEXT id PK
    TEXT document_id FK
  }
  invites {
    TEXT id PK
    TEXT host_id FK
    TEXT visit_type_id FK
    TEXT code UK
  }
  visits {
    TEXT id PK
    TEXT visit_type_id FK
    TEXT host_id FK
    TEXT invite_id FK, UK
    TEXT badge_code UK
  }
  signatures {
    TEXT id PK
    TEXT visit_id FK
    TEXT document_id FK
    INTEGER version FK
  }
  events {
    TEXT id PK
  }
  notifications {
    TEXT id PK
  }
  documents ||--o{ document_versions : "document_id"
  documents |o--o{ visit_types : "document_id"
  people ||--o{ invites : "host_id"
  visit_types ||--o{ invites : "visit_type_id"
  visit_types ||--o{ visits : "visit_type_id"
  people |o--o{ visits : "host_id"
  invites |o--o| visits : "invite_id"
  visits ||--o{ signatures : "visit_id"
  document_versions ||--o{ signatures : "document_id, version"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The one row of office settings: name, time zone, retention, automatic sign-out time, notice and badge size. |
| `people` | Person | A staff member or admin with an account, who can host visitors. |
| `devices` | Device | A reception tablet that signs in with a secret token and can use only the kiosk. |
| `documents` | Document | A document visitors sign, with its active version and re-sign interval. |
| `document_versions` | DocumentVersion | One published, never edited version of a document's text. |
| `visit_types` | VisitType | A kind of visit and what the kiosk asks for it: host, document, badge, company. |
| `invites` | Invite | A visit arranged in advance, with a single-use code and a status. |
| `visits` | Visit | One sign-in at the kiosk, open until it is signed out. |
| `signatures` | Signature | One document version signed during one visit, with the typed name. |
| `events` | Event | An append-only record of one change. |
| `notifications` | Notification | One email in the outbox, with its delivery status. |

## Load it

```sh
# SQLite
sqlite3 visitor_sign_in.db < schema.sql && sqlite3 visitor_sign_in.db < seed.sql
# PostgreSQL
createdb visitor_sign_in && psql -v ON_ERROR_STOP=1 -d visitor_sign_in -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Signatures point at the exact document version.** R2 says the visit page shows exactly the text that was signed and versions are never edited. document_versions is keyed on document_id and version, and signatures reference that pair with a composite foreign key, so a signature can never name a version that does not exist. The build test found the seed's NDA versions had no dates or text to tell them apart; version 1 is dated 400 days ago and version 2 200 days ago, and their texts differ.
- **The active version has no foreign key.** documents.active_version names a row in document_versions, which in turn references documents, a cycle. The foreign key is kept on document_versions and active_version is a plain integer CHECKed to be at least 1; publishing a version and pointing active_version at it happen together in the app (R2).
- **Personal fields are nullable so retention can clear them.** R7 anonymises visits, signatures and invites after retention_days: the name becomes Visitor and email, company and typed names are cleared, while the date, type and host stay for counts. So visitor_email, company and typed_name are nullable even where the kiosk asks for them, and visits.anonymized_at records when it happened. The build test found R7 left invites and outbox emails holding names and emails; they are now anonymised or blanked the same night, which is why invites.visitor_email is nullable too.
- **One visit per invite, signed out once.** R5 makes an invite code work once, so visits.invite_id is UNIQUE. R6 allows one sign-out per visit with a method; a CHECK allows sign_out_method only with signed_out_at and requires signed_out_at to be after signed_in_at. The build test found automatic sign-out did not say which time it records; it is auto_sign_out_time on the day of the visit, so Carl Weber's visit ends at 19:00 Chicago time, 00:00 UTC.
- **Who is on site is a partial index.** On site now and the Evacuation list are the visits with signed_out_at NULL, so a partial index covers exactly those rows. The build test found that deleting the details of a visitor still on site could drop them from the head count; such a visit is anonymised but stays on site as Visitor with its host and sign-in time, which the schema allows because anonymising never touches signed_out_at.
- **Host is required by the type, checked in the app.** R1 requires a host only when the visit type requires one, so visits.host_id is nullable and the rule spans two tables. It stays an app rule, as does the typed name matching the visitor name ignoring case and extra spaces, which the build test added because the spec had not said the two must match.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Visitor Sign-In blueprint](https://personalsoftwarefactory.com/blueprints/visitor-sign-in), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/visitor-sign-in.md](../../blueprints/visitor-sign-in.md).
