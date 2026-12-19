<!-- Mirrored from https://personalsoftwarefactory.com/blueprints/creative-proofing . The page has a labelled drawing and build-or-buy notes; the build test is pending. Free to copy and adapt for your own team. -->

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
- Staff sign in. Outside reviewers never get an account: each one gets a personal link per asset.
- Email through an outbox. If no email provider is configured, emails are logged, not sent.

## 4. Roles

| Role | Who | Can do |
|---|---|---|
| Admin | Studio or marketing manager | Everything a member can do, plus People, Settings, the Outbox, the Events log and Run job now. |
| Member | Designers, writers, account managers, the creative director | Create projects and assets, upload versions, change due dates and owners, add and remove reviewers, comment, write internal notes, resolve comments, archive and unarchive assets, export. Approve or request changes only on assets where they are an assigned reviewer. |
| Outside reviewer | A client contact or anyone without an account | Through their personal link only: view the current version of that one asset, comment, approve or request changes. |

Every staff member can see every project and asset. The server enforces every permission in this table, including on direct requests.

## 5. Data model

All IDs are strings. Timestamps in UTC. Text limits count characters after trimming spaces at both ends.

**Settings** (one row): company_name (text, 1 to 80), company_domain (text, for example fernhill.example; addresses on it are staff), time_zone (IANA name), reminder_time (HH:MM, default 09:00), from_name (text).

**Person** (staff): id, name (2 to 80), email (unique, stored lowercase), role: admin | member, active (boolean, default true).

**Project**: id, name (1 to 80, unique ignoring case), client_name (1 to 80), created_at.

**Asset**: id, project_id, title (1 to 80, unique within its project ignoring case), owner_id (an active Person), approved_at (timestamp or empty; set when the asset becomes Approved, cleared when it leaves Approved), archived_at (timestamp or empty), created_at. The status is not stored; it is worked out from the decisions (section 6).

**Version**: id, asset_id, number (1, 2, 3 and so on, unique per asset, never reused), file_name (as uploaded), file_type: png | jpeg | pdf, page_count (whole number of 1 or more for PDFs; empty for images), storage_key (assets/<asset id>/v<number>.<png, jpg or pdf>), note (0 to 500, optional, what changed), due_on (date), due_set_at (timestamp: when due_on was last set, at upload or by a change), uploaded_by (Person), uploaded_at. The current version of an asset is the one with the highest number.

**AssetReviewer**: id, asset_id, kind: internal | external, person_id (internal only), name (external only, 2 to 80), email (external only, stored lowercase), token (external only: at least 32 URL-safe characters from a cryptographic random source, unique), added_at, removed_at (timestamp or empty). An active reviewer is one with no removed_at.

**Decision**: id, version_id, reviewer_id (AssetReviewer), value: pending | approved | changes_requested, decided_at (timestamp, empty while pending), reminded_due_soon_at and reminded_overdue_at (timestamps or empty). One row per version and reviewer.

