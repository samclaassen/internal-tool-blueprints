<!-- Mirrored from https://personalsoftwarefactory.com/blueprints/document-sharing . The page has a labelled drawing and build-or-buy notes; the build test is pending. Free to copy and adapt for your own team. -->

# Document Sharing

Blueprint BP-041 · Department: Sales · Replaces: DocSend, PDFs attached to emails
For sales teams and founders of 1 to 50 people who send decks and proposals to people outside the company.

> How to use this file: paste this whole document into your AI builder (Claude, ChatGPT, Cursor, Lovable, Replit, Type) as context. Then send the build prompts in section 15 one at a time. Do not move to the next phase until the acceptance checks for the current phase pass.

---

## 1. The problem

"We sent the proposal a week ago and have no idea if anyone opened it."

A small sales team emails a pitch deck or a proposal as an attachment. After that it is blind: nobody knows whether the prospect read it, which pages they lingered on, whether they forwarded it to their boss, or which old version is still going around. A rep follows up on a deck nobody opened, or misses the moment a buyer spent four minutes on the pricing page.

This blueprint is a sharing app for PDF files. The team uploads a PDF once and creates a separate link for each person or place it goes. A link can ask for an email before it opens, can allow or block the download, and can expire. Every visit is recorded with the pages viewed and the time spent on each, the rep is emailed when a link is opened, a visit from someone other than the intended recipient is marked, and a link nobody has opened after a few days triggers a reminder to follow up. A new version of the file replaces it behind every link at once.

## 2. What the real product does

Research basis: DocSend's pricing page (docsend.com/pricing), December 2026.

What we verified:

1. **Personal, $10 per user per month:** 1 user, basic sharing controls, document level analytics, 4 eSignatures a month, unlimited visitors.
2. **Standard, $45 per user per month:** everything in Personal plus sharing several files under one link, video analytics, file requests, custom branding and unlimited eSignatures.
3. **Advanced, $150 a month with 3 users included:** everything in Standard plus data rooms, email authentication for visitors, allow and block lists of visitors, dynamic watermarking, NDAs before viewing and screenshot protection.
4. **Advanced Data Rooms, $180 a month with 3 users included:** larger data rooms with group permissions, audit logs and data room analytics.
5. The page says visitors never need a license; only people with an account (users) are paid for.

A sales team of 10 on Standard pays $450 a month at the listed price, $5,400 a year.

### What this blueprint keeps

Documents that are PDF files kept in private storage, with numbered versions; a new version shown behind every existing link at once; one link per recipient or place, each with its own name, optional recipient, email gate, download setting and expiry date; links that can be turned off and on again; a page-by-page viewer in the browser; visits recorded with the pages seen and the seconds spent on each page; a mark on visits from someone other than the recipient and on visits from the team's own addresses; per-page averages for each version; an email to the rep when a link is opened; a reminder when a link sent to a named recipient has not been opened after a set number of days; archiving; and a CSV of every visit to a document.

### What this blueprint deliberately leaves out

Several files under one link and data rooms; eSignatures; video, image and spreadsheet files; verifying a visitor's email with a code; allow and block lists; watermarks and screenshot protection; NDAs before viewing; file requests; custom branding and domains; location of visitors; CRM and email plugins; and single sign-on.

## 3. Scope of v1

- One company, one time zone (Settings). Every date and time on screens, in emails and in the export is in that zone. Dates on screens and in emails are written like "Thu Oct 15", times as 24-hour HH:MM.
- Durations are written m:ss under an hour ("3:25", "0:08") and h:mm:ss from an hour up ("1:02:03").
- Files are PDFs only, at most 25 MB (26,214,400 bytes) each, kept in private storage. Nobody can open a file by guessing its address.
- The viewer draws the PDF in the browser one page at a time (for example with PDF.js). Turning downloads off hides the download button and refuses the download address; it can't stop a screenshot or the browser's own tools, and the link form says so: "Hides the download button. It can't stop screenshots."
- Staff sign in. Visitors never get an account.
- Email through an outbox. If no email provider is configured, emails are logged, not sent.

## 4. Roles

