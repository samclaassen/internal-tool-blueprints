# Sales quote management system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/quote-builder . Free to copy and adapt (MIT). -->

Thirteen tables. quotes carries the status, the client link token and the stored totals, quote_lines copies each price-list item's name and price when it is added, and approvals records each manager decision on a discount over the threshold. Money is integer cents and percentages are integer basis points, and an invoice copies the quote's lines and totals instead of recomputing them.

- 13 tables, 6 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 102 seed rows from the blueprint
- The blueprint's test build passed 29 of 29 acceptance checks

Files: [schema.sql](schema.sql) (13 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/quote-builder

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
  clients {
    TEXT id PK
  }
  products {
    TEXT id PK
    TEXT sku UK
  }
  templates {
    TEXT id PK
    TEXT name UK
    TEXT created_by FK
  }
  template_lines {
    TEXT id PK
    TEXT template_id FK
    TEXT product_id FK
  }
  quotes {
    TEXT id PK
    INTEGER number UK
    TEXT owner_id FK
    TEXT client_id FK
    TEXT public_token UK
    TEXT duplicated_from_id FK
  }
  quote_lines {
    TEXT id PK
    TEXT quote_id FK
    TEXT product_id FK
  }
  approvals {
    TEXT id PK
    TEXT quote_id FK
    TEXT requested_by FK
    TEXT decided_by FK
  }
  invoices {
    TEXT id PK
    INTEGER number UK
    TEXT quote_id FK, UK
    TEXT client_id FK
    TEXT created_by FK
  }
  invoice_lines {
    TEXT id PK
    TEXT invoice_id FK
  }
  events {
    TEXT id PK
    TEXT quote_id FK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT quote_id FK
  }
  people |o--o{ templates : "created_by"
  templates ||--o{ template_lines : "template_id"
  products ||--o{ template_lines : "product_id"
  people ||--o{ quotes : "owner_id"
  clients ||--o{ quotes : "client_id"
  quotes |o--o{ quotes : "duplicated_from_id"
  quotes ||--o{ quote_lines : "quote_id"
  products |o--o{ quote_lines : "product_id"
  quotes ||--o{ approvals : "quote_id"
  people ||--o{ approvals : "requested_by"
  people |o--o{ approvals : "decided_by"
  quotes ||--o| invoices : "quote_id"
  clients ||--o{ invoices : "client_id"
  people ||--o{ invoices : "created_by"
  invoices ||--o{ invoice_lines : "invoice_id"
  quotes ||--o{ events : "quote_id"
  people |o--o{ events : "actor_id"
  people |o--o{ notifications : "person_id"
  quotes ||--o{ notifications : "quote_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | A sales rep or manager inside the company. |
| `settings` | Settings | The single row with company details, the approval threshold, default validity, tax and terms, and the next quote and invoice numbers. |
| `clients` | Client | A buying company with its contact, payment terms and tax rate. |
| `products` | Product | One item on the price list, with its unit and price in cents. |
| `templates` | Template | A named bundle of price-list items. |
| `template_lines` | child table of Template | One product, quantity and discount in a template, in order. |
| `quotes` | Quote | A quote with its status, validity, discounts, stored totals, client link and decision details. |
| `quote_lines` | QuoteLine | One line on a quote, with the name, unit and price copied when it was added. |
| `approvals` | Approval | One request for a manager to approve a quote's discount, and the decision. |
| `invoices` | Invoice | The summary of an accepted quote handed to accounting, with copied bill-to details and totals. |
| `invoice_lines` | child table of Invoice | One quote line copied onto the invoice. |
| `events` | Event | One append-only entry in a quote's activity log, by a person, the client or the system. |
| `notifications` | Notification | One in-app update or email in the outbox. |

## Load it

```sh
# SQLite
sqlite3 quote_builder.db < schema.sql && sqlite3 quote_builder.db < seed.sql
# PostgreSQL
createdb quote_builder && psql -v ON_ERROR_STOP=1 -d quote_builder -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Cents and basis points, never decimals.** Section 5 and R1 store money as integer cents and percentages as integer basis points (7.5% is 750). The approval test in section 6, step 10 compares total discount times 10000 with the threshold times the list subtotal, all integers, so exactly 15.0% does not need approval and 15.5% does. Floating-point percentages would make that boundary unreliable.
- **Lines and invoices copy values instead of referencing them.** quote_lines copies the product's name, unit and price when the line is added (R3, R15), so a later price change never touches an existing quote. invoice_lines and the invoice's bill_to columns copy the quote again, and the invoice totals are copied, never recomputed (R13). The spec's bill_to list (client name, contact name, email, address) is stored as four bill_to_ columns.
- **Totals are stored, but recomputed on every save.** Section 5 stores list_cents, discount_cents, tax_cents and total_cents so lists don't recompute, and R2 says the server recomputes them with the section 6 math on every save and never trusts totals from the browser. The rounding is per step, half up, which plain SQL division does differently on SQLite and PostgreSQL, so the math belongs in one app function, not in the database.
- **The client link exists only while a quote is out.** public_token is set on send and cleared on back to draft (section 7). CHECK constraints keep it null in draft, pending_approval and approved, and require it with sent_at in sent and viewed. accepted, declined and expired keep their token so the client page can still show the outcome.
- **The approval's discount is for display only.** Our build test found that Approval stored the discount as whole basis points while section 6 says never to round percentages. approvals.discount_bp is now display-only, rounded half up (17.24% shows as 1724), and whether a quote needs approval is always decided by the integer comparison in section 6, step 10. A CHECK also stops anyone deciding an approval they requested (R5).
- **One foreign key is dropped to break a cycle.** An invoice references its quote and the quote stores its invoice_id, a true cycle. invoices.quote_id keeps the foreign key and is UNIQUE (one invoice per accepted quote, R13); quotes.invoice_id is a plain column with a comment, and a CHECK allows it only on accepted quotes.
- **Events name who acted, including the client and the system.** events has actor_kind (person, client or system) and actor_id only for people, enforced by a CHECK, because the client has no account and the daily job expires quotes. Our build test found R14's "exactly one event per action" contradicted Duplicate and repeat client views; the spec now names both exceptions (duplicated is written on both quotes, and only the first view writes viewed), which the app enforces.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Quote Builder blueprint](https://personalsoftwarefactory.com/blueprints/quote-builder), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/quote-builder.md](../../blueprints/quote-builder.md).