**Comment**: id, version_id, visibility: shared | internal, number (shared comments only: 1, 2, 3 in order of creation per version; internal notes have none), author_person_id or author_reviewer_id (exactly one of the two), body (1 to 2000), pin_x and pin_y (whole numbers 0 to 100, both or neither, images only), page (whole number from 1 to the version's page_count, PDFs only, optional), resolved_at and resolved_by (Person; empty while open), created_at.

**Event** (append-only) and **Notification** (outbox): id, at, actor, type, data; and id, kind, to_email, subject, body, status: queued | sent | failed | logged, error, created_at.

## 6. Review status

An asset's status is worked out every time it is shown, from its current version and the decisions of its active reviewers on that version:

1. Archived, if archived_at is set.
2. Draft, if it has no version yet.
3. Changes requested, if any active reviewer's decision on the current version is changes_requested.
4. Approved, if every active reviewer's decision on the current version is approved.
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
| Upload version | Staff | File, due date (today or later) and an optional note. Gets the next number, creates a pending decision for every active reviewer, emails each of them a review request. On an Approved asset this starts a new round and the status becomes In review |
| Change due date | Staff | Current version only, today or later. Sets due_set_at and clears both reminder markers on that version's decisions, so reminders apply again to the new date |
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

**The review page.** An outside reviewer's link is /r/<token>. It shows the company name, the asset title, "Version N" and its due date, the file (an image with its pins, or the PDF with a page number box), the shared comments on that version with their numbers and authors' names (resolved ones collapsed), each active reviewer's name and decision, a comment box, and Approve and Request changes buttons. It never shows internal notes, earlier versions, other assets or anyone's email address.

**The staff asset page.** A version switcher (v1, v2 and so on, the current one first), the file with pins, the shared comments and the internal notes (marked "Internal"), the decisions on that version with times (a removed reviewer's decision is marked "removed"), "Waiting on" with the pending reviewers' names, the reviewer list with "Copy link" for each outside reviewer, upload, due date, owner, archive and the asset's events. On the current version, if there is a previous version, a section "Open comments from version N" lists the previous version's unresolved shared comments, each with a Resolve button that resolves the original comment.

**Pins.** A pin is the point clicked on the image, as a percentage of the displayed width (pin_x) and height (pin_y), each rounded to the nearest whole number. Pins are drawn as numbered markers at that point at any display size.

## 8. Business rules

- **R1. Files.** An upload must be a PNG, JPEG or PDF by its contents, not only its name ("Upload a PNG, JPEG or PDF file."), and at most 26,214,400 bytes ("Files can be up to 25 MB."). An empty file counts as the wrong type. A PDF's page_count is read on upload; a PDF whose pages can't be counted is refused ("This PDF could not be read."). Files are served only to signed-in staff, or to a valid link for the current version of its own asset; any other request gets a 404.
- **R2. Due dates.** A due date must be today or later in the company time zone ("Pick a due date of today or later.").
- **R3. Reviewers.** An asset needs at least one active reviewer: creating an asset without one, or removing the last one, is refused ("An asset needs at least one reviewer."). A person or email can be an active reviewer on an asset only once ("<name> is already a reviewer on this asset.", for example "Dana Price is already a reviewer on this asset."). An outside reviewer's email must be valid ("Enter a valid email address.") and must not be on company_domain ("<company_domain> addresses are staff. Pick them from the team list."). The owner can't be an internal reviewer of their own asset ("The owner can't review their own asset."). A removed reviewer added again gets a new token; the old link stays dead. Outside reviewers' names and emails can't be edited; remove and add again.
- **R4. Who decides.** Only an active reviewer of the asset decides, and only on the current version. Anyone else is refused ("Only assigned reviewers can approve or request changes."); a decision on an older version is refused ("This is version 1. Version 2 is the current one.").
- **R5. Requesting changes** needs a note of 3 to 2000 characters ("Say what needs to change (at least 3 characters)."). The note is saved as a shared comment on the version, by that reviewer, unpinned. The owner is emailed.
- **R6. Changing a decision.** A reviewer can change their decision on the current version (approved to changes requested with a note, or changes requested to approved) until the asset is Approved. Once it is Approved, decisions are locked until a new version is uploaded or a reviewer is added ("This version is approved. Decisions are locked until a new version is uploaded."). Submitting the decision a reviewer already has changes nothing, writes no event and sends no email.
- **R7. Comments.** Body 1 to 2000 characters ("Write a comment of 1 to 2000 characters."). Pins only on images ("Pins go on images only."), with both coordinates whole numbers from 0 to 100; pages only on PDFs ("Pages go on PDFs only."), from 1 to page_count ("This PDF has <page_count> pages."). Comments go on the current version only ("Comments go on the current version, version <number>."). An Approved asset still takes comments, and they don't change its status. Nobody can edit or delete a comment, and only staff resolve or reopen one.
- **R8. Archived assets** refuse uploads, comments, decisions, reviewer and due date changes ("This asset is archived."). Their links show "This review link is no longer active." and they get no reminders.
- **R9. Links.** A token works only while its reviewer is active and the asset is not archived. An unknown, removed or archived token shows the same page, "This review link is no longer active.", so a link reveals nothing about why.
- **R10. People.** Deactivating a person who owns any asset that is not archived is refused ("<name> owns <n> open assets. Reassign them first."; "1 open asset" when there is one). Deactivating a person who is the only active reviewer on an asset that is not archived is refused ("<name> is the only reviewer on <asset title>. Add another reviewer first.", naming the first such asset by title). The last active admin can't be deactivated or made a member ("Keep at least one active admin."). A person can be reactivated; they come back with no reviewer places. Otherwise deactivating removes them as a reviewer from every asset that is not archived, as in Remove reviewer, and the statuses are worked out again (which can make an asset Approved and email its owner). A deactivated person can't sign in; their comments and decisions keep their name.
- **R11. Events.** Every change writes an event; events are never edited or deleted.

## 9. Screens

1. **Assets** (staff home): counts by status at the top, then one row per asset with project, title, current version, owner, due date, status and an Overdue mark. Sorted by status (In review, Changes requested, Draft, Approved), then due date, earliest first, then title. Filters: project, owner, status, and "Show archived" (off by default, so archived assets are hidden).
2. **Projects**: each project with its client and asset counts by status; a project page with its assets and Export decisions.
3. **Asset page** (section 7).
4. **Review page** for outside reviewers (section 7).
5. **People** (add, edit name and role, deactivate, reactivate), **Settings** (every Settings field), **Outbox**, **Events** (admins). Settings has Run job now, which runs exactly what the scheduled job runs.

An approved asset shows an approval summary at the top of its page: "Approved Mon Oct 5 at 08:30 by Rafael Ortiz and Dana Price". The names are the active reviewers' approvals on the current version, in the order they approved; the time is approved_at in the company time zone.

## 10. Notifications

| Trigger | Recipient | Subject |
|---|---|---|
| A version is uploaded, or a reviewer is added to an asset that has a version | Each new pending reviewer | "Review requested: Spring menu board v2, due Fri Oct 16" |
| A reviewer requests changes | The owner | "Changes requested on Spring menu board v2 by Dana Price" |
| The asset becomes Approved | The owner | "Approved: Spring menu board v2" |
| The day before the due date | Each pending reviewer | "Due tomorrow: Spring menu board v2" |
| The day after the due date | Each pending reviewer | "Overdue since Wed Oct 14: Spring launch email header v1" |

Each email body names the project, the asset, the version and its due date, and links to the review page for an outside reviewer (their personal link) or to the asset page for staff. A review request also gives the version note, if any; a changes requested email gives the reviewer's note. Emails never contain internal notes.

Write every email to the outbox first, then send it. A job (protected by a CRON_SECRET header) runs every 15 minutes. It sends reminders only on runs at or after reminder_time in the company time zone, and the markers below make each reminder go once. It is safe to run twice: a run that changes nothing writes no event and sends no email.

**Reminder rules.** Reminders go only for the current version of an asset that is In review and not archived, to active reviewers whose decision is pending:
- Due tomorrow: on the calendar day before due_on (weekends count), if reminded_due_soon_at is empty. Not sent when the version's due_set_at or the reviewer's added_at falls on or after the day before the due date, because the reviewer was just given the date.
- Overdue: on any day after due_on, once, if reminded_overdue_at is empty.

Each sent reminder sets its marker on that decision.

## 11. Time

All "now" reads go through one function that adds the development clock offset, so due dates, Overdue marks and reminders can be tested by moving the clock.

## 12. Export

Export decisions, from a project page: a CSV with one row per decision that is not pending, on every version of every asset in the project, archived ones included. Columns: project, asset, version, reviewer, reviewer_email, reviewer_kind (internal or external), decision (approved or changes_requested), decided_at (YYYY-MM-DD HH:MM in the company time zone), due_on (YYYY-MM-DD). An internal reviewer's email is their staff email. Sorted by asset title, then version number, then decided_at.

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

Assets and versions (seed files are generated placeholders: a PNG of 1200 × 800 pixels showing the asset title and version, and PDFs with the stated number of pages, each page showing its number):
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

Send these prompts one at a time after pasting this file. Each phase ends with checks you can run by clicking through the app. Start each phase's checks from a fresh load of the seed (the reset button); checks within a phase run in order on the same data. Because the checks quote dates ("Fri Oct 16", Overdue since Wed Oct 14), run them with the server's clock at Thursday, October 15, 2026, 08:00 Denver time.

### Phase 1: Foundation, assets and the asset page

```
Using the Creative Proofing blueprint above, build Phase 1 only.

1. Set up the data model from section 5 exactly, with a real database and private file storage.
2. Add staff sign-in with the platform's built-in auth or Google sign-in limited to our company email domain. A signed-in email must match an active Person; anyone else sees "Ask the studio manager to add you."
3. Build Assets, Projects, the staff Asset page (read-only for now: versions, pins, comments, internal notes, decisions, Waiting on, approval summary), People and Settings (section 9, screens 1, 2, 3 and 5), with the status rules in section 6 and R10, enforcing section 4 on the server.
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

1. Build uploading versions (R1, R2), changing the due date, and adding and removing reviewers (R3), with the review request email (section 10) written to the outbox, and the Outbox screen.
2. Build the review page for outside reviewers (section 7, R9) and comments with pins, pages and internal notes (R7), on the review page and the staff Asset page, including "Open comments from version N".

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
