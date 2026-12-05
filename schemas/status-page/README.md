# Status page database schema

<!-- Mirrored from https://personalsoftwarefactory.com/schemas/status-page . Free to copy and adapt (MIT). -->

Sixteen tables. The design rests on status_changes, an append-only log of every component status change that uptime and the 90-day bars are computed from, and on incident_updates with a child table of the component statuses each update set, which decides who gets emailed. A component's current status is stored for the page, but R6 defines it as the worst status still set by open incidents and running maintenance. Subscribers follow either all components or a list of them.

- 16 tables, 2 indexes
- Verified on SQLite 3.53.4 and PostgreSQL 19.0 (PGlite 0.6.1) on 2026-12-04
- 49 seed rows from the blueprint
- The blueprint's test build passed 18 of 18 acceptance checks

Files: [schema.sql](schema.sql) (16 tables) and [seed.sql](seed.sql) (the blueprint's seed data). The page with the full column reference, the design decisions and example queries: https://personalsoftwarefactory.com/schemas/status-page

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
  component_groups {
    TEXT id PK
    TEXT name UK
  }
  templates {
    TEXT id PK
  }
  components {
    TEXT id PK
    TEXT name UK
    TEXT group_id FK
    TEXT automation_token UK
    TEXT template_id FK
  }
  template_components {
    TEXT template_id PK, FK
    TEXT component_id PK, FK
  }
  incidents {
    TEXT id PK
    INTEGER number UK
    TEXT created_by FK
    TEXT related_to FK
  }
  incident_updates {
    TEXT id PK
    TEXT incident_id FK
    TEXT author_id FK
  }
  incident_update_components {
    TEXT update_id PK, FK
    TEXT component_id PK, FK
  }
  maintenance_windows {
    TEXT id PK
    INTEGER number UK
  }
  maintenance_components {
    TEXT maintenance_id PK, FK
    TEXT component_id PK, FK
  }
  status_changes {
    TEXT id PK
    TEXT component_id FK
    TEXT incident_id FK
    TEXT maintenance_id FK
  }
  subscribers {
    TEXT id PK
    TEXT email UK
    TEXT confirm_token UK
    TEXT manage_token UK
  }
  subscriber_components {
    TEXT subscriber_id PK, FK
    TEXT component_id PK, FK
  }
  events {
    TEXT id PK
  }
  notifications {
    TEXT id PK
    TEXT incident_id FK
    TEXT maintenance_id FK
  }
  component_groups |o--o{ components : "group_id"
  templates |o--o{ components : "template_id"
  templates ||--o{ template_components : "template_id"
  components ||--o{ template_components : "component_id"
  team_members |o--o{ incidents : "created_by"
  incidents |o--o{ incidents : "related_to"
  incidents ||--o{ incident_updates : "incident_id"
  team_members |o--o{ incident_updates : "author_id"
  incident_updates ||--o{ incident_update_components : "update_id"
  components ||--o{ incident_update_components : "component_id"
  maintenance_windows ||--o{ maintenance_components : "maintenance_id"
  components ||--o{ maintenance_components : "component_id"
  components ||--o{ status_changes : "component_id"
  incidents |o--o{ status_changes : "incident_id"
  maintenance_windows |o--o{ status_changes : "maintenance_id"
  subscribers ||--o{ subscriber_components : "subscriber_id"
  components ||--o{ subscriber_components : "component_id"
  incidents |o--o{ notifications : "incident_id"
  maintenance_windows |o--o{ notifications : "maintenance_id"
```

## Tables

| Table | Implements | What a row is |
|---|---|---|
| `settings` | Settings | The one row with the page name, company name, time zone, sender, sign-in domain and public address. |
| `team_members` | TeamMember | A person on the team who can sign in, as an admin or a responder. |
| `component_groups` | ComponentGroup | A heading on the public page that components are listed under. |
| `templates` | Template | A saved incident title and first message, used by people and by automation. |
| `components` | Component | A part of the product with its current status, automation token and template. |
| `template_components` | child table of Template | A component a template sets, with the status it sets. |
| `incidents` | Incident | An incident, from draft to resolved, with its impact, times and postmortem. |
| `incident_updates` | IncidentUpdate | One timed update on an incident; a draft's text is its unpublished first update. |
| `incident_update_components` | child table of IncidentUpdate | A component status set by one update (the update's component_statuses). |
| `maintenance_windows` | Maintenance | A scheduled maintenance window with its start, end, status and notify flag. |
| `maintenance_components` | child table of Maintenance | A component a maintenance window puts under maintenance. |
| `status_changes` | StatusChange | One change of a component's status, with the incident or maintenance and the actor behind it. |
| `subscribers` | Subscriber | An email address subscribed to updates, with its confirmation and unsubscribe state. |
| `subscriber_components` | child table of Subscriber | A component a subscriber follows when they don't follow all of them. |
| `events` | Event | One entry in the append-only activity log, naming its actor. |
| `notifications` | Notification | One email in the outbox with its subject, headers, attempts and status. |

## Load it

```sh
# SQLite
sqlite3 status_page.db < schema.sql && sqlite3 status_page.db < seed.sql
# PostgreSQL
createdb status_page && psql -v ON_ERROR_STOP=1 -d status_page -f schema.sql -f seed.sql
```

SQLite enforces foreign keys only when the connection asks for it: run `PRAGMA foreign_keys = ON;` when your app opens the database.

## Design decisions

- **Uptime comes from an append-only status log.** status_changes gets a row for every status change and rows are never edited (R2), because section 6 computes uptime and each day's bar only from this log. The build test found the spec didn't say what a component's status was before its first row, so every component now gets an operational row when it is created, as the seed does. Uptime itself needs date arithmetic, which differs between engines, so it belongs in the app, not in portable SQL.
- **An update's component statuses are a child table.** IncidentUpdate's component_statuses is a list of component and status pairs, stored as incident_update_components. R9 emails subscribers of every component any published update of the incident has set, which the build test found had first been read as only the latest update's components; with a child table that is one join. A CHECK keeps under_maintenance out, since only maintenance sets it (section 7).
- **A draft's text is its first update.** There is no draft message column on incidents. The build test found a draft had nowhere to keep its message, and section 5 now says a draft's text is its first IncidentUpdate with published_at NULL. The incident's number is given when the draft is created and started_at is set on publishing, which a CHECK ties to the status.
- **Subscribers follow all components or a list.** all_components is a boolean and subscriber_components holds the list when it is FALSE. R9 sends each update once per subscriber who follows all components or at least one affected component, and unconfirmed or unsubscribed addresses get nothing. Outbox rows keep only to_email with no foreign key, so removing a subscriber (screen 7) deletes the row and leaves emails already written.
- **Postmortems only on resolved incidents.** postmortem is Markdown up to 20,000 characters and a CHECK allows it only when the status is resolved, as section 5 says. The build test found postmortems had no rules and no time; postmortem_at now records when it was posted, for the feed.
- **Current status is stored, but R6 defines it.** components.status holds the status the page shows, so the page and the JSON API read it directly. R6 says it is always the worst of the latest status each open incident set for it and under maintenance for each running window, or operational; the app must recompute it on every incident or maintenance change, which no portable constraint can do.

## What was not tested

- MySQL, MariaDB, SQL Server and Oracle. The file avoids engine-specific syntax, but it was not run on them.
- Other versions of SQLite and PostgreSQL than the two named above.
- PostgreSQL as a server. The PostgreSQL run used PGlite, which is PostgreSQL compiled to run in-process.
- Production load. The check loads the seed rows and runs the example queries; it says nothing about performance with real volumes.
- Migrations. This is a schema for a new database, not a path from an existing one.

## The blueprint

This schema is section 5 of the [Status Page blueprint](https://personalsoftwarefactory.com/blueprints/status-page), which also has the business rules, the screens, the phased build prompts and the acceptance checks. In this repository: [blueprints/status-page.md](../../blueprints/status-page.md).
