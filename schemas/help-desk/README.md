# Help desk ticketing system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/help-desk . Free to copy and adapt (MIT). -->

Nine tables. tickets carries the design: one assignee, six statuses, a stored first-response due time and a version number for stale-reply checks, with table CHECKs that keep a new ticket unassigned and a solved ticket owned. messages holds the thread and the email Message-IDs that threading and duplicate detection rely on, and notifications is the outbox every email passes through.

- 9 tables, 8 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 19 seed rows from the blueprint
- The blueprint's test build passed 24 of 24 acceptance checks

Files: [schema.sql](schema.sql) (9 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/help-desk

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  agents {
    TEXT id PK
    TEXT email UK
  }
  settings {
    INTEGER id PK
  }
  requesters {
    TEXT id PK
    TEXT email UK
  }
  tickets {
    TEXT id PK
    INTEGER number UK
    TEXT requester_id FK
    TEXT assignee_id FK
    TEXT follow_up_of FK
  }
  messages {
    TEXT id PK
    TEXT ticket_id FK
    TEXT author_agent_id FK
    TEXT email_message_id UK
  }
  canned_replies {
    TEXT id PK
    TEXT created_by FK
  }
  events {
    TEXT id PK
    TEXT ticket_id FK
    TEXT actor_agent_id FK
  }
  notifications {
    TEXT id PK
    TEXT ticket_id FK
  }
  form_submissions {
    TEXT id PK
  }
  requesters ||--o{ tickets : "requester_id"
  agents |o--o{ tickets : "assignee_id"
  tickets |o--o{ tickets : "follow_up_of"
  tickets ||--o{ messages : "ticket_id"
  agents |o--o{ messages : "author_agent_id"
  agents ||--o{ canned_replies : "created_by"
  tickets |o--o{ events : "ticket_id"
  agents |o--o{ events : "actor_agent_id"
  tickets |o--o{ notifications : "ticket_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `agents` | Agent | A support team member who answers tickets; deactivated, never deleted. |
| `settings` | Settings | The single row of company settings, first-response targets, auto-close days and the ticket number counter. |
| `requesters` | Requester | A customer who wrote in by email or the web form. |
| `tickets` | Ticket | One support request with its status, priority, assignee and first-response times. |
| `messages` | Message | One entry in a ticket's thread: a requester email, a public reply or an internal note. |
| `canned_replies` | CannedReply | A saved reply an agent can insert and edit before sending. |
| `events` | Event | One append-only history entry for a ticket action or a requester deletion. |
| `notifications` | Notification | One outgoing email in the outbox, with its send status and attempts. |
| `form_submissions` | FormSubmission | One public support form submission, kept to rate-limit by IP hash. |

## Load it

```sh
# SQLite
sqlite3 help_desk.db < schema.sql && sqlite3 help_desk.db < seed.sql
# PostgreSQL
createdb help_desk && psql -v ON_ERROR_STOP=1 -d help_desk -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Ticket numbers come from a stored counter.** Section 5 says numbers run from 1001 and are taken from a stored counter, last_ticket_number, that deleting tickets never lowers. It lives on the one settings row, and tickets.number is UNIQUE with a floor of 1001. Taking MAX(number) + 1 instead would reuse a number after R14 deletes the newest tickets, and an old reply with that number in its subject could thread into a stranger's ticket. The build test found section 5 had nowhere to store this counter; it was added.
- **The first-response due time is stored, not computed.** R5 sets first_response_due_at at creation from the priority's target and recalculates it only while there is no first response. Storing it lets the queue sort waiting tickets by due time with a plain ORDER BY, and keeps the deadline fixed once an agent has replied, even if the priority or the settings change later.
- **Status rules that fit one row are CHECK constraints.** R1 means a new ticket has no assignee and no first response; R4 means a solved or closed ticket has an assignee; section 6 means solved_at is set exactly when the ticket is solved or closed and closed_at exactly when it is closed. The transitions themselves (never back to new, only the job closes) stay in the app, because they compare a row with its previous state.
- **Message-IDs are unique and live on messages.** R11 threads an inbound email by its In-Reply-To or References headers, and R12 ignores an email whose Message-ID was already received; a UNIQUE email_message_id makes the duplicate check a constraint, not a race. The build test found that "the last email in the thread" could pick an internal note for In-Reply-To; R8 now names only emails, and a CHECK here keeps a note's Message-ID empty.
- **Deleting a requester cascades.** R14 removes a requester's tickets, messages and outbox rows and keeps one requester_deleted event with no ticket and no personal data. ON DELETE CASCADE from requesters to tickets, and from tickets to messages, events and notifications, does that in one DELETE. The kept event has an empty ticket_id, so the cascade cannot reach it.
- **A version column for stale replies.** R13 stops a reply when the ticket changed since the agent opened it. tickets.version starts at 1 and goes up on every change; the app sends the version it showed and refuses the write when it no longer matches. Without it, two agents answer the same customer, which is the problem section 1 starts from.
- **Rate limiting and retries have their own columns.** The build test found section 5 had nowhere to store the support form's rate limit, the ticket counter or email retry attempts. form_submissions keeps only a salted IP hash and a time, and notifications.attempts is capped at 6 by a CHECK, the total section 10 allows.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Help Desk blueprint](https://personalsoftwarefactory.com/blueprints/help-desk), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/help-desk.md](../../blueprints/help-desk.md).
