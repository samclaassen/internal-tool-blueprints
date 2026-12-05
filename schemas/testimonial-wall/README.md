# Customer testimonial management system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/testimonial-wall . Free to copy and adapt (MIT). -->

Seven tables, built around testimonials, where CHECK constraints tie status to permission: approved and published rows must have consent, a withdrawn row keeps the exact wording the customer agreed to as evidence, and only a published testimonial can be featured. A partial unique index allows one featured testimonial, and the public wall reads status, consent and withdrawn_at together. Invitations and testimonials point at each other, so only one side has a foreign key.

- 7 tables, 4 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 46 seed rows from the blueprint
- The blueprint's test build passed 32 of 32 acceptance checks

Files: [schema.sql](schema.sql) (7 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/testimonial-wall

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
  invitations {
    TEXT id PK
    TEXT token UK
    TEXT created_by_id FK
    TEXT testimonial_id UK
  }
  testimonials {
    TEXT id PK
    TEXT invitation_id FK, UK
    TEXT manage_token UK
    TEXT reviewed_by_id FK
  }
  events {
    TEXT id PK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT testimonial_id FK
    TEXT invitation_id FK
  }
  form_attempts {
    TEXT id PK
  }
  people ||--o{ invitations : "created_by_id"
  invitations |o--o| testimonials : "invitation_id"
  people |o--o{ testimonials : "reviewed_by_id"
  people |o--o{ events : "actor_id"
  people |o--o{ notifications : "person_id"
  testimonials |o--o{ notifications : "testimonial_id"
  invitations |o--o{ notifications : "invitation_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | A staff member: member, moderator or admin. Customers have no account. |
| `settings` | Settings | The single row of settings, including the versioned permission sentence shown next to the checkbox. |
| `invitations` | Invitation | A personal link asking one customer for a testimonial, pre-filled with the words they already used. |
| `testimonials` | Testimonial | A customer's words, rating and permission evidence, with its review and publishing status. |
| `events` | Event | One append-only history entry for a testimonial or invitation, with who acted and any note. |
| `notifications` | Notification | An email in the outbox, to a customer or staff member, with its status. |
| `form_attempts` | FormAttempt | One saved form submission's hashed IP and time, for rate limiting. |

## Load it

```sh
# SQLite
sqlite3 testimonial_wall.db < schema.sql && sqlite3 testimonial_wall.db < seed.sql
# PostgreSQL
createdb testimonial_wall && psql -v ON_ERROR_STOP=1 -d testimonial_wall -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Status and permission are checked together.** R4 and R5 make permission a condition of approving and publishing, and R1 and R2 say only the customer's checkbox sets consent. CHECKs make approved and published rows carry consent = TRUE with the exact consent_text, version and time, and make a row that never had consent carry none. A wrong status update therefore fails in the database, not only in the app.
- **Withdrawal keeps the evidence.** R8 sets consent to FALSE, withdrawn_at to now, status to withdrawn and featured to FALSE in one transaction, but keeps consent_text, consent_version and consent_at as evidence of what was agreed and when. The CHECKs follow that: status withdrawn exactly when withdrawn_at is set, and a withdrawn row must still hold its consent time. It cannot be undone; the customer submits again.
- **One featured testimonial, enforced by the database.** R7 allows at most one featured testimonial, only a published one, and asks for a unique index on featured where featured is true where the database supports partial indexes; both engines here do. The build test found R7 let a second moderator silently replace a featured testimonial; the spec now has the Feature request carry the one the moderator saw and refuse it if that changed, which stays in the app.
- **Invitations and testimonials point at each other.** A testimonial records the invitation it came from and an invitation records the testimonial it produced (section 5), which is a cycle. The foreign key sits on testimonials.invitation_id, and invitations.testimonial_id is a plain column. Both are UNIQUE, because an invitation produces at most one testimonial (R17), and a CHECK ties source = invitation to having an invitation_id.
- **History survives a delete; the outbox does not.** R14 lets an admin delete a rejected or withdrawn testimonial with its events, outbox rows and invitation, then write one deleted event that keeps the old id. So events has no foreign keys to testimonials or invitations, while notifications references both with ON DELETE CASCADE. The build test found a notification's testimonial had to be optional for invitation emails and the invitation's Reply-To had nowhere to live; testimonial_id is nullable and reply_to holds the creator's email.
- **Tokens and IP addresses.** manage_token and invitation tokens are unique and at least 24 characters, from a secure random generator (section 5), because the link is the customer's only key. form_attempts stores a SHA-256 hash of the IP plus a server secret, never the raw IP, and the hourly job prunes rows older than 24 hours.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Testimonial Wall blueprint](https://personalsoftwarefactory.com/blueprints/testimonial-wall), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/testimonial-wall.md](../../blueprints/testimonial-wall.md).
