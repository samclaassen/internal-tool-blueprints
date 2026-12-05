# Inventory management system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/inventory-tracker . Free to copy and adapt (MIT). -->

Eleven tables. The design rests on movements: on-hand stock is never stored on the item, it is the sum of an append-only movements table, with CHECK constraints that tie each movement type to its sign, reason and source. Purchase orders, their lines and stock counts feed movements, and a partial unique index allows only one open or submitted count per location.

- 11 tables, 2 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 23 seed rows from the blueprint
- The blueprint's test build passed 21 of 21 acceptance checks

Files: [schema.sql](schema.sql) (11 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/inventory-tracker

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  locations {
    TEXT id PK
    TEXT name UK
    TEXT code UK
  }
  people {
    TEXT id PK
    TEXT email UK
    TEXT default_location_id FK
  }
  suppliers {
    TEXT id PK
  }
  items {
    TEXT id PK
    TEXT sku UK
    TEXT barcode UK
    TEXT supplier_id FK
  }
  purchase_orders {
    TEXT id PK
    TEXT number UK
    TEXT supplier_id FK
    TEXT created_by FK
  }
  po_lines {
    TEXT id PK
    TEXT po_id FK
    TEXT item_id FK
  }
  counts {
    TEXT id PK
    TEXT number UK
    TEXT location_id FK
    TEXT started_by FK
    TEXT submitted_by FK
    TEXT approved_by FK
  }
  count_lines {
    TEXT count_id PK, FK
    TEXT item_id PK, FK
  }
  movements {
    TEXT id PK
    TEXT item_id FK
    TEXT location_id FK
    TEXT po_line_id FK
    TEXT count_id FK
    TEXT person_id FK
  }
  events {
    TEXT id PK
    TEXT actor FK
  }
  notifications {
    TEXT id PK
  }
  locations |o--o{ people : "default_location_id"
  suppliers ||--o{ items : "supplier_id"
  suppliers ||--o{ purchase_orders : "supplier_id"
  people ||--o{ purchase_orders : "created_by"
  purchase_orders ||--o{ po_lines : "po_id"
  items ||--o{ po_lines : "item_id"
  locations ||--o{ counts : "location_id"
  people ||--o{ counts : "started_by"
  people |o--o{ counts : "submitted_by"
  people |o--o{ counts : "approved_by"
  counts ||--o{ count_lines : "count_id"
  items ||--o{ count_lines : "item_id"
  items ||--o{ movements : "item_id"
  locations ||--o{ movements : "location_id"
  po_lines |o--o{ movements : "po_line_id"
  counts |o--o{ movements : "count_id"
  people ||--o{ movements : "person_id"
  people |o--o{ events : "actor"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `locations` | Location | A place where stock is kept, such as the store room or a van, with the short code printed on its label. |
| `people` | Person | Someone who can sign in, with their role and the location their Use button starts at. |
| `suppliers` | Supplier | A supplier that purchase orders are emailed to, with its lead time in days. |
| `items` | Item | A stocked item with its SKU, unit, latest unit cost, reorder point, reorder quantity and supplier. |
| `purchase_orders` | PurchaseOrder | An order to one supplier, from draft to received or cancelled. |
| `po_lines` | POLine | One item on a purchase order, with the quantity ordered, the quantity received so far and the unit cost. |
| `counts` | Count | A stock count of one location, from open to approved or cancelled. |
| `count_lines` | CountLine | One item on a count: the quantity expected when the count started and the quantity counted. |
| `movements` | Movement | One signed change to one item's quantity at one location; the sum of movements is the stock on hand. |
| `events` | Event | An append-only audit entry: who did what, when, with details. |
| `notifications` | Notification | An email in the outbox, written before it is sent, with its status. |

## Load it

```sh
# SQLite
sqlite3 inventory_tracker.db < schema.sql && sqlite3 inventory_tracker.db < seed.sql
# PostgreSQL
createdb inventory_tracker && psql -v ON_ERROR_STOP=1 -d inventory_tracker -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **On-hand stock is the sum of movements.** Section 5 makes the movement log the source of truth: the on-hand quantity is the sum of movements, and R2 says movements are never edited or deleted. So items has no quantity column. The spec allows a balance table for speed if it is updated in the same transaction as each movement; this schema leaves it out, and the index on movements (item_id, location_id) serves the sums.
- **Each movement type is tied to its sign, reason and source.** Section 6 fixes the direction of each action: use is negative, receive is positive and comes from a purchase order line, a move carries a transfer_id, a count movement carries its count, and an adjust needs a reason. The build test found two gaps here: an empty location had no defined opening balance, and nothing stopped a Found adjustment from removing stock. The spec now says only opening balances may be 0, Damaged and Lost only remove, and Found only adds, and each of these is a CHECK on movements.
- **SKUs and location codes are stored in capitals.** Section 5 says SKUs are unique regardless of case and stored in capitals because labels link to /i/<sku>, and location codes are stored in capitals too. The build test found that SKUs, codes and barcodes had no format at all, though SKUs and codes go into label URLs. A CHECK that the value equals upper(value) makes a plain UNIQUE constraint case-insensitive on both engines; the allowed characters are left to the app.
- **One open or submitted count per location.** Section 13 refuses a new count at a location while another there is open or submitted. The build test found that only an open count blocked a new one, so a submitted count awaiting review didn't, and approving both would correct the same stock twice. A partial unique index on counts (location_id) WHERE status IN ('open', 'submitted') enforces it in the database.
- **A line can never be received past its ordered quantity.** Section 7 refuses receiving more than is outstanding on a line ("Ordered 8, 0 received; you can receive up to 8.") and allows one line per item on an order. So po_lines has CHECK (qty_received BETWEEN 0 AND qty_ordered) and UNIQUE (po_id, item_id). Extra units that arrive anyway are recorded by an admin as a Found adjustment, not as a receipt.
- **The outbox records when each email was written.** Section 10 writes every email to the outbox before sending it and keeps it, with status logged when no provider is configured. The build test found the outbox record had no timestamp, so the Outbox screen couldn't show when an email was written. notifications has a written_at column for it.
- **Cross-row rules stay in the app.** No negative stock (R1), the low stock flag (R4), blind counts and the changed-during-count flag (R7), and archiving only empty items (R8) depend on sums across rows or on who is asking. Portable SQL cannot enforce them, so they are named in comments on the tables. R1 must check and write in one transaction so two people taking the last unit cannot both succeed.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Inventory Tracker blueprint](https://personalsoftwarefactory.com/blueprints/inventory-tracker), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/inventory-tracker.md](../../blueprints/inventory-tracker.md).
