# Client document collection system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/document-requests . Free to copy and adapt (MIT). -->

Thirteen tables. requests and request_items carry the design: each request copies its template's items when it is created, so editing a template never changes a request already sent, and each item holds the client's answer and the staff review state. Files are rows under an item with a size limit in a CHECK, and retention marks them deleted instead of removing the row, so an old request keeps its progress. Client access is a token on the request plus single-use access codes and browser sessions stored only as hashes.

- 13 tables, 4 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-05
- 60 seed rows from the blueprint
- The blueprint's test build passed 14 of 14 acceptance checks

Files: [schema.sql](schema.sql) (13 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/document-requests

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  settings {
    INTEGER id PK
  }
  staff {
    TEXT id PK
    TEXT email UK
  }
  templates {
    TEXT id PK
  }
  template_items {
    TEXT template_id PK, FK
    INTEGER position PK
  }
  clients {
    TEXT id PK
  }
  requests {
    TEXT id PK
    TEXT number UK
    TEXT client_id FK
    TEXT owner_id FK
    TEXT token UK
  }
  request_watchers {
    TEXT request_id PK, FK
    TEXT staff_id PK, FK
  }
  request_items {
    TEXT id PK
    TEXT request_id FK
  }
  files {
    TEXT id PK
    TEXT item_id FK
    TEXT storage_key UK
  }
  access_codes {
    TEXT id PK
    TEXT request_id FK
  }
  client_sessions {
    TEXT browser_token_hash PK
    TEXT request_id FK
  }
  events {
    TEXT id PK
  }
  notifications {
    TEXT id PK
  }
  templates ||--o{ template_items : "template_id"
  clients ||--o{ requests : "client_id"
  staff ||--o{ requests : "owner_id"
  requests ||--o{ request_watchers : "request_id"
  staff ||--o{ request_watchers : "staff_id"
  requests ||--o{ request_items : "request_id"
  request_items ||--o{ files : "item_id"
  requests ||--o{ access_codes : "request_id"
  requests ||--o{ client_sessions : "request_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The one row of firm settings: name, sender address, retention and reminder timing. |
| `staff` | Staff | An admin or staff member at the firm who signs in. |
| `templates` | Template | A reusable list of things to ask a client for. |
| `template_items` | child table of Template | One item of a template, in order, with its kind, options and required flag. |
| `clients` | Client | A client business and the contact who receives links and codes. |
| `requests` | Request | One request sent to one client, with its status, dates, link token and reminder count. |
| `request_watchers` | join table | A staff member watching a request; stores the request's watcher list. |
| `request_items` | Item | One item on one request, copied from the template, with the answer and the review state. |
| `files` | File | One uploaded file on a files item, kept as a row after retention deletes the stored bytes. |
| `access_codes` | AccessCode | A hashed 6-digit code that lets a new browser open a request link. |
| `client_sessions` | ClientSession | A client browser that entered a valid code, used to label client changes. |
| `events` | Event | An append-only record of one change, including every review. |
| `notifications` | Notification | One email in the outbox, with its delivery status. |

## Load it

```sh
# SQLite
sqlite3 document_requests.db < schema.sql && sqlite3 document_requests.db < seed.sql
# PostgreSQL
createdb document_requests && psql -v ON_ERROR_STOP=1 -d document_requests -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Items are copied from the template into each request.** Section 5 says an Item is copied from the template when the request is created, and R9 says editing a template never changes existing requests. So template_items and request_items are separate tables with the same label, help text, kind, options and required columns; there is no foreign key from an item back to the template. Without the copy, fixing a typo in a template would silently change what a client was already asked.
- **Done is computed from answers and files, never stored.** Section 6 counts an item as done when it has an answer or at least one file, and not done after changes are requested until the client answers or uploads again; client and staff progress count required items only. The build test found nothing said whether an item with changes requested still counts as done; it does not, so the progress query excludes review = changes_requested rather than trusting a stored flag.
- **Retention marks files deleted and keeps the row.** R7 deletes the files of completed or cancelled requests after retention_days, but section 6 says files removed under retention still count as provided. files.deleted_at records the removal while the row stays, so the item is still done. The build test found Request had no cancelled_at for R7 to count from; requests.cancelled_at now exists and a CHECK requires it on cancelled requests.
- **Status and its timestamps are checked together.** CHECKs require sent_at on every sent, in progress, submitted or completed request, no sent_at on a draft, submitted_at on a submitted request, completed_at on a completed one and cancelled_at on a cancelled one (section 7). A completed request is not required to have submitted_at, because the build test found completion did not say whether the client must submit again after a change request; accepting every required item completes it either way.
- **Access codes count tries and get their own id.** R1 allows at most 5 tries per code. The build test found AccessCode had nowhere to count them; attempts is now a column, CHECKed between 0 and 5. The spec gives AccessCode no id, but two requests can be sent the same 6 digits, so code_hash cannot be the key and an id column is added. ClientSession is keyed by its browser_token_hash, the hash of a random token.
- **Lists become a join table and a text column.** watcher_ids becomes the request_watchers join table, so a watcher is a real reference to staff and R6 visibility is a join. A choice item's options become a TEXT column with one option per line, because nothing in the spec queries options individually; a CHECK requires options on choice items and forbids them on every other kind.
- **File size is capped at 25 MB in bytes.** Section 3 allows files up to 25 MB, so files.size is CHECKed at no more than 26,214,400 bytes (25 x 1024 x 1024), the reading the test build used. The allowed types and the refusal message stay app rules: the type column records the MIME type of the upload, and the seven allowed types are checked when the file arrives, before any row is written.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Document Requests blueprint](https://personalsoftwarefactory.com/blueprints/document-requests), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/document-requests.md](../../blueprints/document-requests.md).
