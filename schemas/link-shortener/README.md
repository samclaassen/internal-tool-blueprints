# URL shortener database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/link-shortener . Free to copy and adapt (MIT). -->

Ten tables. links holds the slug, the UTM parts and the built destination; clicks is an append-only log of every request with a kind (click, scan, preview, bot, expired) and a counted flag, so reports read counted clicks and scans while previews and repeats stay visible. Slugs are unique, lowercase, 3 to 50 characters and never a reserved word, and no IP address is stored anywhere.

- 10 tables, 5 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 692 seed rows from the blueprint
- The blueprint's test build passed 19 of 19 acceptance checks

Files: [schema.sql](schema.sql) (10 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/link-shortener

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  settings {
    INTEGER id PK
  }
  users {
    TEXT id PK
    TEXT email UK
  }
  utm_values {
    TEXT id PK
  }
  presets {
    TEXT id PK
  }
  campaigns {
    TEXT id PK
    TEXT value UK
    TEXT owner_id FK
  }
  links {
    TEXT id PK
    TEXT slug UK
    TEXT campaign_id FK
    TEXT owner_id FK
  }
  link_changes {
    TEXT id PK
    TEXT link_id FK
    TEXT user_id FK
  }
  clicks {
    TEXT id PK
    TEXT link_id FK
  }
  events {
    TEXT id PK
  }
  notifications {
    TEXT id PK
  }
  users ||--o{ campaigns : "owner_id"
  campaigns ||--o{ links : "campaign_id"
  users ||--o{ links : "owner_id"
  links ||--o{ link_changes : "link_id"
  users ||--o{ link_changes : "user_id"
  links ||--o{ clicks : "link_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The single row with the short domain, fallback URLs, allowed destination domains, time zone, sign-in email domain and app name. |
| `users` | User | A team member who signs in, as admin or member. |
| `utm_values` | UtmValue | One allowed UTM source or medium, which can be turned off but not renamed. |
| `presets` | Preset | A named source, medium and optional content that fills the link form. |
| `campaigns` | Campaign | A campaign whose value becomes utm_campaign on its links. |
| `links` | Link | A short link: slug, UTM parts, built destination, owner, expiry and status. |
| `link_changes` | LinkChange | One changed field in one edit of a link, with old and new values. |
| `clicks` | Click | One request for a short link, with its kind, whether it counted, country, referring site and a daily visitor hash. |
| `events` | Event | One append-only activity entry with its actor, type and data. |
| `notifications` | Notification | One email in the outbox, with when it was queued and its send status. |

## Load it

```sh
# SQLite
sqlite3 link_shortener.db < schema.sql && sqlite3 link_shortener.db < seed.sql
# PostgreSQL
createdb link_shortener && psql -v ON_ERROR_STOP=1 -d link_shortener -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Every request is logged; a flag says whether it counts.** R6 and R9 keep every click and never edit it, while reports use counted clicks and scans only. clicks stores the kind (click, scan, preview, bot, expired) and a counted flag, and a CHECK allows counted only on clicks and scans. Dropping previews and repeats at write time would lose the "25 previews left out" line the Link page shows.
- **Links copy UTM values instead of referencing them.** links stores utm_source and utm_medium as text and the built destination_url (section 6). Section 13 lets an existing link keep a source or medium after it is turned off, and presets can be deleted because links copy their values (screen 5). A foreign key to utm_values would tie old links to the current lists.
- **Slug rules that fit one row are CHECK constraints.** R1 makes slugs unique, 3 to 50 characters, lowercase and never one of the reserved words (admin, api, auth, login, logout, qr, static, assets, health, robots.txt, favicon.ico). Those are enforced in the table. The allowed character set and the rule that a slug becomes permanent after its first counted click or scan need a pattern or other rows, so they stay in the app.
- **Stored status can lag behind expires_at.** Redirects switch to the fallback at expires_at, but the stored status becomes expired only on the next request, page load or minute check, recorded as an event by system (R5). Our build test found the spec didn't say when the stored status changes or who the event's actor is; events.actor is therefore text that holds a user id or system. Queries that decide where a link redirects should compare expires_at with now rather than trust status alone.
- **Settings holds the sign-in domain and the app name.** Our build test found that sign-in was limited to the company email domain and an email subject named the app, but no setting held either. Settings now has email_domain and app_name (section 5, gaps 1 and 4), and the schema keeps them as required columns on its single row.
- **No IP addresses, only a daily visitor hash.** R7 forbids storing IP addresses. clicks.visitor_hash is SHA-256 of a salt that changes at midnight in the team time zone and is kept only in memory, so hashes can't be joined across days. The repeat check in R6 needs only the hash, the link and the time, which the clicks_repeat index covers.
- **Notifications record when they were queued.** Our build test found Notification had no time, so the Outbox couldn't show when an email was queued; section 5 now gives it at. The daily job's promise of one reminder per link per expiry date and one digest per user per week has no column to key on in the spec's model, so it stays an app rule named in a comment.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Link Shortener blueprint](https://personalsoftwarefactory.com/blueprints/link-shortener), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/link-shortener.md](../../blueprints/link-shortener.md).
