# Feature request tracking system database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/feature-requests . Free to copy and adapt (MIT). -->

Fifteen tables around posts and votes. A vote is keyed on post and customer, so each customer counts once, and a vote a team member adds on a customer's behalf must say where it came from. Revenue behind an idea is never stored: it is the monthly revenue of the distinct accounts whose customers voted, matched by email domain. Status changes are an append-only log, and a merged duplicate keeps a pointer to the idea it was merged into.

- 15 tables, 2 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 7 seed rows from the blueprint
- The blueprint's test build passed 17 of 17 acceptance checks

Files: [schema.sql](schema.sql) (15 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/feature-requests

## Diagram

Primary, foreign and unique key columns only; every column is in schema.sql and on the page.

```mermaid
erDiagram
  settings {
    INTEGER id PK
  }
  team_members {
    TEXT id PK
    TEXT email UK
  }
  accounts {
    TEXT id PK
    TEXT domain UK
  }
  customers {
    TEXT id PK
    TEXT email UK
    TEXT account_id FK
  }
  posts {
    TEXT id PK
    INTEGER number UK
    TEXT author_customer_id FK
    TEXT author_team_id FK
    TEXT merged_into_id FK
  }
  votes {
    TEXT post_id PK, FK
    TEXT customer_id PK, FK
    TEXT added_by_team_id FK
  }
  follows {
    TEXT post_id PK, FK
    TEXT customer_id PK, FK
  }
  comments {
    TEXT id PK
    TEXT post_id FK
  }
  status_changes {
    TEXT id PK
    TEXT post_id FK
  }
  changelog_entries {
    TEXT id PK
  }
  changelog_entry_posts {
    TEXT changelog_entry_id PK, FK
    TEXT post_id PK, FK
  }
  events {
    TEXT id PK
  }
  notifications {
    TEXT id PK
  }
  sign_in_links {
    TEXT id PK
    TEXT token_hash UK
  }
  sessions {
    TEXT id PK
    TEXT customer_id FK
    TEXT team_member_id FK
  }
  accounts |o--o{ customers : "account_id"
  customers |o--o{ posts : "author_customer_id"
  team_members |o--o{ posts : "author_team_id"
  posts |o--o{ posts : "merged_into_id"
  posts ||--o{ votes : "post_id"
  customers ||--o{ votes : "customer_id"
  team_members |o--o{ votes : "added_by_team_id"
  posts ||--o{ follows : "post_id"
  customers ||--o{ follows : "customer_id"
  posts ||--o{ comments : "post_id"
  posts ||--o{ status_changes : "post_id"
  changelog_entries ||--o{ changelog_entry_posts : "changelog_entry_id"
  posts ||--o{ changelog_entry_posts : "post_id"
  customers |o--o{ sessions : "customer_id"
  team_members |o--o{ sessions : "team_member_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The single row of board settings, including the team's email domain and the daily post limit. |
| `team_members` | TeamMember | Someone on the product team, an admin or a member. |
| `accounts` | Account | A paying customer company with its email domain and monthly revenue in cents. |
| `customers` | Customer | A customer who signed in by email, matched to an account by domain. |
| `posts` | Post | An idea on the board, with its status, latest status note, and the idea it was merged into, if any. |
| `votes` | Vote | One customer's vote on one idea, possibly added by a team member on their behalf. |
| `follows` | Follow | A customer following an idea for status and comment emails. |
| `comments` | Comment | A public or internal comment on an idea. |
| `status_changes` | StatusChange | One append-only change of an idea's status, with its note and who made it. |
| `changelog_entries` | ChangelogEntry | A changelog entry, a draft until it is published. |
| `changelog_entry_posts` | child table of ChangelogEntry | One shipped idea linked from a changelog entry (the spec's post_ids list). |
| `events` | Event | An append-only audit entry, including every export. |
| `notifications` | Notification | An email in the outbox, written before it is sent, with its status. |
| `sign_in_links` | SignInLink | A one-time sign-in link, stored only as a hash of its token. |
| `sessions` | Session | A signed-in session for one customer or one team member. |

## Load it

```sh
# SQLite
sqlite3 feature_requests.db < schema.sql && sqlite3 feature_requests.db < seed.sql
# PostgreSQL
createdb feature_requests && psql -v ON_ERROR_STOP=1 -d feature_requests -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **One vote per customer per idea.** Section 5 makes Vote unique on post and customer, so votes uses (post_id, customer_id) as its primary key. That also makes merging safe: moving a duplicate's votes to the target can skip customers who already voted there, which is how "Dark theme please" (3 votes) merged into "Dark mode" (48) gives 50, not 51 (section 6).
- **Votes on a customer's behalf carry their source.** R7 lets a team member add a vote for a customer, records who added it, and requires a note on where the request came from. A CHECK ties the two together: added_by_team_id and note are both set or both empty, so a customer's own vote never has a note and a team-added vote always does.
- **Revenue behind an idea is computed, never stored.** Section 6 defines it as the sum of mrr_cents over distinct accounts with at least one vote, worked out from current data, so an MRR change or a customer's new domain updates every idea at once (section 13). There is no revenue column; a query joins votes to customers to accounts and sums each account once.
- **"A customer or a team member" is a kind plus an id.** Comment.author, StatusChange.by and Event.actor can each be a customer or a team member. The build test found the spec didn't say which they point to; the spec now stores the kind and the id. Those columns have no foreign key because one column can't reference two tables; posts and sessions, which the spec gives two separate id columns, use two foreign keys and a CHECK that exactly one is set.
- **Changelog links are a child table.** The build test found ChangelogEntry had no draft state and didn't say how post_ids is stored. An empty published_at now means a draft, and the list of post ids is the changelog_entry_posts table, one row per linked idea. Which ideas may be linked (shipped, not merged or hidden, R6) depends on the post's current state, so the app checks it.
- **Status changes are a log with renamed columns.** StatusChange is append-only and has no id in the spec; status_changes adds an id primary key so each row can be referenced, as the spec's other logs can. Its fields from and to are SQL reserved words, so they are from_status and to_status. CHECKs refuse a change to the status an idea already has (section 7) and a decline without a note.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Feature Requests blueprint](https://personalsoftwarefactory.com/blueprints/feature-requests), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/feature-requests.md](../../blueprints/feature-requests.md).
