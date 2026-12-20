<!-- Mirrored from https://personalsoftwarefactory.com/blueprints/creative-proofing . The page has a labelled drawing, build-or-buy notes and the build-test results. Free to copy and adapt for your own team. -->

# Creative Proofing

Blueprint BP-040 · Department: Marketing · Replaces: Filestage, feedback by email on attached PDFs
For teams of 2 to 50 people who send designs and documents to clients or colleagues for sign-off.

> How to use this file: paste this whole document into your AI builder (Claude, ChatGPT, Cursor, Lovable, Replit, Type) as context. Then send the build prompts in section 15 one at a time. Do not move to the next phase until the acceptance checks for the current phase pass.

---

## 1. The problem

"Client feedback comes back as a reply-all with three PDFs attached, and nobody knows which version was approved."

A small agency or in-house marketing team sends a menu board, a brochure or an email banner to a client for review. The client marks up a screenshot, a colleague replies with different notes on an older draft, and the designer works out by hand which comments still apply. When the job goes to print, the only proof that the client approved it is somewhere in an inbox.

This blueprint is a review app for image and PDF files. The team uploads a version and picks who must approve it: colleagues with an account, and people outside the company who get a personal link and need no account. Reviewers pin comments to a spot on the image or a page of the PDF, then approve or ask for changes. A new version starts a new round, the comments from the last round that are still open come along as a checklist, reminders go out the day before a due date and the day after it passes, and every decision is kept with who made it and when.

## 2. What the real product does

Research basis: Filestage's pricing page (filestage.io/pricing), December 2026.

What we verified:

1. **Free, $0:** 1 active project at a time, 5 new files a month, 10 team members, and reviewers who comment and approve from a link without an account.
2. **Starter:** the page lists $199 a month in one set of prices and $249 a month in the other. Its FAQ says yearly plans come with two months free compared with monthly pricing, so the lower figure is the yearly rate. It adds unlimited active projects and files, due dates and reminders, side-by-side version comparison, password-protected review links and custom branding. 10 team members are included; more are sold in bundles of 5.
3. **Business:** $329 a month in the first set of prices and $399 in the second. It adds automation rules, review checklists, more decision options (approve with changes, reject), a PDF report of a review, webhooks and an API.
4. **Enterprise:** priced on request, with single sign-on, audit logs and a choice of data location.

A team that needs due dates and reminders starts at Starter: $2,388 a year on the yearly rate, or $2,988 a year month to month.

### What this blueprint keeps

Projects that group the files for one client; assets with numbered versions; PNG, JPEG and PDF files kept in private storage; internal reviewers with an account and outside reviewers with a personal link; comments pinned to a point on an image or tied to a PDF page; internal notes the client never sees; approve and request changes per reviewer per version, with one status per asset worked out from them; a new round for every version, with the previous round's open comments carried over as a checklist; due dates with a reminder the day before and an overdue reminder the day after; an approval summary on every approved asset; archiving; and a CSV log of every decision.

### What this blueprint deliberately leaves out

Video, audio, website and HTML review; drawing tools (pens, shapes, highlights); side-by-side and overlay comparison of versions; review rounds in several stages, one group after another; password-protected links; automation rules, AI checks of grammar or brand rules; custom branding; single sign-on; and Slack or Teams messages.

## 3. Scope of v1

- One company, one time zone (Settings). Every date in the app, the emails and the export is a calendar date in that zone, written like "Fri Oct 16" on screens and in emails.
- Files are PNG, JPEG or PDF, at most 25 MB (26,214,400 bytes) each, kept in private storage. Nobody can open a file by guessing its address.
- Staff sign in with Google sign-in limited to company_domain or, where that is not available, a one-time sign-in link emailed to them that works once within 15 minutes. Sign-in links are not written to the Notification outbox. Outside reviewers never get an account: each one gets a personal link per asset.
- Email through an outbox. If no email provider is configured, emails are logged, not sent.

## 4. Roles

| Role | Who | Can do |
|---|---|---|
| Admin | Studio or marketing manager | Everything a member can do, plus People, Settings, the Outbox, the Events log and Run job now. |
| Member | Designers, writers, account managers, the creative director | Create projects and assets, upload versions, change due dates and owners, add and remove reviewers, comment, write internal notes, resolve comments, archive and unarchive assets, export. Approve or request changes only on assets where they are an assigned reviewer. |
| Outside reviewer | A client contact or anyone without an account | Through their personal link only: view the current version of that one asset, comment, approve or request changes. |

Every staff member can see every project and asset. The server enforces every permission in this table, including on direct requests. A member who opens an admin screen or sends its request gets "Only admins can do this."; a request from someone not signed in goes to the sign-in page.

## 5. Data model

All IDs are strings. Timestamps in UTC. Text limits count characters after trimming spaces at both ends; text outside its limits is refused with a message naming the field and its limits, for example "Give the project a name of 1 to 80 characters.". Sign-in sessions and the development clock offset are kept wherever the platform keeps them; they are not part of this model.

**Settings** (one row): company_name (text, 1 to 80), company_domain (text, for example fernhill.example; addresses on it are staff), time_zone (IANA name), reminder_time (HH:MM, default 09:00), from_name (text).

**Person** (staff): id, name (2 to 80), email (unique, stored lowercase), role: admin | member, active (boolean, default true). A new person's email must be on company_domain ("Staff emails must be on <company_domain>.") and not already used ("<email> is already on the team.").

