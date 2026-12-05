# Approval workflow database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/approval-workflow . Free to copy and adapt (MIT). -->

An approval workflow needs six tables: people, rules, requests, steps, events and notifications. The design turns on steps: one row per approver per round, rebuilt every time a request is submitted, so the chain a request actually went through is stored and never recomputed from rules that may have changed since. Each step keeps both the person the rules picked and the person who must act now, and every action adds one row to an append-only events table.

- 6 tables, 7 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 10 seed rows from the blueprint
- The blueprint's test build passed 20 of 20 acceptance checks

Files: [schema.sql](schema.sql) (6 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/approval-workflow

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  people {
    TEXT id PK
    TEXT email UK
    TEXT manager_id FK
    TEXT delegate_id FK
  }
  rules {
    TEXT id PK
    TEXT approver_id FK
  }
  requests {
    TEXT id PK
    INTEGER number UK
    TEXT requester_id FK
  }
  steps {
    TEXT id PK
    TEXT request_id FK
    TEXT assignee_id FK
    TEXT original_assignee_id FK
  }
  events {
    TEXT id PK
    TEXT request_id FK
    TEXT step_id FK
    TEXT actor_id FK
  }
  notifications {
    TEXT id PK
    TEXT person_id FK
    TEXT request_id FK
  }
  people |o--o{ people : "manager_id"
  people |o--o{ people : "delegate_id"
  people ||--o{ rules : "approver_id"
  people ||--o{ requests : "requester_id"
  requests ||--o{ steps : "request_id"
  people ||--o{ steps : "assignee_id"
  people ||--o{ steps : "original_assignee_id"
  requests ||--o{ events : "request_id"
  steps |o--o{ events : "step_id"
  people |o--o{ events : "actor_id"
  people ||--o{ notifications : "person_id"
  requests ||--o{ notifications : "request_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `people` | Person | One row per person who can request, approve or administer, with their manager, delegate and out-of-office date. |
| `rules` | Rule | One row per routing rule in the approval matrix: an approver, a minimum amount and an optional category. |
| `requests` | Request | One row per spend request, with its amount in cents, its status and a pointer to the active step. |
| `steps` | Step | One row per approval step of one round of one request, with its assignee, original assignee and status. |
| `events` | Event | One row per action on a request: the append-only audit log. |
| `notifications` | Notification | One row per message to one person on one channel, written before sending so it can be retried. |

## Load it

```sh
# SQLite
sqlite3 approval_workflow.db < schema.sql && sqlite3 approval_workflow.db < seed.sql
# PostgreSQL
createdb approval_workflow && psql -v ON_ERROR_STOP=1 -d approval_workflow -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **The chain is stored as rows, one per step per round.** Section 6 builds the chain when a request is submitted, and section 7 rebuilds it from scratch on every resubmission. Storing each step with a round number keeps the earlier rounds for the audit trail, and rule R9 holds for free: changing a rule cannot alter a chain that already exists. A schema that computes the chain from the rules at read time shows a different history after every rule change.
- **Each step has an assignee and an original assignee.** Section 5 keeps who the rules picked (original_assignee_id) apart from who must act now (assignee_id), because delegation, escalation and reassignment in section 12 all move a step to someone else. Both columns are needed to show "delegated from Maya" in the chain. The build test found the spec did not say what to display when a delegated step later escalates (gap 9); section 9 now shows both hops, and the events table carries the from and to of each one.
- **A partial unique index allows one active step per request.** Section 3 makes the chain sequential with one approver per step, so two active steps on one request is always a bug. The unique index on steps (request_id) where status is active makes the database refuse it. This supports the edge case in section 13, where two approvers click at the same time on stale screens and the second must fail.
- **requests.current_step_id has no foreign key.** A request points at its active step and every step points at its request, which is a cycle. PostgreSQL will not create a reference to a table that does not exist yet, so the schema keeps the foreign key on steps.request_id and leaves current_step_id as a plain column. The app sets it in the same transaction that activates the step.
- **Events are insert-only, and the database is not what enforces it.** Rule R5 says every action writes exactly one event and events are never edited or deleted. Portable SQL has no way to forbid updates without triggers, which this schema avoids, so the rule is a comment on the table and a property of the app: give it no code path that updates or deletes an event. The data column holds JSON as text (old and new amount, from and to assignee) because a JSON column type is not portable between the two engines.
- **Amounts are integer cents with a check above zero.** Section 3 and rule R6 store amounts as integer cents in one currency, so there is no currency column and no decimal type. The routing comparison in section 6 (amount_cents >= min_amount_cents) is then exact integer arithmetic. A rule's minimum of 0 means any amount, and a rule with an empty category applies to every category.
- **Rules the database cannot check stay in the app.** A requester never approves their own request (R2), nobody approves twice in one round (R10) and reporting lines cannot loop (R11). Each of these compares rows with other rows, so none fits in a CHECK constraint. The build test found that the admin screen allowed reporting loops, which breaks routing (gap 3, fixed by R11); the schema names these rules in comments on the tables so whoever builds the app sees them.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Approval Workflow blueprint](https://personalsoftwarefactory.com/blueprints/approval-workflow), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/approval-workflow.md](../../blueprints/approval-workflow.md).