| Role | Who | Can do |
|---|---|---|
| Admin | Head of sales, founder | Everything a member can do, plus upload versions of, archive and reassign any document, change or turn off any link, People, Settings, the Outbox, the Events log and Run job now. |
| Member | Reps, marketing, anyone who sends documents | See every document, link and visit. Upload new documents (they become the owner). Upload versions of, archive and unarchive, and reassign documents they own. Create links on any document that is not archived. Change, turn off and turn on links they created. Preview and export any document. |
| Visitor | Anyone with a link, no account | Through a link only: give an email if the link asks for one, view the current version page by page, download it if the link allows. |

The server enforces every permission in this table, including on direct requests.

## 5. Data model

All IDs are strings and all timestamps are UTC. Text limits count characters after trimming spaces at both ends, and emails are stored lowercase.

**Settings** (one row): company_name (text, 1 to 80), company_domain (text, for example ledgerline.example; addresses on it are staff), time_zone (IANA name), reminder_time (HH:MM, default 09:00), unopened_after_days (whole number 1 to 30, default 3).

**Person** (staff): id, name (2 to 80), email (unique), role: admin | member, active (boolean, default true).

**Document**: id, title (1 to 80, unique ignoring case), owner_id (an active Person), archived_at (timestamp or empty), created_at. The current version is the one with the highest number.

**Version**: id, document_id, number (1, 2, 3 and so on, unique per document, never reused), file_name (as uploaded), page_count (whole number, 1 or more, read from the PDF on upload), storage_key (documents/<document id>/v<number>.pdf), note (0 to 200, optional, what changed), uploaded_by (Person), uploaded_at.

**Link**: id, document_id, name (1 to 80, unique within its document ignoring case, for example "Brightway: Ella Ford"), recipient_name (0 to 80, optional), recipient_email (optional; never on company_domain), token (at least 32 URL-safe characters from a cryptographic random source, unique, never changed), require_email (boolean, default true), allow_download (boolean, default false), expires_on (date or empty), notify_on_open (boolean, default true), created_by (Person), created_at, disabled_at (timestamp or empty), last_open_email_at (timestamp or empty), unopened_reminder_at (timestamp or empty).

