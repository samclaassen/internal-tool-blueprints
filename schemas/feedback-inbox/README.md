# Customer feedback management system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/feedback-inbox . Free to copy and adapt (MIT). -->

Eleven tables. feedback holds each customer's own words and links to at most one theme; themes carries the roadmap status once promoted; votes allows one vote per account per theme. Evidence, accounts and MRR are computed from linked feedback every time, counting each account's MRR once per theme, and follow_ups lists the accounts to tell when a theme ships.

- 11 tables, 7 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 45 seed rows from the blueprint
- The blueprint's test build passed 25 of 25 acceptance checks

Files: [schema.sql](schema.sql) (11 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/feedback-inbox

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
  }
  customers {
    TEXT id PK
  }
  customer_domains {
    TEXT domain PK
    TEXT customer_id FK
  }
  themes {
    TEXT id PK
    TEXT created_by FK
    TEXT owner_id FK
  }
  feedback {
    TEXT id PK
    TEXT customer_id FK
    TEXT captured_by FK
    TEXT external_id UK
    TEXT theme_id FK
  }
  votes {
    TEXT theme_id PK, FK
    TEXT customer_id PK, FK
    TEXT recorded_by FK
  }
  status_changes {
    TEXT id PK
    TEXT theme_id FK
    TEXT actor_id FK
  }
  follow_ups {
    TEXT id PK
    TEXT theme_id FK
    TEXT shipped_change_id FK
    TEXT customer_id FK
    TEXT done_by FK
  }
  events {
    TEXT id PK
    TEXT actor_id FK
    TEXT theme_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT theme_id FK
  }
  customers ||--o{ customer_domains : "customer_id"
  people ||--o{ themes : "created_by"
  people |o--o{ themes : "owner_id"
  customers |o--o{ feedback : "customer_id"
  people |o--o{ feedback : "captured_by"
  themes |o--o{ feedback : "theme_id"
  themes ||--o{ votes : "theme_id"
  customers ||--o{ votes : "customer_id"
  people ||--o{ votes : "recorded_by"
  themes ||--o{ status_changes : "theme_id"
  people ||--o{ status_changes : "actor_id"
  themes ||--o{ follow_ups : "theme_id"
  status_changes ||--o{ follow_ups : "shipped_change_id"
  customers ||--o{ follow_ups : "customer_id"
  people |o--o{ follow_ups : "done_by"
  people |o--o{ events : "actor_id"
  themes |o--o{ events : "theme_id"
  people |o--o{ notifications : "person_id"
  themes |o--o{ notifications : "theme_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | A team member who can sign in, admin or not. |
| `settings` | Settings | The single row with the company name, time zone and follow-up email template. |
| `customers` | Customer | A customer account with its current MRR in cents. |
| `customer_domains` | child table of Customer | One email domain that belongs to one customer, used to match inbound feedback. |
| `themes` | Theme | A request or problem that feedback is grouped under, with its owner and roadmap status once promoted. |
| `feedback` | Feedback | One piece of customer feedback in their own words, with its source, sender, account and state. |
| `votes` | Vote | One customer account's vote for one theme. |
| `status_changes` | StatusChange | One append-only roadmap decision on a theme, with its note. |
| `follow_ups` | FollowUp | One account to tell about one shipment of a theme, and whether that was done. |
| `events` | Event | One append-only activity entry about feedback or a theme. |
| `notifications` | Notification | One email in the outbox, with its send status. |

## Load it

```sh
# SQLite
sqlite3 feedback_inbox.db < schema.sql && sqlite3 feedback_inbox.db < seed.sql
# PostgreSQL
createdb feedback_inbox && psql -v ON_ERROR_STOP=1 -d feedback_inbox -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Theme metrics are computed, never stored.** Section 6 computes Evidence, Accounts, MRR and Votes from the rows every time. MRR sums each distinct account's current mrr_cents once per theme, so two quotes from Acme add $2,400 once, and a vote never adds evidence or MRR. A stored running total would go stale the moment an admin corrects an account's MRR (R12).
- **Feedback state, theme and reason must agree.** CHECK constraints require theme_id exactly when state is linked, dismiss_reason exactly when state is dismissed, and a customer before anything is linked (R3: evidence needs an account). Linking to another theme replaces theme_id, so a piece of feedback is evidence for one theme at most (R2).
- **Domains are a child table keyed by the domain.** Section 5 says each domain belongs to at most one customer and a customer may have none. customer_domains uses the domain as its primary key, which enforces that rule across customers, and the inbound endpoint (section 11) matches a sender's exact domain with one indexed lookup. A comma-separated column could not stop two customers claiming acme.example.
- **Names are unique ignoring case.** Customer names are unique ignoring case and theme names ignoring case and surrounding spaces (section 5, R5). Both use a unique index on LOWER(name), with TRIM for themes, so "single sign-on " cannot sit beside "Single sign-on". A plain UNIQUE would compare case on PostgreSQL and let duplicates through.
- **Promotion sets owner and status together.** A theme has no status until it is promoted, and needs an owner once it is (section 5). CHECK constraints keep promoted_at and status both null or both set, and require owner_id once promoted. Evidence before promotion (R7) spans tables and stays in the app.
- **Events keep the id of deleted feedback.** An admin can delete a piece of feedback when a customer asks for their words to be removed, and the feedback_deleted event keeps only the id, the account and the theme (R14). events.feedback_id therefore has no foreign key. Our build test found the spec had no event type for cancelled follow-ups or people and settings changes; section 5 now records cancellations in the data of the status_changed event that left Shipped and logs no people or settings changes in v1.
- **A follow-up list belongs to one shipment.** follow_ups references the status change that moved the theme to Shipped and is unique per (shipped_change_id, customer_id), so shipping again starts a new list while earlier ones stay as history (R9). Our build test found cancelled follow-ups could not be seen after a theme left Shipped; earlier lists now stay visible with each follow-up's status. A CHECK requires who and when for emailed and contacted, and a note for contacted (R10).

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Customer Feedback Inbox blueprint](https://personalsoftwarefactory.com/blueprints/feedback-inbox), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/feedback-inbox.md](../../blueprints/feedback-inbox.md).