**Project**: id, name (1 to 80, unique ignoring case), client_name (1 to 80), created_at.

**Asset**: id, project_id, title (1 to 80, unique within its project ignoring case), owner_id (an active Person), approved_at (timestamp or empty; set when the asset becomes Approved, cleared when it leaves Approved), archived_at (timestamp or empty), created_at. The status is not stored; it is worked out from the decisions (section 6).

**Version**: id, asset_id, number (1, 2, 3 and so on, unique per asset, never reused), file_name (as uploaded), file_type: png | jpeg | pdf, page_count (whole number of 1 or more for PDFs; empty for images), storage_key (assets/<asset id>/v<number>.<png, jpg or pdf>), note (0 to 500, optional, what changed; a longer one gets "Keep the note to 500 characters or fewer."), due_on (date), due_set_at (timestamp: when due_on was last set, at upload or by a change), uploaded_by (Person), uploaded_at. The current version of an asset is the one with the highest number.

**AssetReviewer**: id, asset_id, kind: internal | external, person_id (internal only), name (external only, 2 to 80), email (external only, stored lowercase), token (external only: at least 32 URL-safe characters from a cryptographic random source, unique), added_at, removed_at (timestamp or empty). An active reviewer is one with no removed_at.

**Decision**: id, version_id, reviewer_id (AssetReviewer), value: pending | approved | changes_requested, decided_at (timestamp, empty while pending), reminded_due_soon_at and reminded_overdue_at (timestamps or empty). One row per version and reviewer.