**Visit**: id, link_id, version_id (the version shown), visitor_key (a random id kept in a cookie in the visitor's browser, one per browser), visitor_email (empty when the link did not ask), internal (boolean: visitor_email is on company_domain), other_viewer (boolean: the link has a recipient_email, the visitor gave an email, and the two differ), started_at, last_seen_at, total_seconds (whole number: the sum of its page seconds), downloaded_at (timestamp or empty).

**PageView**: id, visit_id, page (whole number from 1 to the version's page_count), seconds (whole number, 0 or more), first_seen_at. One row per visit and page.

**Event** (append-only) and **Notification** (outbox): id, at, actor, type, data; and id, kind, to_email, subject, body, status: queued | sent | failed | logged, error, created_at.

## 6. Visits and page time

A **counted visit** is a visit that is not internal. Every count, average, list total, "last viewed" time, notification and export uses counted visits only. Internal visits are still listed on the link page, marked "Internal", so the team can see them.

**Starting a visit.** When a visitor opens /l/<token> on an active link (R4) and has passed the email gate (R5), the server starts a visit on the document's current version, unless it continues one: the same browser (visitor_key) on the same link, on the same version, with last_seen_at no more than 30 minutes ago. A continued visit keeps adding time to the same row and sends no email.

**Page time.** The viewer reports the page it shows as soon as it shows it (this creates the PageView row with 0 seconds) and then every 5 seconds while the browser tab is visible: { visit, page, seconds since the last report while visible }. The server adds the seconds to that page, after making them a whole number from 0 to 10 (a negative number counts as 0, more than 10 counts as 10), adds them to total_seconds and sets last_seen_at to now. Time with the tab hidden is not counted.

**Pages viewed** is the number of PageView rows of a visit. **Completion** is pages viewed divided by the version's page_count, as a whole percent rounded half up.

**Per-page averages** on a document page are shown for one version at a time (the current one by default). For each page: the average time is the sum of that page's seconds over the version's counted visits, divided by the number of those visits (a visit that never reached the page adds 0), rounded half up to a whole second; reached is the number of those visits with a PageView for that page, divided by the number of visits, as a whole percent rounded half up. With no counted visits on the version, the table says "No visits on version N yet."

### Worked examples (seed data in section 14; today is Thursday, October 15, 2026)

| Visit | Version | Pages and seconds | Shown as |
|---|---|---|---|
| ella@brightway.example on "Brightway: Ella Ford" (deck), Mon Oct 12 14:02 | Deck v2, 12 pages | 1: 20, 2: 35, 3: 15, 4: 62, 5: 40, 6: 8, 7: 25 | 3:25, 7 of 12 pages, 58% |
| dan@brightway.example on the same link, Wed Oct 14 16:30 | Deck v2 | all 12 pages, 275 seconds | 4:35, 12 of 12, 100%, Other viewer |
| Anonymous on "Website: demo request page", Tue Oct 13 20:10 | Deck v2 | 1: 6, 2: 4, 3: 3, 4: 12, 5: 5 | 0:30, 5 of 12, 42% |
| marcus@ledgerline.example on "Brightway: Ella Ford" (deck), Fri Oct 9 10:01 | Deck v2 | 1: 5 | Internal, not counted |

| Situation | Result |
|---|---|
| Per-page averages for deck version 2 | 3 counted visits. Page 4: (62 + 95 + 12) / 3 = 56.33, shown 0:56, reached 3 of 3 (100%). Page 12: 41 / 3 = 13.67, shown 0:14, reached 1 of 3 (33%) |
| Per-page averages for deck version 1 | 1 counted visit. Page 1: 0:08, reached 100%. Page 4: 0:00, reached 0% |
| raj@kestrel.example opens "Kestrel Labs: Raj Mehta" for the first time | A visit starts on Security overview v1. Hana Sato is emailed "raj@kestrel.example opened Security overview" |
| He closes the tab and opens the link again 10 minutes later in the same browser | The same visit continues. No email |
| sam@brightway.example opens "Brightway: Ella Ford" (deck) | Marked Other viewer. Marcus Lee is emailed "Other viewer: sam@brightway.example opened Ledgerline overview deck" |
| The job runs at 09:00 today | Hana: "Not opened yet: Security overview, sent to Raj Mehta on Mon Oct 12" |

## 7. Documents, versions and links

| Action | Who | Effect |
|---|---|---|
| Upload document | Staff | Title and a PDF (R1). Creates version 1; the uploader is the owner |
| Upload version | The owner or an admin | A PDF and an optional note. Gets the next number and becomes current behind every link at once. Visits already recorded keep their version |
| Preview | Staff | The viewer for any version, inside the app. Never records a visit, never asks for an email |
| Change owner | The owner or an admin | To another active Person |
| Create link | Staff, on a document that is not archived | Name, recipient name and email (optional), require email, allow download, expires on, notify on open. Gets a new token. The link page shows the full address /l/<token> with a Copy button |
| Change link | Its creator or an admin | Every field except the token. Changing expires_on to a later date makes an expired link work again |
| Turn off, Turn on | Its creator or an admin | Sets or clears disabled_at. The token stays the same |
| Archive, Unarchive | The owner or an admin | Archive hides the document from Documents (unless Show archived is on) and stops all its links; unarchive restores both, with the same tokens |
| Download | Visitor, on a link that allows it | The current version's PDF, named as uploaded. Sets downloaded_at on the visitor's visit |

Nothing is deleted: documents are archived and links turned off. An archived document refuses new versions, new links and owner changes ("This document is archived."); its links can still be changed, turned off and turned on, but stay Archived until the document is unarchived.

**Link status** is worked out when shown, in this order: Archived (the document is archived), Off (disabled_at is set), Expired (expires_on is before today in the company time zone; a link works through the whole of its expiry day), Active.

**The viewer page.** /l/<token> shows the company name, the document title, the current page drawn from the PDF, "Page 3 of 12", Previous and Next buttons (and the arrow keys), and a Download button only when the link allows downloads. It never shows staff names, other links, visit data or earlier versions. If the browser is signed in as staff, it shows "You are signed in as staff. This visit is not recorded." at the top and records nothing.

## 8. Business rules

- **R1. Files.** An upload must be a PDF by its contents, not only its name ("Upload a PDF file."), and at most 26,214,400 bytes ("Files can be up to 25 MB."). An empty file counts as the wrong type. A PDF whose pages can't be counted is refused ("This PDF could not be read."). Files are served only to signed-in staff, or through an active link for the current version of its own document; any other request gets a 404.
- **R2. Titles and names.** A document title must be 1 to 80 characters ("Give the document a title (1 to 80 characters).") and unique ignoring case ("A document called <existing title> already exists."). Link names must be 1 to 80 characters ("Name the link (1 to 80 characters).") and unique within its document ignoring case ("This document already has a link called <existing name>."). Recipient names can be up to 80 characters ("Keep the recipient name to 80 characters.") and a version note up to 200 ("Keep the note to 200 characters.").
- **R3. Recipients and expiry.** A recipient email is optional; when given it must be valid ("Enter a valid email address.": one @, something before it, a domain with a dot after it, no spaces, at most 254 characters) and must not be on company_domain ("<company_domain> addresses are staff. Use Preview instead."). expires_on, when set, must be today or later in the company time zone ("Pick an expiry date of today or later.").
- **R4. Active links.** A link opens only while its status is Active. An unknown token, or a link that is Archived, Off or Expired, shows the same page, "This link is no longer active.", with HTTP status 404, so a link reveals nothing about why. The same applies to its file, download and page reports.
- **R5. Email gate.** On a link with require_email, the visitor must enter a valid email (same rule as R3, same message) before anything of the document is shown or sent. The email is not verified; the link page says "Emails are typed by the visitor and not checked." The browser remembers the email for that link for 30 days (a cookie), so a returning visitor is not asked again. Links without require_email never ask, and their visits have no email.
- **R6. Visit marks.** A visit is internal when its email is on company_domain, and other_viewer when the link has a recipient_email and the visitor's email differs from it. A visit can't be both: an internal visit is never other_viewer.
- **R7. Page reports** (section 6) for a page outside 1 to the visit's page_count are refused ("No such page.", HTTP 400). Reports for a visit from another browser or another link get a 404. A report arriving more than 30 minutes after the visit's last_seen_at is refused with HTTP 409, and the viewer starts a new visit without asking for the email again.
- **R8. Downloads.** The download address refuses links without allow_download ("Downloads are turned off for this link.", HTTP 403). A download request from a browser with no visit on that link is sent to the link page first, so the email gate applies.
- **R9. Open emails.** When a counted visit starts (not when one continues) on a link with notify_on_open, the server emails the link's creator, or the document's owner if the creator is inactive, unless an open email for that link was sent less than 60 minutes ago (last_open_email_at). Sending sets last_open_email_at. Internal visits send nothing and don't touch last_open_email_at.
- **R10. Unopened reminder.** Section 10.
- **R11. People.** An admin adds people, edits names and roles, and deactivates and reactivates them. Deactivating a person who owns any document that is not archived is refused ("<name> owns <n> documents. Reassign them first."; "<name> owns 1 document. Reassign it first." when there is one). The last active admin can't be deactivated or made a member ("Keep at least one active admin."). New people need a name of 2 to 80 characters ("Enter a name of 2 to 80 characters.") and an email on company_domain that no other person has ("<email> is already on the team."). Once deactivated, a person can't sign in; the links they created keep working, and their emails go to the document's owner. Nobody inactive can own a document or upload a version.
- **R12. Events.** Every change writes an event (uploads, link changes, archiving, people changes, visits started, downloads); events are never edited or deleted. Page reports do not write events.

Refusals by permission use one message: "Only the document's owner or an admin can do this." for documents and "Only the link's creator or an admin can change this link." for links.

## 9. Screens

1. **Activity** (staff home): counted visits, newest first by started_at, 50 per page: who (the visitor email, or "Anonymous"), document, link name, started, duration, pages viewed ("7 of 12"), completion, and marks (Other viewer, Downloaded). An "Only my links" switch (off by default) limits it to links the signed-in person created; with nothing to show it says "No visits on your links yet."
2. **Documents**: one row per document that is not archived (archived ones too when "Show archived" is on): title, owner, current version ("v2"), pages, number of links (any status), counted visits in the last 7 days (today and the 6 days before, by started_at in the company time zone), and last viewed (the latest last_seen_at of its counted visits, "Wed Oct 14 16:34", or "Not viewed yet"). Sorted by last viewed, newest first, then documents never viewed, by title. Upload document button.
3. **Document page**: title, owner, archived state, versions (number, file name, pages, note, uploaded by and when; the current one first), Upload version, Preview, Change owner, Archive or Unarchive, Export visits, the links table (name, recipient, created by, created, status, counted visits, last viewed) with Create link, and the per-page averages (section 6) with a version switcher, showing "3 visits" for the version, then page, average time and reached.
4. **Link page**: every field of the link, its status, the full address with Copy, Change, Turn off or Turn on, and its visits, newest first: who, started, version ("v2"), duration, pages viewed, completion, marks (Other viewer, Internal, Downloaded). The header says "2 visits", counting counted visits only. Opening a visit lists each page it reached with its seconds (m:ss).
5. **Viewer** for visitors (section 7), with the email gate (R5).
6. **People**, **Settings** (every Settings field; unopened_after_days outside 1 to 30 is refused with "Pick a number of days from 1 to 30."), **Outbox**, **Events** (admins). Settings has Run job now, which runs exactly what the scheduled job runs.

## 10. Notifications

| Trigger | Recipient | Subject |
|---|---|---|
| A counted visit starts (R9) | The link's creator, or the document's owner if the creator is inactive | "raj@kestrel.example opened Security overview"; "Someone opened Ledgerline overview deck" when the visit has no email |
| The same, for an other_viewer visit | The same | "Other viewer: sam@brightway.example opened Ledgerline overview deck" |
| A link sent to a recipient has not been opened | The link's creator, or the document's owner if the creator is inactive | "Not opened yet: Security overview, sent to Raj Mehta on Mon Oct 12" |

The open email body gives the link name, the version, the time the visit started and a link to the link page. The reminder body gives the link name, the recipient's email and a link to the link page. When the recipient has no name, the subject uses their email: "sent to raj@kestrel.example on Mon Oct 12".

**Unopened reminder.** Once a day, at or after reminder_time in the company time zone, a link gets one reminder when all of these hold: its status is Active; it has a recipient_email; the calendar date of its created_at, in the company time zone, is unopened_after_days or more days before today; it has no counted visit; and unopened_reminder_at is empty. Sending sets unopened_reminder_at. Turning the link off and on, or changing it, does not reset the reminder.

Write every email to the outbox first, then send it. A job (protected by a CRON_SECRET header) runs every 15 minutes and sends reminders only on runs at or after reminder_time. It is safe to run twice: a run that changes nothing writes no event and sends no email.

## 11. Time

All "now" reads on the server go through one function that adds the development clock offset, so expiry, the 30-minute and 60-minute windows and reminders can be tested by moving the clock. Seconds on a page are measured by the viewer, not the server clock.

## 12. Export

Export visits, from a document page: a CSV with one row per counted visit to any link of the document, on every version. Columns: link_name, recipient_email, visitor_email, started_at (YYYY-MM-DD HH:MM in the company time zone), version, seconds, pages_viewed, page_count, completion_percent (whole number), downloaded (yes or no), other_viewer (yes or no). Empty values are empty cells. Sorted by started_at, oldest first.

## 13. Edge cases

- The same person opens two links to the same document: two visits on two links, each counted on its own link.
- A new version is uploaded while a visitor is reading: their visit stays on the old version until they reload; a reload starts a new visit on the new version (an open email only if the 60-minute window allows).
- The new version has fewer pages: earlier visits keep their own page_count and completion; page reports for the old visit are still checked against the old version.
- A link expires during a visit: the next page report gets the "no longer active" 404, and the viewer shows "This link is no longer active."
- Two people at the prospect's office open a link from one shared computer with the same email remembered: one browser, so a second open within 30 minutes continues the first visit.
- A visitor opens a link with require_email turned off after an email was remembered: no email is recorded, because the link does not ask.
- An owner is deactivated: refused until their documents are reassigned (R11).

## 14. Seed data

Company "Ledgerline", a 12-person company that sells inventory software; company_domain ledgerline.example; time zone America/New_York; reminder_time 09:00; unopened_after_days 3. Dates are relative to today; the examples assume today is Thursday, October 15, 2026. Times are New York time.

Staff (emails firstname@ledgerline.example): Nina Alvarez (admin, head of sales), Marcus Lee (member, account executive), Hana Sato (member, account executive), Owen Price (member, marketing).

Documents and versions (seed files are generated placeholder PDFs with the stated number of pages, each page showing the document title, the version and the page number):
- **Ledgerline overview deck** (owner Owen, created Mon Sep 14 09:00). v1, ledgerline-overview-v1.pdf, 10 pages, uploaded by Owen Mon Sep 14 09:00. v2, ledgerline-overview-v2.pdf, 12 pages, note "New pricing slide on page 4.", uploaded by Owen Mon Oct 5 10:00.
- **Brightway proposal** (owner Marcus, created Fri Oct 9 09:30). v1, brightway-proposal.pdf, 8 pages, uploaded by Marcus Fri Oct 9 09:30.
- **Security overview** (owner Nina, created Thu Oct 1 13:00). v1, security-overview.pdf, 4 pages, uploaded by Nina Thu Oct 1 13:00.

Links (notify_on_open is on for all; none is turned off; no marker is set):
- L1 **"Brightway: Ella Ford"** on Ledgerline overview deck, recipient Ella Ford, ella@brightway.example, created by Marcus Fri Oct 9 10:00, require_email on, allow_download off, no expiry, token brightway-deck-seedlink-000000000001.
- L2 **"Brightway: Ella Ford"** on Brightway proposal, recipient Ella Ford, ella@brightway.example, created by Marcus Fri Oct 9 10:05, require_email on, allow_download on, expires Fri Oct 30, token brightway-prop-seedlink-000000000002.
- L3 **"Website: demo request page"** on Ledgerline overview deck, no recipient, created by Owen Mon Sep 14 09:10, require_email off, allow_download on, no expiry, token website-deck-seedlink-00000000000003.
- L4 **"Kestrel Labs: Raj Mehta"** on Security overview, recipient Raj Mehta, raj@kestrel.example, created by Hana Mon Oct 12 11:00, require_email on, allow_download off, no expiry, token kestrel-security-seedlink-0000000004.
- L5 **"Pinecrest: Tom Ruiz"** on Ledgerline overview deck, recipient Tom Ruiz, tom@pinecrest.example, created by Hana Tue Oct 13 15:00, require_email off, allow_download off, expires Wed Oct 14, token pinecrest-deck-seedlink-000000000005.

Visits (visitor_key seed-visitor-1 to seed-visitor-6 in this order; each visit's last_seen_at is its started_at plus its total seconds; each page's first_seen_at is the visit's started_at plus the seconds of the pages before it):
1. L1, ella@brightway.example, deck v2, started Mon Oct 12 14:02:00. Pages 1: 20, 2: 35, 3: 15, 4: 62, 5: 40, 6: 8, 7: 25 (205 seconds).
2. L1, dan@brightway.example (other viewer), deck v2, started Wed Oct 14 16:30:00. Pages 1: 10, 2: 12, 3: 9, 4: 95, 5: 30, 6: 14, 7: 22, 8: 18, 9: 11, 10: 7, 11: 6, 12: 41 (275 seconds).
3. L2, ella@brightway.example, proposal v1, started Tue Oct 13 09:15:00, downloaded Tue Oct 13 09:18:00. Pages 1: 15, 2: 30, 3: 48, 4: 120, 5: 64, 6: 20, 7: 9, 8: 14 (320 seconds).
4. L3, no email, deck v1, started Wed Sep 30 11:00:00. Pages 1: 8, 2: 6, 3: 10 (24 seconds).
5. L3, no email, deck v2, started Tue Oct 13 20:10:00. Pages 1: 6, 2: 4, 3: 3, 4: 12, 5: 5 (30 seconds).
6. L1, marcus@ledgerline.example (internal), deck v2, started Fri Oct 9 10:01:00. Page 1: 5 (5 seconds).

The outbox and the events log start empty.

## 15. Build plan

Send these prompts one at a time after pasting this file. Each phase ends with checks you can run by clicking through the app. Start each phase's checks from a fresh load of the seed (the reset button); checks within a phase run in order on the same data. Because the checks quote dates ("Wed Oct 14 16:34", "sent to Raj Mehta on Mon Oct 12"), run them with the server's clock at Thursday, October 15, 2026, 08:00 New York time. Checks that act as a visitor use a private browser window with no staff session, a new one for each visitor.

### Phase 1: Foundation, documents and visit data

```
Using the Document Sharing blueprint above, build Phase 1 only.

1. Set up the data model from section 5 exactly, with a real database and private file storage.
2. Add staff sign-in with the platform's built-in auth or Google sign-in limited to our company email domain. A signed-in email must match an active Person; anyone else sees "Ask your admin to add you."
3. Build Activity, Documents, the Document page and the Link page (section 9, screens 1 to 4), read-only for now, with counted visits, completion and per-page averages exactly as in section 6, link status as in section 7, and People and Settings (screen 6) with R11, enforcing section 4 on the server.
4. Load the seed data from section 14, with dates relative to today, generating the placeholder PDFs.
5. Add a "sign in as" switcher, a "move the clock forward" control and a "reset to seed data" button, all visible only in development.

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] Signed in as Nina, Documents lists Ledgerline overview deck (Owen Price, v2, 12 pages, 3 links, 3 visits in the last 7 days, last viewed Wed Oct 14 16:34), then Brightway proposal (Marcus Lee, v1, 8 pages, 1 link, 1 visit, last viewed Tue Oct 13 09:20), then Security overview (v1, 4 pages, 1 link, 0 visits, "Not viewed yet").
- [ ] Ledgerline overview deck's page shows "3 visits" for version 2, page 4 at 0:56 reached by 100% and page 12 at 0:14 reached by 33%; switching to version 1 shows "1 visit", page 1 at 0:08 (100%) and page 4 at 0:00 (0%).
- [ ] The deck's links table shows "Pinecrest: Tom Ruiz" as Expired and the two other links as Active.
- [ ] The link page of "Brightway: Ella Ford" on the deck says "2 visits" and lists dan@brightway.example (Wed Oct 14 16:30, 4:35, 12 of 12, 100%, Other viewer), then ella@brightway.example (Mon Oct 12 14:02, 3:25, 7 of 12, 58%), then marcus@ledgerline.example marked Internal; opening Ella's visit shows page 4 at 1:02.
- [ ] Activity lists 5 visits, newest first, starting with dan@brightway.example on Ledgerline overview deck and ending with Anonymous on Wed Sep 30, with no row for Marcus's internal visit; as Marcus, "Only my links" leaves 3 visits, and as Hana it says "No visits on your links yet."
- [ ] Signed in as Marcus, People, Settings, the Outbox and Events are not offered, and direct requests for them are refused.

### Phase 2: Uploads, links and the viewer

```
Using the Document Sharing blueprint above, build Phase 2 only.

1. Build Upload document, Upload version, Change owner and Preview (section 7) with R1 and R2.
2. Build Create link, Change link, Turn off and Turn on (section 7) with R2 and R3, and the full link address with Copy.
3. Build the viewer at /l/<token> (section 7) with link status (R4), the email gate (R5) and downloads (R8). Do not record visits yet.

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] Owen uploads a 3-page PDF as "Implementation guide": it shows v1 with 3 pages and Owen Price as owner; uploading a PNG is refused with "Upload a PDF file.", a 26 MB PDF with "Files can be up to 25 MB.", and the title "ledgerline overview deck" with "A document called Ledgerline overview deck already exists."
- [ ] Signed in as Marcus, the deck's page offers no Upload version button, and a direct request to upload one is refused with "Only the document's owner or an admin can do this."
- [ ] Hana creates "Kestrel Labs: Raj Mehta" on the deck with recipient raj@kestrel.example; its link page shows a full /l/ address whose token has at least 32 characters. Naming a new link on Brightway proposal "brightway: ella ford" is refused with "This document already has a link called Brightway: Ella Ford.", and the recipient nina@ledgerline.example with "ledgerline.example addresses are staff. Use Preview instead."
- [ ] In a private window, /l/kestrel-security-seedlink-0000000004 asks for an email before showing anything; "raj@kestrel" is refused with "Enter a valid email address."; raj@kestrel.example shows Security overview at "Page 1 of 4" with Previous and Next and no Download button, and a direct request to the download address is refused with "Downloads are turned off for this link."
- [ ] In a private window, /l/website-deck-seedlink-00000000000003 opens without asking for an email at "Page 1 of 12", and Download saves ledgerline-overview-v2.pdf.
- [ ] /l/pinecrest-deck-seedlink-000000000005 and /l/no-such-token-0000000000000000000000 both show "This link is no longer active."; after Marcus turns off "Brightway: Ella Ford" on the deck its address shows the same, and after he turns it on again the same address opens.
- [ ] Opening any link while signed in as staff shows "You are signed in as staff. This visit is not recorded.", and Hana's attempt to turn off "Brightway: Ella Ford" is refused with "Only the link's creator or an admin can change this link."

### Phase 3: Recording visits and open emails

```
Using the Document Sharing blueprint above, build Phase 3 only.

1. Record visits and page time from the viewer (section 6) with R6 and R7, including continuing a visit within 30 minutes and recording downloads (R8).
2. Write the open emails (R9, section 10) to the outbox, and build the Outbox screen.
3. Make a new version start new visits on the new version (section 13).

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] In a private window, raj@kestrel.example opens /l/kestrel-security-seedlink-0000000004, stays about 10 seconds on page 1 and about 10 on page 2: the link page shows 1 visit by raj@kestrel.example with 2 of 4 pages and 50%, each page between 0:05 and 0:15, and the outbox has one email to hana@ledgerline.example, "raj@kestrel.example opened Security overview".
- [ ] He closes the tab and opens the link again in the same window: still 1 visit and 1 email. After the clock moves 31 minutes forward he opens it again: he is not asked for his email, the link page shows 2 visits, and the outbox still has only one open email for that link.
- [ ] In a new private window, nina@ledgerline.example opens /l/brightway-deck-seedlink-000000000001: the link page lists the visit marked Internal, no email is written, and Documents still shows 3 visits in the last 7 days for the deck.
- [ ] In a new private window, sam@brightway.example opens the same link: the visit is marked Other viewer, marcus@ledgerline.example gets "Other viewer: sam@brightway.example opened Ledgerline overview deck", and a direct page report for page 13 on that visit is refused with "No such page.", while one claiming 600 seconds adds 0:10.
- [ ] In a new private window, Download on /l/website-deck-seedlink-00000000000003 marks that visit Downloaded on the link page and in Activity, and owen@ledgerline.example gets "Someone opened Ledgerline overview deck".
- [ ] Owen uploads a 5-page PDF as version 3 of the deck: /l/website-deck-seedlink-00000000000003 then shows "Page 1 of 5", dan@brightway.example's visit still shows 12 of 12 on v2, and the per-page averages for version 2 are unchanged.

### Phase 4: Reminders, archiving, people and export

```
Using the Document Sharing blueprint above, build Phase 4 only.

1. Build the reminder job (section 10) with Run job now in Settings, protected by CRON_SECRET and safe to run twice.
2. Build Archive, Unarchive and Show archived (section 7).
3. Build deactivating and reactivating people with R11, including where emails go when a link's creator is inactive.
4. Build Export visits (section 12).

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] Moving the clock to 09:00 and running the job writes exactly 1 email, "Not opened yet: Security overview, sent to Raj Mehta on Mon Oct 12", to hana@ledgerline.example; running it again adds nothing.
- [ ] Marcus archives Brightway proposal: it leaves Documents until Show archived is on, and /l/brightway-prop-seedlink-000000000002 shows "This link is no longer active."; after he unarchives it the same address opens again.
- [ ] Nina's attempt to deactivate Owen is refused with "Owen Price owns 1 document. Reassign it first."; after she makes herself owner of the deck, deactivating Owen works, and a new private-window visit to /l/website-deck-seedlink-00000000000003 emails nina@ledgerline.example "Someone opened Ledgerline overview deck".
- [ ] Export visits on Ledgerline overview deck gives a CSV with 4 rows, oldest first: the first is "Website: demo request page" at 2026-09-30 11:00, version 1, 24 seconds, 3 of 10 pages, completion_percent 30, downloaded no, and the last is dan@brightway.example at 2026-10-14 16:30 with other_viewer yes; there is no row for marcus@ledgerline.example.

## 16. Variations

- Several files under one link, as a simple data room for a deal.
- A code emailed to the visitor to confirm their address before the link opens.
- A watermark with the visitor's email drawn on every page.
- A Slack message to the rep when a link is opened.
- Allow and block lists of email domains for a link.
- A weekly email to each rep summarizing visits to their links.
