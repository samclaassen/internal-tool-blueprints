# CRM database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/simple-crm . Free to copy and adapt (MIT). -->

A small-team CRM needs six tables: people, companies, contacts, deals, activities and digest_logs. The design is carried by contacts, where next_follow_up is required for every contact that is not archived, and by deals, where check constraints tie closed_on and lost_reason to the won and lost stages. Follow-up status (overdue, due today, upcoming) is never stored; it is computed from today's date at read time.

- 6 tables, 8 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 40 seed rows from the blueprint
- The blueprint's test build passed 27 of 27 acceptance checks

Files: [schema.sql](schema.sql) (6 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/simple-crm

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  people {
    TEXT id PK
  }
  companies {
    TEXT id PK
    TEXT domain UK
    TEXT owner_id FK
  }
  contacts {
    TEXT id PK
    TEXT company_id FK
    TEXT owner_id FK
  }
  deals {
    TEXT id PK
    TEXT contact_id FK
    TEXT company_id FK
    TEXT owner_id FK
  }
  activities {
    TEXT id PK
    TEXT contact_id FK
    TEXT deal_id FK
    TEXT by_id FK
  }
  digest_logs {
    TEXT id PK
    TEXT person_id FK
  }
  people ||--o{ companies : "owner_id"
  companies |o--o{ contacts : "company_id"
  people ||--o{ contacts : "owner_id"
  contacts ||--o{ deals : "contact_id"
  companies |o--o{ deals : "company_id"
  people ||--o{ deals : "owner_id"
  contacts ||--o{ activities : "contact_id"
  deals |o--o{ activities : "deal_id"
  people ||--o{ activities : "by_id"
  people ||--o{ digest_logs : "person_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | One row per person who uses the CRM, with their admin flag and whether they are active. |
| `companies` | Company | One row per customer or prospect company, with its normalised domain and owner. |
| `contacts` | Contact | One row per contact, with their company, owner, next follow-up date and archived flag. |
| `deals` | Deal | One row per deal in the single pipeline, with its value in cents, stage and expected close date. |
| `activities` | Activity | One row per call, email, meeting, note or app-written system entry on a contact's timeline. |
| `digest_logs` | DigestLog | One row per daily digest email per person and day, written before sending. |

## Load it

```sh
# SQLite
sqlite3 simple_crm.db < schema.sql && sqlite3 simple_crm.db < seed.sql
# PostgreSQL
createdb simple_crm && psql -v ON_ERROR_STOP=1 -d simple_crm -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **next_follow_up is required unless the contact is archived.** Rule R1 says every contact that is not archived has exactly one next follow-up date that can be moved but never cleared, so a table check refuses an active contact without one. Archived contacts may have none, like Ruth Adams in the seed. The build test found that R14 did not say what unarchiving does when no date is stored, as for Ruth Adams (gap 3); the spec now sets it to today, which the app does when it flips archived back.
- **Follow-up status is computed, never stored.** Rule R2 defines overdue, due today and upcoming by comparing next_follow_up with today in the team time zone, and section 10 says overdue status is always computed, never stored. A stored status column would be wrong the morning after it was written. The queries below pass today's date in as a literal; your app passes the team's today.
- **Closing fields are tied to the stage by check constraints.** Rule R17 says won and lost set closed_on, lost requires a reason of at least 3 characters, and reopening clears both. Two table checks make closed_on present exactly on won and lost deals, and lost_reason present exactly on lost ones. Without them a reopened deal can keep an old closed date and still count in Won this month.
- **Stage probabilities live in the query, not in a table.** Section 7 fixes one pipeline with six stages and fixed probabilities, so stage is a checked text column and the weighted total maps stage to percent with CASE. Rule R18 rounds the weighted value to the nearest cent per deal before summing, which the board query does in integer cents. If you add custom stages (a variation in section 14), move them into a stages table.
- **Uniqueness ignores case through lower() indexes.** Section 5 makes person email, company name and contact email unique ignoring case, and R12 counts archived contacts too. Unique indexes on lower(email) and lower(name) enforce that on both engines while still allowing many contacts with no email. Trim values before saving, since R12 and R13 also compare trimmed.
- **A deal copies the contact's company.** Section 5 and the lifecycle table in section 7 copy company_id from the contact whenever a deal's contact is set. Section 11 relies on this: when a contact moves to a new company, their existing deals keep the old one. Joining deals to companies through contacts instead would rewrite deal history.
- **The digest log is unique per person and day.** Section 10 writes a DigestLog row before sending and sends nothing if a row already exists for that person and date, so the job is safe to run twice. A unique constraint on (person_id, date) makes a second concurrent run fail instead of sending a duplicate email. A failed send keeps its row with the error for the retry.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Simple CRM blueprint](https://personalsoftwarefactory.com/blueprints/simple-crm), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/simple-crm.md](../../blueprints/simple-crm.md).
