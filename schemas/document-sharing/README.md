# Document tracking system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/document-sharing . Free to copy and adapt (MIT). -->

Nine tables. documents and versions hold the PDFs, links gives each recipient their own address with an email gate, download setting and expiry date, and visits and page_views record who opened a link, which version they saw and the seconds spent on each page. Status, completion and per-page averages are worked out from these rows when shown, never stored.

- 9 tables, 3 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-26
- 59 seed rows from the blueprint

Files: [schema.sql](schema.sql) (9 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/document-sharing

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
  documents {
    TEXT id PK
    TEXT owner_id FK
  }
  versions {
    TEXT id PK
    TEXT document_id FK
    TEXT storage_key UK
    TEXT uploaded_by FK
  }
  links {
    TEXT id PK
    TEXT document_id FK
    TEXT token UK
    TEXT created_by FK
  }
  visits {
    TEXT id PK
    TEXT link_id FK
    TEXT version_id FK
  }
  page_views {
    TEXT id PK
    TEXT visit_id FK
  }
  events {
    TEXT id PK
  }
  notifications {
    TEXT id PK
  }
  people ||--o{ documents : "owner_id"
  documents ||--o{ versions : "document_id"
  people ||--o{ versions : "uploaded_by"
  documents ||--o{ links : "document_id"
  people ||--o{ links : "created_by"
  links ||--o{ visits : "link_id"
  versions ||--o{ visits : "version_id"
  visits ||--o{ page_views : "visit_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The single row of company settings: domain, time zone, reminder time and the days before a not-opened reminder. |
| `people` | Person | A staff member who can upload documents and create links. |
| `documents` | Document | One document that is shared, such as a deck or a proposal, with its owner and archived time. |
| `versions` | Version | One uploaded PDF of a document, with its number and page count. |
| `links` | Link | One shareable address to a document, usually one per recipient, with its own gate, download setting and expiry. |
| `visits` | Visit | One visit to a link from one browser on one version, with the visitor's email, marks and total seconds. |
| `page_views` | PageView | The seconds one visit spent on one page. |
| `events` | Event | An append-only record of every change. |
| `notifications` | Notification | An email in the outbox: open emails and not-opened reminders. |

## Load it

```sh
# SQLite
sqlite3 document_sharing.db < schema.sql && sqlite3 document_sharing.db < seed.sql
# PostgreSQL
createdb document_sharing && psql -v ON_ERROR_STOP=1 -d document_sharing -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **A visit points at a version, not only a link.** A new version replaces the file behind every link at once (section 7), but a visit keeps the version it saw. Storing version_id on the visit lets completion use the right page count and lets the per-page averages be shown one version at a time (section 6). Without it, a 12-page visit would look half finished against a 5-page version 3.
- **Page time lives in its own table.** Each page a visit shows gets one page_views row, unique per visit and page, and every 5-second report adds to its seconds (section 6). Pages viewed is a count of rows and completion divides it by the version's page_count, so neither is stored. visits.total_seconds is kept as the sum so lists don't add up pages on every load.
- **Internal and other viewer are stored marks.** R6 marks a visit internal when the email is on company_domain and other_viewer when it differs from the link's recipient. Both are set once, when the visit starts, so changing the recipient later does not rewrite history. CHECK constraints keep a visit from being both and keep visits without an email from carrying either mark.
- **Link status is worked out, not stored.** A link is Archived, Off, Expired or Active, in that order (section 7), from documents.archived_at, links.disabled_at and links.expires_on compared with today in the company time zone. Storing a status column would need a job to flip links to Expired at midnight; comparing dates when a link is opened needs none.
- **Two timestamps make each email go once.** last_open_email_at limits open emails to one per link per 60 minutes (R9), and unopened_reminder_at makes the not-opened reminder go once (section 10). Keeping them on the link lets the 15-minute job run twice without sending anything twice.
- **Names are unique ignoring case.** Document titles are unique across the company and link names within their document, ignoring case (R2). Unique indexes on lower(title) and on (document_id, lower(name)) enforce this on both engines, so two links called Brightway: Ella Ford can exist only on different documents.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Document Sharing blueprint](https://personalsoftwarefactory.com/blueprints/document-sharing), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/document-sharing.md](../../blueprints/document-sharing.md).
