# Sales commission database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/commission-calculator . Free to copy and adapt (MIT). -->

Seven tables. Deals carry the money: integer cents, an owner and an optional split rep with a whole percentage, in a monthly period that is open or approved. Plans hold marginal tiers as a child table, so the tier math is a pure function of deals, plan and quota. Approved periods are frozen in a JSON snapshot, and anything found later is fixed with a signed adjustment in an open period instead of editing the past.

- 7 tables, 2 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 33 seed rows from the blueprint
- The blueprint's test build passed 24 of 24 acceptance checks

Files: [schema.sql](schema.sql) (7 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/commission-calculator

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  plans {
    TEXT id PK
    TEXT name UK
  }
  plan_tiers {
    TEXT plan_id PK, FK
    INTEGER tier PK
  }
  people {
    TEXT id PK
    TEXT name UK
    TEXT plan_id FK
  }
  periods {
    TEXT id PK
    TEXT approved_by FK
  }
  deals {
    TEXT id PK
    INTEGER number UK
    TEXT period_id FK
    TEXT owner_id FK
    TEXT split_rep_id FK
    TEXT created_by FK
  }
  adjustments {
    TEXT id PK
    TEXT period_id FK
    TEXT rep_id FK
    TEXT deal_id FK
    TEXT source_period_id FK
    TEXT created_by FK
  }
  events {
    TEXT id PK
    TEXT actor_id FK
    TEXT period_id FK
  }
  plans ||--o{ plan_tiers : "plan_id"
  plans |o--o{ people : "plan_id"
  people |o--o{ periods : "approved_by"
  periods ||--o{ deals : "period_id"
  people ||--o{ deals : "owner_id"
  people |o--o{ deals : "split_rep_id"
  people ||--o{ deals : "created_by"
  periods ||--o{ adjustments : "period_id"
  people ||--o{ adjustments : "rep_id"
  deals |o--o{ adjustments : "deal_id"
  periods |o--o{ adjustments : "source_period_id"
  people ||--o{ adjustments : "created_by"
  people ||--o{ events : "actor_id"
  periods |o--o{ events : "period_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `plans` | Plan | A commission plan with a unique name. |
| `plan_tiers` | child table of Plan | One marginal tier of a plan: where it starts as a percent of quota and its rate in basis points. |
| `people` | Person | A rep with a plan and monthly quota, or a finance admin. |
| `periods` | Period | A calendar month, open or approved, with the statements frozen at approval. |
| `deals` | Deal | A closed or cancelled deal in cents, with its owner and optional split rep. |
| `adjustments` | Adjustment | A signed clawback or manual line on a rep's statement that doesn't count toward attainment. |
| `events` | Event | One change written as a readable sentence, never edited or deleted. |

## Load it

```sh
# SQLite
sqlite3 commission_calculator.db < schema.sql && sqlite3 commission_calculator.db < seed.sql
# PostgreSQL
createdb commission_calculator && psql -v ON_ERROR_STOP=1 -d commission_calculator -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Integer cents and basis points, with the 32-bit trap named.** Section 3 stores money as integer cents and rates as basis points, and R3 rounds only once per tier slice, in integers. INTEGER is 64-bit in SQLite but 32-bit in PostgreSQL, so a $58,000 slice times 1,000 basis points overflows there; the spec's $10,000,000 deal cap keeps stored values in range, and the tier math belongs in the app (the spec asks for a pure function with unit tests) or in BIGINT.
- **Tiers are a child table with a position.** A plan's tiers are an ordered list of 1 to 6 entries (section 5), so plan_tiers has a tier column checked to 1 to 6, a unique start per plan, and a CHECK that tier 1 starts at 0. Each tier's end is the next tier's start, so it is not stored; storing it would let the two disagree.
- **A split is one percentage, and the owner gets the rest.** Deals have split_rep_id and split_pct (1 to 99) and CHECKs that both are set or neither, and that the split rep isn't the owner. R2 rounds the split rep's credit half up to the cent and gives the owner amount minus that, so the two always add to the deal; storing two percentages would allow a cent to go missing.
- **Approved periods are frozen in a snapshot.** periods.snapshot holds every rep's full statement as JSON text from the moment of approval (R7), and a CHECK ties approved_by and approved_at to the status. The build test found that calculating approved August live left out deal #1002, cancelled after approval, giving $8,860 instead of $10,060; reading approved statements from the snapshot, or counting deals cancelled after approval, avoids that.
- **Clawbacks are adjustments, not edits.** Cancelling a deal in an approved period never changes that period (R10). It creates a negative clawback adjustment in an open period for exactly what the deal paid, and a CHECK makes clawbacks negative and requires the deal and the source period, while manual adjustments have neither. Adjustments never change attainment (R5), so they live outside deals.
- **Sign-in email is unique ignoring case.** The build test found sign-in had to match an email to a Person that had no email field; section 5 now has email, required and unique, case-insensitive. A unique index on lower(email) enforces that on both engines.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Commission Calculator blueprint](https://personalsoftwarefactory.com/blueprints/commission-calculator), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/commission-calculator.md](../../blueprints/commission-calculator.md).