**Comment**: id, version_id, visibility: shared | internal, number (shared comments only: 1, 2, 3 in order of creation per version; internal notes have none), author_person_id or author_reviewer_id (exactly one of the two), body (1 to 2000), pin_x and pin_y (whole numbers 0 to 100, both or neither, images only), page (whole number from 1 to the version's page_count, PDFs only, optional), resolved_at and resolved_by (Person; empty while open), created_at.

**Event** (append-only) and **Notification** (outbox): id, at, actor, type, data; and id, kind, to_email, subject, body, status: queued | sent | failed | logged, error, created_at. An event's actor is the Person's id, "reviewer:<AssetReviewer id>" for an outside reviewer (with their name kept in data), or "system" for the job.

## 6. Review status

An asset's status is worked out every time it is shown, from its current version and the decisions of its active reviewers on that version:

1. Archived, if archived_at is set.
2. Draft, if it has no version yet.
3. Changes requested, if any active reviewer's decision on the current version is changes_requested.
4. Approved, if the asset has at least one active reviewer and every active reviewer's decision on the current version is approved.
5. In review, otherwise (at least one active reviewer is pending and nobody has asked for changes).

An asset is **Overdue** when its status is In review and the current version's due_on is before today in the company time zone. Due today is not overdue. A Changes requested asset is never overdue: the next step is the team's, not the reviewers'.

Whenever an asset's status becomes Approved, by any action, approved_at is set to that moment and the owner is emailed. Whenever it leaves Approved for In review or Changes requested, approved_at is cleared. Archiving and unarchiving don't change approved_at and send no email; an unarchived asset shows the status the rules give it.

### Worked examples (seed data in section 14; today is Thursday, October 15, 2026)

| Asset | Current version | Decisions on it | Status |
|---|---|---|---|
| Spring menu board | v2, due Fri Oct 16 | Rafael Ortiz approved, Dana Price pending | In review |
| Spring launch email header | v1, due Wed Oct 14 | Dana Price and Leo Park pending | In review, Overdue |
| Patient brochure | v1, due Wed Oct 14 | Maya Chen approved, Ana Brooks changes requested | Changes requested, not overdue |
| Loyalty card | v1, due Tue Oct 6 | Rafael Ortiz and Dana Price approved | Approved, approved_at Mon Oct 5 08:30 |
| Trade show banner | none | none | Draft |

| Situation | Result |
|---|---|
| Dana approves Spring menu board v2 from her link | Every active reviewer has approved: Approved. Theo Banks is emailed "Approved: Spring menu board v2" |
| Theo removes Leo Park from Spring launch email header | Leo's link stops working; Dana is still pending, so it stays In review |
| Iris Novak uploads Patient brochure v2, due Mon Oct 19 | In review; Maya and Ana pending on v2; Ana's open comments #1 and #2 from v1 are listed on v2; Maya and Ana get a review email each |
| Maya adds Iris as a reviewer on the approved Loyalty card | Iris is pending on v1, so it is In review again and approved_at is cleared |
| The job runs at 09:00 today | Dana: "Due tomorrow: Spring menu board v2". Dana and Leo: "Overdue since Wed Oct 14: Spring launch email header v1" |

## 7. Versions, reviewers and comments

| Action | Who | Effect |
|---|---|---|
| Create project | Staff | Name and client name |
| Create asset | Staff | Title, owner (default: the creator) and at least one reviewer. Status Draft |
| Upload version | Staff | File, due date (today or later) and an optional note. Gets the next number, creates a pending decision for every active reviewer, emails each of them a review request. Decisions on the previous version stay as they were, pending ones included, as history. On an Approved asset this starts a new round and the status becomes In review |
| Change due date | Staff | Current version only, today or later. Sets due_set_at and clears both reminder markers on that version's decisions, so reminders apply again to the new date. Picking the date it already has changes nothing and writes no event |
| Add internal reviewer | Staff | Picked from active staff. Never the asset's owner. If the asset has a version, a pending decision on the current version and a review request email |
| Add outside reviewer | Staff | Name and email. Gets a new token. Then as for an internal reviewer |
| Remove reviewer | Staff | Sets removed_at. Their pending decision on the current version is deleted; decisions already made stay in history but no longer count toward the status. An outside reviewer's link stops working |
| Change owner | Staff | To another active Person who is not an active internal reviewer on the asset |
| Comment | Staff, or an outside reviewer by link | On the current version only. Shared, optionally pinned (images) or tied to a page (PDFs) |
| Internal note | Staff | On the current version only. Never pinned, never numbered, never shown on a review link or in an email |
| Resolve or reopen a comment | Staff | Shared comments, on any version |
| Approve, Request changes | The assigned reviewer, on the current version | Section 8, R4 to R6 |
| Archive, Unarchive | Staff | Archive makes the asset read-only and stops its links; unarchive restores both, with the same tokens |

Nothing is deleted: projects, assets, versions, comments and decisions stay. An asset that is no longer needed is archived. Duplicate names are refused, ignoring case: "A project called <name> already exists." and "This project already has an asset called <title>."

**The review page.** An outside reviewer's link is /r/<token>. It shows the company name, the asset title, "Version N" and its due date, the file (an image with its pins, or the PDF with a page number box), the shared comments on that version with their numbers and authors' names (resolved ones collapsed to their number, author and "Resolved", opened with a click), each active reviewer's name and decision, a comment box, and Approve and Request changes buttons. It never shows internal notes, earlier versions, other assets or anyone's email address. The page number box turns the PDF to that page; the comment box has its own optional page field.

**The staff asset page.** A version switcher (v1, v2 and so on, the current one first), the file (an image with its pins, or the PDF with a page number box, as on the review page), the shared comments and the internal notes (marked "Internal"), the decisions on that version with times (a removed reviewer's decision is marked "removed"), "Waiting on" with the pending reviewers' names, the reviewer list with "Copy link" for each active outside reviewer (the full /r/<token> address on this site), upload, due date, owner, archive and the asset's events. On the current version, if there is a previous version, a section "Open comments from version N" lists the unresolved shared comments of the version directly before it (not older ones), each with a Resolve button that resolves the original comment.

**Pins.** A pin is the point clicked on the image, as a percentage of the displayed width (pin_x) and height (pin_y), each rounded to the nearest whole number. Pins are drawn as numbered markers at that point at any display size.

## 8. Business rules

Every refusal below shows its message on the screen where the action was tried, and a direct request gets an error with the same text. Forms don't block these with browser-only checks (such as min, max or required), which would hide the message.

- **R1. Files.** An upload must be a PNG, JPEG or PDF by its contents, not only its name (a PNG starts with the PNG signature, a JPEG with the bytes FF D8 FF, a PDF with %PDF-; the file name and the browser's file type are ignored) ("Upload a PNG, JPEG or PDF file."), and at most 26,214,400 bytes ("Files can be up to 25 MB."). An empty file counts as the wrong type. A PDF's page_count is read on upload (the page count a PDF reader shows); a PDF whose pages can't be counted is refused ("This PDF could not be read."). The checks run in this order: size, type, whether a PDF can be read, then the due date. A file of exactly 26,214,400 bytes is accepted. Files are served only to signed-in staff, or to a valid link for the current version of its own asset; any other request gets a 404.
- **R2. Due dates.** A due date must be today or later in the company time zone ("Pick a due date of today or later.").
- **R3. Reviewers.** An asset needs at least one active reviewer: creating an asset without one, or removing the last one, is refused ("An asset needs at least one reviewer."). A person or email can be an active reviewer on an asset only once ("<name> is already a reviewer on this asset.", where <name> is the existing reviewer's name, so adding dana@aldercoffee.example under any name gives "Dana Price is already a reviewer on this asset."). An outside reviewer's email must be valid ("Enter a valid email address.") and must not be on company_domain ("<company_domain> addresses are staff. Pick them from the team list."). The owner can't be an internal reviewer of their own asset ("The owner can't review their own asset."). A team reviewer must be an active Person ("Pick a reviewer from the active team list."), and an outside reviewer's name must be 2 to 80 characters ("Enter the outside reviewer's name (2 to 80 characters)."); the email checks come before the name check. A removed reviewer added again gets a new token; the old link stays dead. Outside reviewers' names and emails can't be edited; remove and add again.
- **R4. Who decides.** Only an active reviewer of the asset decides, and only on the current version. Anyone else is refused ("Only assigned reviewers can approve or request changes."); a decision on an older version is refused ("This is version 1. Version 2 is the current one."), and a version number the asset doesn't have gets a 404. On the staff Asset page only active internal reviewers see Approve and Request changes, and only on the current version. Decision refusals are checked in this order: link no longer active, archived, not an assigned reviewer, older version, locked (R6), note (R5).
- **R5. Requesting changes** needs a note of 3 to 2000 characters ("Say what needs to change (at least 3 characters).", the same message for a note over 2000). The note is saved as a shared comment on the version, by that reviewer (a team reviewer's under their staff account, an outside reviewer's under their reviewer row), unpinned. The owner is emailed.
- **R6. Changing a decision.** A reviewer can change their decision on the current version (approved to changes requested with a note, or changes requested to approved) until the asset is Approved. Once it is Approved, decisions are locked until a new version is uploaded or a reviewer is added ("This version is approved. Decisions are locked until a new version is uploaded."). The Approve and Request changes buttons stay visible on an Approved asset, with "Every reviewer has approved this version.", so the lock message can be seen. Once the asset is Approved the lock message wins, even for a repeat Approve. Before that, submitting the decision a reviewer already has changes nothing, writes no event and sends no email.
- **R7. Comments.** Body 1 to 2000 characters ("Write a comment of 1 to 2000 characters."). Pins only on images ("Pins go on images only."), with both coordinates whole numbers from 0 to 100; pages only on PDFs ("Pages go on PDFs only."), from 1 to page_count ("This PDF has <page_count> pages.", or "This PDF has 1 page."). A pin with one coordinate missing or out of range gets "A pin needs both coordinates as whole numbers from 0 to 100.". An internal note with a pin or page gets "Internal notes are never pinned or tied to a page.", an internal note sent from a review link gets "Only staff can write internal notes.", and a comment on an asset with no version gets "Upload a version first.". Comments go on the current version only ("Comments go on the current version, version <number>."); comment forms send the version number on screen, so a page left open across an upload gets this message, and older versions on the staff page have no comment box. An Approved asset still takes comments, and they don't change its status. Nobody can edit or delete a comment, and only staff resolve or reopen one.
- **R8. Archived assets** refuse uploads, comments, decisions, reviewer and due date changes ("This asset is archived."). Their links show "This review link is no longer active." and they get no reminders. An archived asset's page hides its change controls and says the asset is archived; direct requests get the message.
- **R9. Links.** A token works only while its reviewer is active and the asset is not archived. An unknown, removed or archived token shows the same page, "This review link is no longer active.", so a link reveals nothing about why. In development the development bar also shows on review pages.
- **R10. People.** Deactivating a person who owns any asset that is not archived is refused ("<name> owns <n> open assets. Reassign them first."; "1 open asset" when there is one). Deactivating a person who is the only active reviewer on an asset that is not archived is refused ("<name> is the only reviewer on <asset title>. Add another reviewer first.", naming the first such asset by title, A to Z). The three refusals are checked in the order written here. The last active admin can't be deactivated or made a member ("Keep at least one active admin."). A person can be reactivated; they come back with no reviewer places. Otherwise deactivating removes them as a reviewer from every asset that is not archived, as in Remove reviewer, and the statuses are worked out again (which can make an asset Approved and email its owner). A deactivated person can't sign in; their comments and decisions keep their name.
- **R11. Events.** Every change writes an event; events are never edited or deleted.

## 9. Screens

1. **Assets** (staff home): counts by status at the top (they follow the project and owner filters, not the status filter, and include how many are Overdue), then one row per asset with project, title, current version, owner, due date, status and an Overdue mark. Sorted by status (In review, Changes requested, Draft, Approved), then due date, earliest first, then title. Filters: project, owner, status, and "Show archived" (off by default, so archived assets are hidden). With it on, archived assets are listed after Approved and an Archived count is added.
2. **Projects**: each project with its client and asset counts by status; a project page with its assets and Export decisions. Projects also counts archived assets, and the project page has the same Show archived switch.
3. **Asset page** (section 7).
4. **Review page** for outside reviewers (section 7).
5. **People** (add, edit name and role, deactivate, reactivate), **Settings** (every Settings field), **Outbox**, **Events** (admins). Settings has Run job now, which runs exactly what the scheduled job runs. It needs no secret (only admins see it), and its events have the actor "system", as the scheduled job's do.

An approved asset shows an approval summary at the top of its page: "Approved Mon Oct 5 at 08:30 by Rafael Ortiz and Dana Price". The names are the active reviewers' approvals on the current version, in the order of their current approvals (someone who changed back to approved counts at that later time); the time is approved_at in the company time zone.

## 10. Notifications

| Trigger | Recipient | Subject |
|---|---|---|
| A version is uploaded, or a reviewer is added to an asset that has a version | On upload, every active reviewer; on add, only the added reviewer (an asset with no version sends nothing) | "Review requested: Spring menu board v2, due Fri Oct 16" |
| A reviewer requests changes | The owner | "Changes requested on Spring menu board v2 by Dana Price" |
| The asset becomes Approved | The owner | "Approved: Spring menu board v2" |
| The day before the due date | Each pending reviewer | "Due tomorrow: Spring menu board v2" |
| The day after the due date | Each pending reviewer | "Overdue since Wed Oct 14: Spring launch email header v1" |

Each email body names the project, the asset, the version and its due date, and links to the review page for an outside reviewer (their personal link) or to the asset page for staff. Bodies are plain text: a greeting, one sentence saying what happened, lines for Project, Asset, Version and Due, the link, and from_name as the signature. A review request also gives the version note, if any; a changes requested email gives the reviewer's note. Emails never contain internal notes.

Write every email to the outbox first, then send it; each job run also sends any email still queued. A job runs every 15 minutes: the hosting platform's scheduler calls its endpoint, and the app has no timer of its own. The endpoint needs the header X-Cron-Secret set to CRON_SECRET; if CRON_SECRET is not set it refuses every call. It sends reminders only on runs at or after reminder_time in the company time zone, and the markers below make each reminder go once. It is safe to run twice: a run that changes nothing writes no event and sends no email.

**Reminder rules.** Reminders go only for the current version of an asset that is In review and not archived, to active reviewers whose decision is pending (a team reviewer whose Person is deactivated is skipped). A run later in the day still sends that day's reminders; a Due tomorrow reminder whose day passed with no run is not sent late:
- Due tomorrow: on the calendar day before due_on (weekends count), if reminded_due_soon_at is empty. Not sent when the version's due_set_at or the reviewer's added_at falls on or after the day before the due date, because the reviewer was just given the date.
- Overdue: on any day after due_on, once, if reminded_overdue_at is empty. The subject names due_on ("Overdue since Wed Oct 14").

Each sent reminder sets its marker on that decision.

## 11. Time

All "now" reads go through one function that adds the development clock offset, so due dates, Overdue marks and reminders can be tested by moving the clock.

## 12. Export

Export decisions, from a project page: a CSV with one row per decision that is not pending, on every version of every asset in the project, archived ones included. Columns: project, asset, version, reviewer, reviewer_email, reviewer_kind (internal or external), decision (approved or changes_requested), decided_at (YYYY-MM-DD HH:MM in the company time zone), due_on (YYYY-MM-DD). An internal reviewer's email is their staff email. Sorted by asset title (ignoring case), then version number, then decided_at. Decisions by reviewers who were later removed, and decisions on older versions, are included, with current names and emails. The file is named decisions-<project>-<YYYY-MM-DD>.csv, a cell starting with =, +, - or @ gets a leading apostrophe so spreadsheets don't run it as a formula, and exporting writes no event.

## 13. Edge cases

- The same outside person reviews three assets: three reviewer rows and three links, each showing only its own asset.
- Two versions are uploaded at once: the unique number per asset makes one fail; retry it with the next number.
- Removing the last pending reviewer when everyone else has approved makes the asset Approved and emails the owner.
- A reviewer is added to an Approved asset: they are pending on the current version, the status becomes In review, approved_at is cleared and they get a review request.
- The due date of a version is moved: Overdue and reminders follow the new date (section 7, Change due date).
- An asset is archived and unarchived: links work again, decisions and comments are unchanged, and reminder markers stay as they were.
- A comment is posted from a link while staff remove that reviewer: the comment is refused once removed_at is set.

## 14. Seed data

Company "Fernhill Creative", a design studio; company_domain fernhill.example; time zone America/Denver; reminder_time 09:00. Dates are relative to today; the examples assume today is Thursday, October 15, 2026. Times are Denver time.

Staff (emails firstname@fernhill.example): Maya Chen (admin, studio manager), Rafael Ortiz (member, creative director), Theo Banks (member, designer), Iris Novak (member, copywriter).

Projects: "Alder Coffee: spring launch" (client Alder Coffee, created Thu Oct 1 09:00) and "Brightside Dental: brochure" (client Brightside Dental, created Mon Oct 12 09:00).

Assets and versions (seed files are generated placeholders: a PNG of 1200 × 800 pixels showing the asset title and version, and PDFs with the stated number of US Letter pages, each page showing the asset title and its page number):
- **Spring menu board** (Alder Coffee, owner Theo). Reviewers: Rafael (internal) and Dana Price, dana@aldercoffee.example (outside, token dana-menuboard-seedlink-000000000001). v1, menu-board-v1.png, uploaded by Theo Thu Oct 8 10:00, due Mon Oct 12: Rafael approved Thu Oct 8 15:20; Dana requested changes Fri Oct 9 11:05. v2, menu-board-v2.png, note "Oat milk price fixed.", uploaded by Theo Tue Oct 13 14:00, due Fri Oct 16: Rafael approved Wed Oct 14 09:40; Dana pending.
- **Spring launch email header** (Alder Coffee, owner Iris). Reviewers: Dana Price (outside, token dana-emailheader-seedlink-0000000002) and Leo Park, leo@aldercoffee.example (outside, token leo-emailheader-seedlink-00000000003). v1, email-header-v1.png, uploaded by Iris Fri Oct 9 11:00, due Wed Oct 14: both pending; both were sent the due-tomorrow reminder on Tue Oct 13 at 09:00 (reminded_due_soon_at set).
- **Loyalty card** (Alder Coffee, owner Theo). Reviewers: Rafael (internal) and Dana Price (outside, token dana-loyaltycard-seedlink-0000000004). v1, loyalty-card.pdf, 2 pages, uploaded by Theo Fri Oct 2 09:00, due Tue Oct 6: Rafael approved Fri Oct 2 15:00; Dana approved Mon Oct 5 08:30, so approved_at is Mon Oct 5 08:30.
- **Patient brochure** (Brightside Dental, owner Iris). Reviewers: Maya (internal) and Ana Brooks, ana@brightsidedental.example (outside, token ana-brochure-seedlink-00000000000005). v1, patient-brochure.pdf, 4 pages, uploaded by Iris Mon Oct 12 09:30, due Wed Oct 14: Maya approved Mon Oct 12 16:00; Ana requested changes Mon Oct 12 17:30.
- **Trade show banner** (Brightside Dental, owner Theo, created Wed Oct 14 16:00). Reviewer: Ana Brooks (outside, token ana-banner-seedlink-0000000000000006). No version yet.

Each asset was created, and its reviewers added, at the time its first version was uploaded (the banner at its creation time), and each version's due_set_at is its upload time. No reviewer has been removed, nothing is archived and no other reminder markers are set.

Comments:
- Spring menu board v1: #1 by Dana, pinned at 62, 40: "The oat milk price is $0.75 now, not $0.50." (Fri Oct 9 11:00, resolved by Theo Tue Oct 13 14:00). #2 by Dana, pinned at 20, 85: "Can the logo be a little bigger?" (Fri Oct 9 11:02, open). #3 by Dana, her changes request note: "Two fixes, see #1 and #2." (Fri Oct 9 11:05, resolved by Theo Tue Oct 13 14:00). An internal note by Theo: "Logo size is set by their brand guide. Ask Rafael before changing it." (Fri Oct 9 13:30).
- Patient brochure v1: #1 by Ana, page 2: "Our phone number is now 555-0142." (Mon Oct 12 14:10, open). #2 by Ana, her changes request note: "Please update the phone number on page 2." (Mon Oct 12 17:30, open).

The outbox and the events log start empty.

## 15. Build plan

Send these prompts one at a time after pasting this file. Each phase ends with checks you can run by clicking through the app. Start each phase's checks from a fresh load of the seed (the reset button); checks within a phase run in order on the same data. Because the checks quote dates ("Fri Oct 16", Overdue since Wed Oct 14), run them with the server's clock at Thursday, October 15, 2026, 08:00 Denver time. The development clock control can set any date and time, earlier or later; set it first, then press Reset to seed data, which loads the seed relative to the clock's today. Reset keeps the clock where it is and keeps you signed in.

### Phase 1: Foundation, assets and the asset page

```
Using the Creative Proofing blueprint above, build Phase 1 only.

1. Set up the data model from section 5 exactly, with a real database and private file storage.
2. Add staff sign-in with the platform's built-in auth or Google sign-in limited to our company email domain. A signed-in email must match an active Person; anyone else sees "Ask the studio manager to add you."
3. Build Assets, Projects, the staff Asset page (read-only for now: versions, pins, comments, internal notes, decisions, Waiting on, approval summary), Create project and Create asset (section 7), People, Settings and read-only Outbox and Events lists (section 9, screens 1, 2, 3 and 5; Run job now comes in Phase 4), with the status rules in section 6 and R10, enforcing section 4 on the server.
4. Load the seed data from section 14, with dates relative to today, generating the placeholder files.
5. Add a "sign in as" switcher, a "move the clock forward" control and a "reset to seed data" button, all visible only in development.

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] Signed in as Maya, Assets shows 2 In review (Spring launch email header v1 due Wed Oct 14 marked Overdue, then Spring menu board v2 due Fri Oct 16), 1 Changes requested (Patient brochure), 1 Draft (Trade show banner) and 1 Approved (Loyalty card).
- [ ] Spring menu board's page shows version 2 with Rafael Ortiz approved and "Waiting on: Dana Price"; switching to version 1 shows pins #1 and #2 at their points, #1 and #3 resolved, and Theo's note marked Internal.
- [ ] Loyalty card's page shows "Approved Mon Oct 5 at 08:30 by Rafael Ortiz and Dana Price".
- [ ] Signed in as Iris, People, Settings and the Outbox are not offered, and direct requests for them are refused.
- [ ] Maya's attempt to deactivate Theo Banks is refused with "Theo Banks owns 3 open assets. Reassign them first."

### Phase 2: Versions, reviewers and the review page

```
Using the Creative Proofing blueprint above, build Phase 2 only.

1. Build uploading versions (R1, R2), changing the due date and the owner, and adding and removing reviewers (R3), with the review request email (section 10) written to the outbox and readable on the Outbox screen.
2. Build the review page for outside reviewers (section 7, R9; its Approve and Request changes buttons come in Phase 3) and comments with pins, pages and internal notes (R7), on the review page and the staff Asset page, including "Open comments from version N".

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] Theo uploads a PNG as version 1 of Trade show banner, due Tue Oct 20: the banner shows In review, and the outbox has one email to ana@brightsidedental.example, "Review requested: Trade show banner v1, due Tue Oct 20", containing her link.
- [ ] Uploading a GIF is refused with "Upload a PNG, JPEG or PDF file.", a 26 MB PNG with "Files can be up to 25 MB.", and a due date of Wed Oct 14 with "Pick a due date of today or later."
- [ ] Opening /r/dana-menuboard-seedlink-000000000001 shows Spring menu board version 2 only, with no internal note and nothing from version 1; Dana clicks on the image and posts "Move the price list up", and Theo's asset page shows it as pin #1 on version 2 at the same point.
- [ ] Theo adds the internal note "Check the print size" on version 2: it appears marked Internal on his page and never on Dana's link.
- [ ] On Patient brochure (4 pages), Ana's comment for page 5 is refused with "This PDF has 4 pages.", and a pinned comment on the PDF sent as a direct request is refused.
- [ ] Adding dana@aldercoffee.example again to Spring menu board is refused with "Dana Price is already a reviewer on this asset.", and adding iris@fernhill.example as an outside reviewer is refused with "fernhill.example addresses are staff. Pick them from the team list."
- [ ] Theo removes Leo Park from Spring launch email header: Leo's link shows "This review link is no longer active.", the asset stays In review waiting on Dana, and removing Ana from Trade show banner is refused with "An asset needs at least one reviewer."

### Phase 3: Decisions and rounds

```
Using the Creative Proofing blueprint above, build Phase 3 only.

1. Build Approve and Request changes on the review page and the staff Asset page (R4, R5, R6), with the status rules in section 6.
2. Write the changes requested and approved emails (section 10) to the outbox.
3. Make a new version start a new round, and deactivating a person follow R10.

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] Dana approves Spring menu board version 2 from her link: the asset shows Approved, the outbox has "Approved: Spring menu board v2" for theo@fernhill.example, and Request changes on her link is then refused with "This version is approved. Decisions are locked until a new version is uploaded."
- [ ] On Spring launch email header, Leo's Request changes with an empty note is refused with "Say what needs to change (at least 3 characters)."; with "Use the darker green" the asset shows Changes requested without an Overdue mark, the note is shared comment #1, and Iris gets "Changes requested on Spring launch email header v1 by Leo Park".
- [ ] Signed in as Rafael, Patient brochure offers no Approve button, and a direct request to approve it is refused with "Only assigned reviewers can approve or request changes."
- [ ] Iris uploads version 2 of Patient brochure due Mon Oct 19: it shows In review waiting on Maya Chen and Ana Brooks, both get a review email, and the page lists Ana's open comments #1 and #2 under "Open comments from version 1"; resolving #1 there shows it resolved on version 1.
- [ ] After that upload, a direct request from Ana's link to approve version 1 is refused with "This is version 1. Version 2 is the current one."
- [ ] Maya adds Iris as a reviewer on Loyalty card: it shows In review waiting on Iris Novak, the approval summary is gone, and Iris gets "Review requested: Loyalty card v1, due Tue Oct 6".
- [ ] Maya deactivates Rafael: he is no longer a reviewer on Spring menu board or Loyalty card, Spring menu board stays Approved with the summary naming only Dana Price, Loyalty card stays In review waiting on Iris Novak, and his earlier approvals still show on the versions he approved.

### Phase 4: Reminders, archiving and export

```
Using the Creative Proofing blueprint above, build Phase 4 only.

1. Build the reminder job (section 10) with Run job now in Settings, protected by CRON_SECRET and safe to run twice.
2. Build archiving and unarchiving (R8) and Show archived on Assets.
3. Build Export decisions (section 12).

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] Moving the clock to 09:00 and running the job writes exactly 3 emails: "Due tomorrow: Spring menu board v2" to Dana, and "Overdue since Wed Oct 14: Spring launch email header v1" to Dana and to Leo; running it again adds nothing.
- [ ] Changing Spring launch email header's due date to Mon Oct 19 removes its Overdue mark, and after moving the clock to Sun Oct 18 09:00 the job sends Dana and Leo "Due tomorrow: Spring launch email header v1".
- [ ] Archiving Loyalty card hides it from Assets until Show archived is on, and /r/dana-loyaltycard-seedlink-0000000004 shows "This review link is no longer active."; unarchiving shows it as Approved again and the link works.
- [ ] Exporting decisions for Alder Coffee: spring launch gives a CSV with 5 rows, the first being Loyalty card, 1, Rafael Ortiz, approved at 2026-10-02 15:00, and including Dana Price's changes_requested on Spring menu board version 1 at 2026-10-09 11:05.

## 16. Variations

- Video review with comments at a timecode.
- Review in stages: the team first, then the client, each stage opening when the previous one approves.
- Side-by-side view of two versions with their comments.
- Drawing on the image: boxes and arrows saved with the comment.
- Slack messages to the owner when a decision comes in.
- A password on outside reviewers' links.

## 17. Build notes from our test build

We built this blueprint by sending the four phase prompts above, in order, to an AI builder (Claude, working in Type; each phase was built by a separate builder session that saw only this spec, the code so far and that phase's prompt, and listed what it had to interpret), then checked every acceptance item in a real browser. Each phase's checks started from Reset to seed data with the server's clock at Thursday, October 15, 2026, 08:00 Denver time, and ran in order on the same data, as the build plan says. Where a check says something is refused, the person saw the reason on screen and a direct request got an error with nothing changed. Review links were opened in a separate browser with no account, pins were placed by clicking the image, files were uploaded through the form (a GIF, a 26 MB PNG and a 4-page PDF among them), the job was run with the development clock and Run job now (and once through its endpoint with and without the secret), and the CSV export was downloaded and parsed.

**Result:** 23 of 23 acceptance checks passed in one final browser run on a fresh database, plus 115 automated tests. The item-by-item results are in [acceptance-results.json](/builds/creative-proofing/acceptance-results.json).

**Gaps the build found, now fixed in this spec:**
1. The checks quote Thursday, October 15, but the development clock only had to move forward. It can now be set to any date and time.
2. Nothing said whether Reset to seed data keeps the clock and the person signed in. It keeps both.
3. "The platform's built-in auth" named no method. Staff sign in with Google limited to the company domain, or a one-time emailed link, and sign-in links stay out of the outbox.
4. Sessions and the clock offset had no place in the data model. They are kept wherever the platform keeps them, outside the model.
5. Text limits had no refusal messages. A message names the field and its limits.
6. Nothing said a new person's email must be on the company domain, or what a duplicate email gets. Section 5 now gives both rules and their messages.
7. Section 4 gave no wording for a member opening an admin screen or a request from someone not signed in. It now does.
8. "Every active reviewer approved" was true of an asset with no active reviewers. Approved now needs at least one.
9. A Phase 1 check needs the admin-only Outbox, but the Outbox was built in Phase 2. Phase 1 now builds read-only Outbox and Events lists.
10. No phase built Create project or Create asset. Phase 1 does.
11. No phase built Change owner, though R10 tells admins to reassign assets first. Phase 2 does.
12. The Assets counts didn't say whether they follow the filters. They follow project and owner, not status, and include an Overdue count.
13. R10 didn't say which asset is "the first" or the order of its refusals. Titles A to Z, and the refusals in the order written.
14. The seed PDFs had no page size or content. They are US Letter, each page showing the title and its number.
15. The staff Asset page didn't say how a PDF is shown. It has the review page's page number box.
16. Section 7 puts Approve and Request changes on the review page, which Phase 2 builds before decisions exist. Phase 2 now says the buttons come in Phase 3.
17. "A PNG, JPEG or PDF by its contents" had no test. R1 now names the opening bytes of each and says the file name and browser type are ignored.
18. R1 didn't say how a PDF's pages are counted. It is the page count a PDF reader shows.
19. R1 gave no order for its checks and didn't say whether exactly 25 MB passes. Size, type, readability, then due date; exactly 26,214,400 bytes passes.
20. A version note over 500 characters had no message. It now has one.
21. Changing a due date to the date it already has was undefined. It changes nothing and writes no event.
22. "<name> is already a reviewer" didn't say whose name, the one typed or the existing reviewer's. It is the existing reviewer's.
23. R3 had no message for an unknown or inactive team reviewer or a bad outside name, and no order for the email and name checks. It now has both messages and the order.
24. The review request said "each new pending reviewer" without saying who is new on an upload. On upload every active reviewer, on add only the added one.
25. No email had a body layout. Section 10 now gives one.
26. Nothing said how a comment form knows its version, so a page left open across an upload could post to the new version. Forms send the version on screen and get R7's message.
27. R7 had no messages for a half-set pin, a pinned internal note, an internal note from a link or a comment on an asset with no version. It now has all four.
28. "This PDF has <page_count> pages." didn't cover a 1-page PDF. It now does.
29. "Resolved ones collapsed" didn't say what stays visible. Number, author and "Resolved", opened with a click.
30. The review page's page number box and a comment's page weren't connected. The box turns the PDF; the comment has its own optional page field.
31. "Copy link" didn't say for which reviewers or what address. Active outside reviewers, the full /r/<token> address.
32. Events had an actor but outside reviewers and the job aren't Persons. The actor is a Person id, "reviewer:<id>" or "system".
33. "Open comments from version N" didn't say whether older versions' open comments also carry over. Only the version directly before.
34. Nothing said whether the development bar shows on review pages. It does, in development.
35. The checks found that browser-only min and max on the date and page boxes hid the spec's messages. Section 8 now says every refusal shows its message and forms don't block it.
36. Section 4 didn't say who sees Approve on the staff page. Only active internal reviewers, on the current version.
37. A decision for a version number the asset doesn't have was undefined. It gets a 404.
38. With several refusals possible at once, R4 to R8 gave no order. R4 now lists it.
39. R6 locked an Approved asset but also said a repeated decision changes nothing, so a repeat Approve fit both. The lock message wins.
40. Nothing said whether the decision buttons show on an Approved asset. They stay visible so the lock message can be seen.
41. R5 gave no message for a note over 2000 characters. It uses the same message.
42. R5 didn't say whose comment a team reviewer's changes note becomes. Their staff account's.
43. "In the order they approved" didn't cover someone who changed back to approved. Their latest approval counts.
44. Nothing said what happens to the previous version's decisions, pending ones included, when a new version starts a round. They stay as history.
45. "A job runs every 15 minutes" didn't say what runs it. The hosting platform's scheduler calls the endpoint.
46. "A CRON_SECRET header" had no header name and no rule for an unset secret. X-Cron-Secret, and an unset secret refuses every call.
47. Run job now didn't say whether it needs the secret or who its events name. Admins only, no secret, actor "system".
48. "Outbox first, then send" didn't say what retries an email left queued. Each job run sends them.
49. Nothing said whether a run later in the day still sends that day's reminders, or whether a missed Due tomorrow goes late. Yes and no.
50. The Overdue subject's date wasn't defined. It is due_on.
51. A pending reviewer deactivated while an asset was archived could still get reminders after it was unarchived. They are skipped.
52. R8 refused changes on archived assets but didn't say what the page shows. It hides the change controls and says the asset is archived.
53. Show archived didn't say where archived assets sort or whether they are counted. After Approved, with an Archived count.
54. Projects didn't say whether it counts archived assets. It does, and the project page has Show archived too.
55. The export didn't say whether removed reviewers' decisions count, which names to use, what the file is called or how to keep formulas from running. Section 12 now says.

**What we did not test:**
- Production sign-in. Everyone used the development "sign in as" switcher; Google sign-in and emailed sign-in links were not tried with real accounts.
- Sending email. Every email was logged in the outbox, not delivered.
- The 15-minute job on a real scheduler. It was run from Run job now after moving the development clock, and through its endpoint with and without the secret.
- Hosting. The test build ran on SQLite on one server with files on its disk. For a hosted deploy, use a managed database and private object storage.
- Very large and unusual files: real 25 MB uploads, encrypted or damaged PDFs and CMYK JPEGs. Upload limits were checked with a 26 MB PNG and small test files.
- Two staff changing the same asset at the same moment, or a comment arriving from a link at the moment its reviewer is removed.
- Phones beyond one 390-pixel Chromium viewport.
