# Expense management system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/expense-reports . Free to copy and adapt (MIT). -->

Eight tables. reports carries the workflow from draft through submitted and approved to reimbursed, with the approver fixed at submission and the payment reference set only when paid. expenses hold integer cents, and a mileage expense stores its miles in tenths and the rate copied when it was created, with a CHECK that the amount matches. Flags such as over limit and missing receipt are computed from current data, never stored.

- 8 tables, 4 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 27 seed rows from the blueprint
- The blueprint's test build passed 24 of 24 acceptance checks

Files: [schema.sql](schema.sql) (8 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/expense-reports

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  people {
    TEXT id PK
    TEXT email UK
    TEXT manager_id FK
  }
  settings {
    INTEGER id PK
  }
  categories {
    TEXT id PK
    TEXT name UK
  }
  reports {
    TEXT id PK
    INTEGER number UK
    TEXT owner_id FK
    TEXT approver_id FK
  }
  expenses {
    TEXT id PK
    TEXT report_id FK
    TEXT category_id FK
  }
  comments {
    TEXT id PK
    TEXT report_id FK
    TEXT author_id FK
  }
  events {
    TEXT id PK
    TEXT report_id FK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT report_id FK
  }
  people |o--o{ people : "manager_id"
  people ||--o{ reports : "owner_id"
  people |o--o{ reports : "approver_id"
  reports ||--o{ expenses : "report_id"
  categories ||--o{ expenses : "category_id"
  reports ||--o{ comments : "report_id"
  people ||--o{ comments : "author_id"
  reports ||--o{ events : "report_id"
  people |o--o{ events : "actor_id"
  reports ||--o{ notifications : "report_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | A person who files reports, with their manager and finance flag. |
| `settings` | Settings | The one row with the receipt threshold, mileage rate, maximum age and reminder delay. |
| `categories` | Category | An expense category with an optional limit and whether it needs receipts. |
| `reports` | Report | A numbered report that moves from draft to reimbursed, with its approver and payment details. |
| `expenses` | Expense | One expense in cents on a report, with its receipt, explanation and mileage fields. |
| `comments` | Comment | A comment on a report, including rejection and reassignment comments. |
| `events` | Event | One append-only entry in a report's activity log. |
| `notifications` | Notification | One email in the outbox with its status. |

## Load it

```sh
# SQLite
sqlite3 expense_reports.db < schema.sql && sqlite3 expense_reports.db < seed.sql
# PostgreSQL
createdb expense_reports && psql -v ON_ERROR_STOP=1 -d expense_reports -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Mileage keeps its own rate and checks its own amount.** R5 copies the mileage rate onto the expense when it is created, so changing the company rate never changes old expenses. The expense stores miles_tenths and rate_cents_per_mile, and a CHECK requires amount_cents to equal tenths times rate divided by 10, rounded half up, in integers. 38.5 miles at $0.70 must be 2,695 cents and nothing else.
- **Flags are computed, not stored.** There are no flag columns. The build test found it unclear when flags are computed; section 6 now says they come from current data whenever an expense or report is shown, and Old expense is judged against the submission date once a report is submitted. A stored flag would go stale when a receipt is attached or a limit changes, so the flag query below computes all four.
- **Report status and its dates must agree.** CHECKs require an approver and submitted_at on every report past draft, approved_at on approved and reimbursed reports, and payment_reference, paid_on and reimbursed_at exactly when the status is reimbursed (section 8). A report can never be marked paid without a reference, and a draft can never carry one.
- **Nobody approves their own report.** approver_id is fixed at submission by R7 and a CHECK keeps it different from owner_id. The build test found that changing a report's approver had no event, email or comment rule; section 8 now has a Reassign action with a required comment and a reassigned event, which is why comments and the reassigned event type exist.
- **At most one mileage category.** Category.is_mileage marks the one category whose amount is computed from miles (section 5 says exactly one, "Mileage"). A partial unique index on is_mileage WHERE is_mileage = TRUE stops a second one; that there is at least one is left to the seed and the app.
- **Receipts are private file references.** receipt_file holds a reference to a file in private storage, never a public URL, because R3 serves receipts only through an authenticated route to people who can see the report. The build test found R3 and R8 named different people who can see receipts; both now use R8's rule, which the app applies on every download.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Expense Reports blueprint](https://personalsoftwarefactory.com/blueprints/expense-reports), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/expense-reports.md](../../blueprints/expense-reports.md).
