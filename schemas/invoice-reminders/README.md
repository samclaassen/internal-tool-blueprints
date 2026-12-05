# Accounts receivable collections database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/invoice-reminders . Free to copy and adapt (MIT). -->

An invoice reminder tool needs thirteen tables, and four carry the design: invoices, steps, reminders_sent and daily_runs. A unique key on reminders_sent (invoice_id, step_id) stops any invoice from getting the same reminder step twice, and a unique run_date on daily_runs keeps the daily run to once a day. Money is integer cents, and check constraints keep each balance between zero and the invoice amount.

- 13 tables, 7 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 17 seed rows from the blueprint
- The blueprint's test build passed 18 of 18 acceptance checks

Files: [schema.sql](schema.sql) (13 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/invoice-reminders

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  settings {
    TEXT id PK
  }
  people {
    TEXT id PK
    TEXT email UK
  }
  customers {
    TEXT id PK
    TEXT account_owner_id FK
  }
  invoices {
    TEXT id PK
    TEXT number UK
    TEXT customer_id FK
  }
  payments {
    TEXT id PK
    TEXT invoice_id FK
    TEXT recorded_by FK
  }
  templates {
    TEXT id PK
    TEXT name UK
  }
  steps {
    TEXT id PK
    TEXT name UK
    INTEGER offset_days UK
    TEXT template_id FK
  }
  notifications {
    TEXT id PK
  }
  reminders_sent {
    TEXT id PK
    TEXT invoice_id FK
    TEXT step_id FK
    TEXT notification_id FK
  }
  notes {
    TEXT id PK
    TEXT invoice_id FK
    TEXT customer_id FK
    TEXT by_id FK
  }
  import_runs {
    TEXT id PK
    TEXT by_id FK
  }
  daily_runs {
    TEXT id PK
    DATE run_date UK
    TEXT run_by FK
  }
  events {
    TEXT id PK
    TEXT actor FK
  }
  people |o--o{ customers : "account_owner_id"
  customers ||--o{ invoices : "customer_id"
  invoices ||--o{ payments : "invoice_id"
  people ||--o{ payments : "recorded_by"
  templates ||--o{ steps : "template_id"
  invoices ||--o{ reminders_sent : "invoice_id"
  steps ||--o{ reminders_sent : "step_id"
  notifications ||--o{ reminders_sent : "notification_id"
  invoices |o--o{ notes : "invoice_id"
  customers |o--o{ notes : "customer_id"
  people |o--o{ notes : "by_id"
  people ||--o{ import_runs : "by_id"
  people |o--o{ daily_runs : "run_by"
  people |o--o{ events : "actor"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The single settings row: company, sign-in domain, sender, time zone, send time and the sending switch. |
| `people` | Person | One row per person who signs in, with their role and whether they are active. |
| `customers` | Customer | One row per customer, with contact and cc addresses, account owner and pause state. |
| `invoices` | Invoice | One row per invoice, with amount and balance in cents, status, dispute reason and promise date. |
| `payments` | Payment | One row per payment recorded in the app against an invoice. |
| `templates` | Template | One row per email template, with a subject and a plain-text body that use merge fields. |
| `steps` | Step | One row per step of the reminder schedule, with its offset from the due date and its template. |
| `notifications` | Notification | One row per email in the outbox, including reminders held while sending is off. |
| `reminders_sent` | ReminderSent | One row per invoice per step sent, linked to the email that carried it. |
| `notes` | Note | One row per entry on an invoice's or a customer's append-only notes timeline. |
| `import_runs` | ImportRun | One row per CSV import, with its five result counts. |
| `daily_runs` | DailyRun | One row per business day's reminder run, with a snapshot of what was sent and skipped. |
| `events` | Event | One row per change, in an append-only audit log. |

## Load it

```sh
# SQLite
sqlite3 invoice_reminders.db < schema.sql && sqlite3 invoice_reminders.db < seed.sql
# PostgreSQL
createdb invoice_reminders && psql -v ON_ERROR_STOP=1 -d invoice_reminders -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Balances stay between zero and the invoice amount.** Rule R1 says balances never go below zero, and section 7 rejects an import row whose balance is more than its amount. Two checks hold both, and a third makes paid and written-off invoices carry a zero balance, since a payment equal to the balance marks an invoice paid and R6 writes off by setting the balance to zero. amount_cents keeps the original amount after a write-off.
- **Each invoice gets each step at most once.** Rule R2 says each invoice gets each step at most once, enforced as a unique ReminderSent. The unique key on reminders_sent (invoice_id, step_id) makes a second send of the same step fail, which is what stops a retried or doubled run from chasing a customer twice. One email can list several invoices, so each row points at the email that carried it.
- **The daily run is a row with a unique date.** Section 5 writes one DailyRun per date in the same transaction as the run's emails and ReminderSent rows, and that is what keeps the run to once a day. The build test found that nothing recorded that the day's run had happened, which safe to run twice depends on (gap 39); the unique run_date is the fix. Two people pressing Run now at once then get one run, as section 13 requires.
- **Steps have unique offsets and one Final notice.** The build test found that steps can be renamed and added, so the Final notice couldn't be identified by name, and that two steps sharing an offset made the current step ambiguous (gaps 22 and 23). The spec now gives Step an is_final flag on exactly one step and makes offsets unique, from -365 to 365 days. A partial unique index allows at most one final step; the app keeps it at exactly one.
- **A note belongs to exactly one invoice or one customer.** The build test found that invoice_id or customer_id on Note could mean either or both (gap 58); the spec now says exactly one. A table check refuses a note with both or neither. A customer's page then shows its own notes plus the notes on its invoices, newest first.
- **A broken promise is a note, not a status.** Rule R4 records a promise as promise_date on the invoice and, when it passes unpaid, writes a promise_broken note and clears the date. The build test found that R4 marked a promise broken but no field held that (gap 44). Keeping the history in notes leaves the invoice with one current promise, which is all the run needs to skip it.
- **Held emails are a status in the outbox.** Rule R8 holds every customer reminder in the outbox while sending_enabled is off, so a new install can never email customers by accident. Held is one of the notification statuses, and held emails stay held when sending is turned on later. A held reminder still writes its reminders_sent row, because section 6 counts it as sent.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Invoice Reminders blueprint](https://personalsoftwarefactory.com/blueprints/invoice-reminders), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/invoice-reminders.md](../../blueprints/invoice-reminders.md).
