# Contract management system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/contract-tracker . Free to copy and adapt (MIT). -->

Nine tables. contracts carries the design: the current term's dates, the renewal and notice settings, and a decision whose consistency with the status is enforced by CHECKs (ending only with cancel, cancel only with a notice date and a note, late notice only on an auto-renewing cancel). Past terms live in an append-only terms table, and reminders_sent is keyed on contract, kind, days before and key date, so the daily job can run twice without sending a reminder twice. The notice deadline is computed from end_date and notice_days, never stored.

- 9 tables, 6 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-05
- 28 seed rows from the blueprint
- The blueprint's test build passed 15 of 15 acceptance checks

Files: [schema.sql](schema.sql) (9 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/contract-tracker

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
    TEXT calendar_token UK
  }
  counterparties {
    TEXT id PK
    TEXT name UK
  }
  contracts {
    TEXT id PK
    TEXT number UK
    TEXT counterparty_id FK
    TEXT owner_id FK
  }
  documents {
    TEXT id PK
    TEXT contract_id FK
    TEXT storage_key UK
    TEXT uploaded_by FK
  }
  reminders_sent {
    TEXT contract_id PK, FK
    TEXT kind PK
    INTEGER days_before PK
    DATE for_date PK
  }
  terms {
    TEXT id PK
    TEXT contract_id FK
  }
  events {
    TEXT id PK
    TEXT contract_id FK
  }
  notifications {
    TEXT id PK
  }
  counterparties ||--o{ contracts : "counterparty_id"
  people ||--o{ contracts : "owner_id"
  contracts ||--o{ documents : "contract_id"
  people ||--o{ documents : "uploaded_by"
  contracts ||--o{ reminders_sent : "contract_id"
  contracts ||--o{ terms : "contract_id"
  contracts |o--o{ events : "contract_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The one row of company settings: name, time zone and the reminder day lists. |
| `people` | Person | An admin or member who signs in, with a secret calendar feed token. |
| `counterparties` | Counterparty | The other party to contracts, with a unique name and a kind. |
| `contracts` | Contract | One contract with its current term, value, renewal settings, status and decision. |
| `documents` | Document | One uploaded PDF on a contract, with its label, file name and size. |
| `reminders_sent` | ReminderSent | One reminder recorded for one key date, so it is never sent twice. |
| `terms` | Term | One term of a contract in the append-only term history. |
| `events` | Event | An append-only record of one change, linked to its contract when there is one. |
| `notifications` | Notification | One email to one address in the outbox, with its delivery status. |

## Load it

```sh
# SQLite
sqlite3 contract_tracker.db < schema.sql && sqlite3 contract_tracker.db < seed.sql
# PostgreSQL
createdb contract_tracker && psql -v ON_ERROR_STOP=1 -d contract_tracker -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Owner is a column, not a role.** The build test found the roles table listed an Owner role while Person.role was only admin or member. Owner is now a relationship, so people.role is CHECKed to admin or member and contracts.owner_id is a required foreign key; a member can own a contract. R8 (no deactivating someone who still owns an active or ending contract) spans rows and stays an app rule.
- **Status and decision are checked together.** Section 7 and the build test fixed several gaps here: ending is set only by recording Cancel, Cancel needs a notice date and a note, and a contract that does not auto-renew is never late. CHECKs enforce each: ending requires decision cancel, cancel requires status ending or ended plus notice_sent_on and decision_note, renegotiate requires a note, renew requires auto_renew, and late_notice requires an auto-renewing cancel. Without them a contract could show Late notice with no cancellation behind it.
- **R1 date rules live in the table.** end_date is after start_date, notice_days is 0 to 365, and renewal_term_months is 1 to 60, all as CHECKs. The build test found an auto-renewing contract with no end date was not covered; R1 now requires one, so a CHECK requires end_date and renewal_term_months whenever auto_renew is TRUE. Evergreen contracts are end_date NULL with auto_renew FALSE.
- **Reminders are recorded per key date.** ReminderSent is unique on contract, kind, days_before and for_date (section 5), which is the primary key here, so a second run of the daily job cannot record or send the same reminder again, and a changed end date starts fresh reminders. The build test found a missed run would send the 60, 30 and 7 day reminders together; only the nearest is sent and the others are recorded as covered. The spec gives no column to tell covered rows from sent ones, so both are plain rows.
- **Terms are append-only history.** Each contract row holds only its current term; terms keeps every term with how it began. The build test found extended was never defined; it is written when an edit moves the end date later, starting the day after the old end date, so a terms CHECK allows end_date equal to start_date for a one-day extension, and end_date is NULL for an evergreen term.
- **Tags and reminder days are comma-separated text.** The build test found tags had no format; they are a comma-separated list of free-text tags and the filter matches one whole tag ignoring case, so tags is a TEXT column. The settings reminder lists (60, 30, 7 and 90, 30) are short fixed lists read as a whole by the daily job, so they are comma-separated TEXT too rather than child tables.
- **The notice deadline is computed.** Section 6 defines the notice deadline as end_date minus notice_days for auto-renewing contracts with an end date. Storing it would go stale whenever an edit or a roll-over changes the end date, so the app computes it, and the queries below select end_date and notice_days for it. notice_days is nullable because the spec gives none for contracts that do not auto-renew.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Contract Tracker blueprint](https://personalsoftwarefactory.com/blueprints/contract-tracker), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/contract-tracker.md](../../blueprints/contract-tracker.md).
