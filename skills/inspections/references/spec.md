<!-- Mirrored from https://personalsoftwarefactory.com/blueprints/inspections . The page has a labelled drawing, build-or-buy notes and the build-test results. Free to copy and adapt for your own team. -->

# Inspections

Blueprint BP-033 · Department: Ops · Replaces: SafetyCulture (now Mitti), paper checklists on clipboards, audit spreadsheets
For teams of 5 to 200 people who check sites, stores or kitchens against a standard.

> How to use this file: paste this whole document into your AI builder (Claude, ChatGPT, Cursor, Lovable, Replit, Type) as context. Then send the build prompts in section 15 one at a time. Do not move to the next phase until the acceptance checks for the current phase pass.

---

## 1. The problem

"The audit says the fire exit was blocked again, and nobody fixed it after last month's audit either."

A retailer, restaurant group or facilities team runs checks on paper: daily opening checklists, monthly store audits, safety walks. The clipboards get filed, failed items are mentioned to someone in passing, scores live in a spreadsheet that one person updates, and nobody can show which store keeps failing the same item or whether last month's problems were fixed.

This blueprint is an inspections app: checklists built from templates, filled in on a phone at the site with photos, scored the same way every time, failed items turned into corrective actions with an owner and a due date, scheduled inspections that show when they are overdue, and reports by site over time.

## 2. What the real product does

Research basis: SafetyCulture's pricing page (safetyculture.com/pricing), October 2026. The product is now sold as Mitti (by SafetyCulture).

What we verified:

1. **Plans.** Free: $0 for teams of up to 10 seats, with 5 active inspection templates, basic analytics, training, tasks and issue reporting, and basic data history. Premium: $24 per seat per month billed annually (save 17%) or $29 monthly, with unlimited active templates and multi-language templates, advanced analytics and training, permissions, integrations and single sign-on. Enterprise: custom price. Teams running several sites can ask for a fixed price per location with unlimited users. Plans can be tried free for 30 days.
2. **AI** is included in every plan, as monthly AI credits per seat (300 on Free, from 500 on Premium, from 800 on Enterprise).
3. **Reports** are PDF and web on Free, and PDF, Word, Excel and web on paid plans. The analytics dashboard keeps 30 days of data on Free.

A team of 10 seats pays $2,880 a year on Premium, billed annually.

### What this blueprint keeps

Templates with sections and questions (yes, no or not applicable; ratings; numbers with an acceptable range; text; photos; signatures), each with a weight; inspections at a site, filled in on a phone; scoring the same way every time; failed answers that create corrective actions with an owner, a due date and evidence of the fix; scheduled inspections with due and overdue states; a printable report; scores by site over time; repeat failures; CSV export.

### What this blueprint deliberately leaves out

Offline mode and mobile apps, AI features, training courses, sensors and telematics, lone worker and investigations, multi-language templates, integrations and single sign-on.

## 3. Scope of v1

- One company with several sites, one time zone (Settings; default America/New_York).
- Inspections are filled in on a phone in the browser with a connection; photos are taken with the phone camera through the browser and stored privately (up to 10 MB each).
- Email through an outbox. If no email provider is configured, emails are logged, not sent. Links in emails use the app's base URL setting.
- Sign-in: the platform's built-in auth if it has one; otherwise build Google sign-in limited to the company email domain (northline.example in the seed). Every page except sign-in needs a signed-in, active Person.
- If the database is empty when the app starts, it loads the seed data (section 14); a real deployment then replaces the seed people in People.

## 4. Roles

| Role | Who | Can do |
|---|---|---|
| Admin | Operations or safety lead | Everything: sites, people, templates, schedules, every inspection and action, reports, export. |
| Manager | Store or site managers | See inspections and actions for their sites, assign and close actions, run inspections. |
| Inspector | Anyone who carries out checks | Start and complete inspections at sites they are assigned to, and see their own inspections and the actions assigned to them. |

The server enforces every permission. In detail:

- **Inspections.** Inspectors see the inspections they carried out or are assigned to, at sites they are assigned to (so Sam does not see Luis's I-0042 at Riverside); managers see every inspection at the sites they manage; admins see everything. R6 means exactly this. Anyone can start an inspection by hand at a site they work at. A due scheduled inspection can be started by its assignee or the site's manager, and whoever starts it becomes its inspector. Only that inspector or an admin can change answers; managers can view an in-progress inspection but not edit it.
- **Actions.** Admins and the site's manager close and reassign actions. Inspectors see actions assigned to them but cannot close them. An action can be reassigned only to an active person who works at its site (its manager, its inspectors or an admin), and reassigning sends no email.
- **Admin screens.** Templates, Schedules, People, Settings, the Outbox and Run job now are admin only. A real scheduler runs the hourly job through the same endpoint with a secret token.
- **Sites and export.** Everyone sees Sites for their own sites, and its figures use only the inspections and actions that person can see. Admins and managers export (section 12), managers only for their own sites; Admin's "export" in the table above means every site.

## 5. Data model

All IDs are strings. Timestamps in UTC.

**Settings** (one row): company_name, time_zone, action_due_days_high (1), action_due_days_normal (7).

**Person**: id, name, email, role: admin | manager | inspector, site_ids, active.

**Site**: id, name, address, manager_id.

**Template**: id, name, version, status: draft | published | archived, sections: list of { title, questions: list of { id, text, kind: yes_no | rating | number | text | photo | signature, weight (points, default 1), min, max (numbers), photo_required_on_fail, high_priority } }. Each version is its own row, keyed by id and version: draft is an unpublished edit, published is the current version, archived is an older version (or a retired template). A question keeps its id across versions, which is how a repeat failure finds "the same question". The signature is a question of kind signature in a final "Sign-off" section: at most one per template, never not applicable and worth no points; the signer's typed name (and an optional drawing) is stored in Inspection.signature.

**Schedule**: id, template_id, site_id, every: daily | weekly | monthly, weekday or day_of_month, due_time, assignee_id, active.

**Inspection**: id, number (I-0001), template_id, template_version, site_id, inspector_id, schedule_id, due_at, started_at, completed_at, status: due | in_progress | completed | missed | site_closed, score_percent, signature.

**Answer**: inspection_id, question_id, value, not_applicable, failed (calculated), note, photos.

**Action** (corrective action): id, number (A-0001), inspection_id, question_id, site_id, title, priority: high | normal, assignee_id, due_on, status: open | done, done_note, done_photos, done_at. Whether an action is a repeat failure is not stored: it is worked out from section 6's rule wherever it is shown, like Answer.failed.

**Event** (append-only) and **Notification** (outbox): id, at, actor, type, data; and id, number (N-0001), created_at, kind, to_email, subject, body, status: queued | sent | failed | logged, error. Each run of the hourly job writes an event with what it created, marked missed and emailed, and Run job now shows that summary.

## 6. Scoring and failures

- A **yes/no** question fails on No. A **rating** (1 to 5) fails at 2 or below. A **number** fails outside min to max; a number question needs a min, a max or both. Text, photo and signature questions never fail and carry no points. A photo question is answered by at least one photo, and a text question by some text.
- Every question kind except signature can be marked not applicable.
- **Score** = points earned ÷ points possible × 100, rounded to the nearest whole percent, where points possible is the sum of weights of scorable questions not marked not applicable, and points earned is the sum of weights of those that didn't fail. A rating that passes earns its weight × (rating − 1) ÷ 4; a failed answer earns nothing. Halves round up (88.5% is 89%). If every scorable question is not applicable, the inspection has no score, shown as "—". A weight of 0 is allowed; a blank weight means 1.
- Every failed answer creates one action when the inspection is completed, titled with the question, at the inspection's site, assigned to the site's manager at the moment of completion, due action_due_days_high days later for high-priority questions and action_due_days_normal otherwise. Days count from the completion date in the company time zone.
- A **repeat failure** is a question that failed at the same site in the previous completed inspection from the same template. "Previous completed inspection" is the latest completed one from that template (any version) at that site before this one; missed, site-closed and unfinished inspections don't count. "The same question" means the same question id.

### Worked examples (seed data in section 14; today is Thursday, October 15, 2026)

| Inspection | Answers | Score | Actions |
|---|---|---|---|
| Monthly store audit, Riverside (I-0042, completed Oct 6) | 20 scorable questions of weight 1, 2 not applicable; 16 passed and 2 failed (Fire exit clear: No; Stockroom tidy: rating 2) | 16 ÷ 18 = 89% | A-0031 Fire exit clear (high, due Oct 7, done Oct 7), A-0032 Stockroom tidy (normal, due Oct 13, still open: overdue) |
| Daily opening checklist, Harbor (today) | Fridge temperature 9 °C (range 0 to 5) | | A new high-priority action "Fridge temperature", due tomorrow |
| Monthly store audit, Riverside (Nov) | Fire exit clear: No again | | Marked as a repeat failure |

## 7. Schedules

- Each schedule creates its next inspection with status due: daily ones at 00:00 for that day, weekly and monthly ones at 00:00 company time three calendar days before the due date (the Nov 6 audit appears on Nov 3).
- Weekdays are numbered 1 (Monday) to 7 (Sunday). A day_of_month of 29 to 31 falls on the last day of shorter months. Due times are local and stay the same across daylight-saving changes.
- An inspection uses the template version that is published when it is started.
- A due inspection not completed by its due time plus 12 hours becomes **missed**; the site manager is emailed, and the next one is still created on time. The deadline is inclusive: a 09:00 checklist is missed from 21:00:00. A scheduled inspection that was started but not completed is missed at the same time, and its answers are kept read-only. Inspections started by hand are never missed. If the site manager is inactive, the inspection is still marked missed and no email is sent.
- The job never back-fills: if it didn't run while an inspection's window was open (from its creation time to its missed time), that inspection is not created later and no missed email is sent for it.
- Completing an inspection that was started from a schedule fulfils it; extra inspections can always be started by hand, and only the scheduled inspection itself fulfils the schedule.
- Schedules are paused, not deleted: pausing stops new inspections and keeps the ones already created. A new assignee takes over the schedule's inspections that haven't been started. If the assignee becomes inactive, inspections are created unassigned. A schedule whose template has no published version is skipped and flagged on Schedules.

## 8. Business rules

- **R1. Templates** are versioned: publishing an edit creates a new version; inspections keep the version they used, and their report shows those questions.
- **R2. Completing** an inspection needs every question answered or marked not applicable (where allowed), a photo on failed questions that require one, and the inspector's signature if the template asks for it. Completed inspections are read-only.
- **R3. Scoring and actions** follow section 6, the same way on screen, in reports and in exports.
- **R4. Actions.** Closing an action needs a note (up to 2,000 characters), and a photo for high-priority actions (up to 5 photos of up to 10 MB each). An open action is overdue from the day after due_on in the company time zone; on due_on it shows Due today. The assignee gets a reminder the day they fall due and the site manager the day after: the due-today reminder goes on the first job run of the due date and the overdue one on the first run after it, once per action, and closed actions get none. A reminder to an inactive person is not sent.
- **R5. Schedules** follow section 7, run by a job every hour that is safe to run twice. In development the automatic timer is off, so moving the clock never runs the job by itself; Run job now runs it. In production the timer is on.
- **R6. Visibility.** Inspectors see sites they are assigned to; managers see their sites; admins see everything; photos are served only to people who can see the inspection.
- **R7. Repeat failures** are flagged as section 6 defines, on the inspection, the action and the reports (the inspection report and Sites). Each repeated question sends one email to each active admin.
- **R8. Sites and people.** A site can't be removed while it has open actions; deactivating a manager needs another manager for their sites first. A site's manager must be an active person with the manager role, and demoting one is refused the same way. Removing a site keeps its past inspections (shown as "Removed site"), pauses its schedules and takes it off everyone's site list.
- **R9. Reports** can be printed or saved as PDF from the browser, one per inspection, with score, failed answers first (high priority first, then in template order), photos and the signature.
- **R10. Events.** Every change writes an event; events are never edited or deleted. Each export download also writes an event with who exported what.

## 9. Screens

1. **Today** (home, from Phase 3; until then the Inspections list is the home page): inspections at my sites grouped as overdue from earlier days, due today (with an Overdue badge once past their due time), in progress, and coming up in the next 7 days; my open actions (open actions assigned to me); and Start inspection.
2. **Inspection** (phone first): sections one at a time, big answer buttons, notes and photos per question, a running count of failed answers, and Complete.
3. **Inspection report**: score, failed answers first with photos and their actions, then everything else, and the signature.
4. **Actions**: grouped overdue, then open, then done, each sorted by site and due date, with close (note and photo).
5. **Sites** (one screen, a row and a card per site): the latest score per template (a daily checklist and an audit are never averaged together); a trend for the current month and the five before, each month showing the average score of inspections completed that month and how many were completed and missed; open actions, including overdue ones with the overdue count beside them; and repeat failures over the same 6 months, grouped by question, with whether each is still failing.
6. **Templates** (editor with versions), **Schedules**, **People**, **Settings**, **Outbox**: all admin only. The Outbox lists emails newest first by number.

## 10. Notifications

| Trigger | Recipient | Subject |
|---|---|---|
| Action created | Assignee | "New action at Riverside: Fire exit clear (due Oct 7)" |
| Action due today | Assignee | "Due today: Stockroom tidy at Riverside" |
| Action overdue | Site manager | "Overdue: Stockroom tidy at Riverside (due Oct 13)" |
| Inspection missed | Site manager | "Missed: Daily opening checklist at Harbor, Oct 14" |
| Repeat failure | Admins | "Repeat failure at Riverside: Fire exit clear" |

Write every email to the outbox first, then send it. With no provider configured, set status logged. A failed email never blocks the action that caused it. Loading the seed data sends nothing: the outbox starts empty.

## 11. Time

All "now" reads go through one function that adds the development clock offset, so schedules, missed inspections and overdue actions can be tested by moving the clock. The set-clock field is in company time, the offset survives Reset to seed data, and sign-in sessions use real time, so moving the clock never signs anyone out.

## 12. Export

Admins and managers export inspections (number, template, version, site, inspector, due, completed, score, failed count, status) and actions (number, site, question, priority, assignee, due, status, done at, repeat) as CSV, filtered by site and date range.

- The range is From and To calendar dates in company time, both included (default: this month). An inspection is dated by its completion, otherwise its due date; an action by the day it was raised.
- An empty site filter means all the person's sites; a manager naming another site is refused.
- Files are UTF-8 with a header row (even when empty), RFC 4180 quoting and dates in company time. A cell starting with =, +, - or @ gets a leading apostrophe. Score and failed count are blank unless the inspection is completed.

## 13. Edge cases

- An inspector loses the connection mid-inspection: answers already saved stay; the screen says what wasn't saved.
- The same question fails twice in one inspection (in two sections that use the same question text): two actions, one per answer.
- A template's weight changes: past inspections keep their scores; new ones use the new version.
- An action's site manager changes: open actions are reassigned to the new manager.
- A daily schedule falls on a day the site is closed: the manager can mark that inspection "site closed", which counts as neither completed nor missed. The site's manager or an admin can set it on a due or missed scheduled inspection.

## 14. Seed data

Company "Northline Retail", three stores; time zone America/New_York. Dates are relative to today; the examples assume today is Thursday, October 15, 2026.

People (emails firstname@northline.example): Dana Ruiz (admin, operations lead), Luis Ortega (manager, Riverside), Amy Chen (manager, Harbor and Hilltop), Sam Patel (inspector, Riverside and Harbor).

Sites: Riverside (120 River Road), Harbor (8 Harbor Street), Hilltop (455 Hilltop Avenue).

Templates:
- "Monthly store audit" (version 3): Front of store (8 yes/no: Entrance clean and unobstructed, Window displays up to date, Price labels correct, Shelves fully stocked, Promotional signage current, Floors clean, Checkout area tidy, Staff in uniform), Stockroom (5 yes/no: Stock rotated (first in, first out), Deliveries checked in, No stock stored on the floor, Damaged goods labelled, Pallet truck parked safely; and "Stockroom tidy" as a rating), Safety (6 yes/no: "Fire exit clear", high priority, photo required on fail; Fire extinguishers in date, First aid kit stocked, Emergency lighting working, Wet floor signs available, Accident book up to date); 20 scorable questions of weight 1, plus a Sign-off section with the signature. Versions 1 and 2 are archived history: version 2 added the signature, and version 3 made Fire exit clear high priority with a photo required on fail.
- "Daily opening checklist" (version 1): Lights and signage on (yes/no), Fridge temperature (number, °C, 0 to 5, high priority), Floor clear and dry (yes/no), Cash float counted (yes/no).

Schedules: Daily opening checklist at each store every day, due 09:00, assigned to Sam at Riverside and Harbor and to Amy at Hilltop; Monthly store audit at each store on the 6th, due 17:00, assigned to the site manager.

History: I-0042 Monthly store audit at Riverside on Oct 6 by Luis, scored 89% as in section 6 (Window displays up to date and Pallet truck parked safely not applicable), with A-0031 done and A-0032 open; Harbor's and Hilltop's October audits scored 95% (Shelves fully stocked failed; its action A-0030 was done on Oct 8) and 100%. Daily checklists were completed every day except Harbor on Oct 14, which is missed. Number the history so the checks' numbers hold: the daily checklists start 22 days before today, which makes the October audits I-0040 (Harbor), I-0041 (Hilltop) and I-0042 (Riverside), and A-0030 is the first seeded action. Seeded actions are not repeat failures.

The checks quote fixed dates (Oct 14, 21:01 on Oct 15, Nov 3). To run them, set the development clock to Thursday, October 15, 2026, 10:00 company time before Reset to seed data.

## 15. Build plan

Send these prompts one at a time after pasting this file. Each phase ends with checks you can run by clicking through the app. Start each phase's checks from a fresh load of the seed (the reset button); checks within a phase run in order on the same data.

### Phase 1: Foundation, templates and inspections

```
Using the Inspections blueprint above, build Phase 1 only.

1. Set up the data model from section 5 exactly, with a real database and private photo storage.
2. Add sign-in with the platform's built-in auth or Google sign-in limited to our company email domain. A signed-in email must match an active Person; anyone else sees "Ask an admin to add you."
3. Build Templates with versions (R1), Sites, People, Settings, the Inspection screen and the Inspection report (section 9, screens 2, 3 and 6), with R2, R3 and R6 on the server. Until Phase 3 builds Today, the Inspections list is the home page. Actions are created from Phase 2 on; until then the report shows the seeded actions.
4. Load the seed data from section 14, with dates relative to today.
5. Add a "sign in as" switcher, a "move the clock forward" control and a "reset to seed data" button, all visible only in development.

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] I-0042's report shows 89% with Fire exit clear and Stockroom tidy listed first as failed.
- [ ] Signed in as Sam, completing a Monthly store audit at Harbor with Fire exit clear answered No and no photo is refused; with a photo it completes, and the score excludes questions marked not applicable.
- [ ] Publishing a change to "Monthly store audit" creates version 4, and I-0042 still shows version 3's questions.
- [ ] Signed in as Sam, Hilltop's inspections are not visible, and a direct request for one is refused.

### Phase 2: Actions

```
Using the Inspections blueprint above, build Phase 2 only.

1. Create actions from failed answers (section 6) and build Actions (section 9, screen 4) with R4 and R7.
2. Write the action-created and repeat-failure emails (section 10) to the outbox, and build the Outbox screen. The due-today, overdue and missed emails come with the hourly job in Phase 3.

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] Sam completes today's Daily opening checklist at Harbor with Fridge temperature 9: a high-priority action "Fridge temperature" is created for Amy, due tomorrow, and she is emailed.
- [ ] A-0032 shows as overdue, and closing it without a note is refused; closing the new Fridge temperature action (high priority) without a photo is refused.
- [ ] Completing another Monthly store audit at Riverside with Fire exit clear answered No marks it as a repeat failure and emails Dana.
- [ ] Signed in as Luis, he can close Riverside's actions but not Harbor's, including by a direct request.

### Phase 3: Schedules and the Today screen

```
Using the Inspections blueprint above, build Phase 3 only.

1. Build Schedules and the hourly job (section 7, R5), and the Today screen (section 9, screen 1), with the missed, due-today and overdue emails.

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] Signed in as Sam, Today lists the Daily opening checklists due today at Riverside and Harbor, and not Hilltop's.
- [ ] Moving the clock to 21:01 with Harbor's checklist not done and running the job marks it missed and emails Amy; running it again sends nothing more.
- [ ] Moving the clock to Nov 3 and running the job creates the November Monthly store audits for all three stores, due Nov 6.

### Phase 4: Site reports and export

```
Using the Inspections blueprint above, build Phase 4 only.

1. Build Sites (section 9, screen 5) with score trends and repeat failures, and the CSV exports (section 12).

When you're done, list what you built and anything in the spec you had to interpret.
```

**Acceptance checks**
- [ ] Sites shows October's audit scores: Riverside 89%, Harbor 95%, Hilltop 100%, and Riverside's open action count.
- [ ] The actions export for October lists A-0031 and A-0032 with their status and priority, and the inspections export shows Harbor's Oct 14 checklist as missed.
- [ ] Signed in as Sam, the export is refused.

## 16. Variations

- Offline mode for sites without a signal.
- Inspections triggered by a QR code at each area of a site.
- Score targets per template, with an alert below target.
- Share an inspection report with a franchisee or landlord by link.
- Temperature sensors that fill in readings automatically.

## 17. Build notes from our test build

We built this blueprint by sending the four phase prompts above, in order, to an AI builder (Claude, working in Type, with a fresh session for each phase that saw only this spec and the code so far), then checked every acceptance item in a real browser. Each phase's checks started from Reset to seed data with the development clock at Thursday, October 15, 2026, and ran in order on the same data, as the build plan says. Where a check says something is refused, the person saw the reason on screen and a direct request got an error with nothing changed. Photos were uploaded as files, schedules were tested by moving the development clock and pressing Run job now, emails were read in the outbox, and both CSV files were downloaded and parsed.

**Result:** 14 of 14 acceptance checks passed in one final browser run on a fresh database, plus 101 automated tests. The item-by-item results are in [acceptance-results.json](/builds/inspections/acceptance-results.json).

**Gaps the build found, now fixed in this spec:**
1. Sign-in was "the platform's built-in auth or Google sign-in", which a build may have neither of, and no company domain was named. Section 3 now says to build Google sign-in limited to the company domain (northline.example in the seed) when there is no built-in auth.
2. Template versions had no stated storage, and nothing said whether a question keeps its identity across versions. Each version is now its own row keyed by template and version, and a question keeps its id across versions.
3. The seed starts "Monthly store audit" at version 3 without saying what versions 1 and 2 were. They are archived history: version 2 added the signature and version 3 made Fire exit clear high priority with a photo required.
4. The signature was both a question kind and a field on Inspection. It is now one signature question in a final Sign-off section, at most one per template, never not applicable and worth no points, stored in Inspection.signature.
5. R2's "marked not applicable (where allowed)" never said where. Every question kind except signature can be marked not applicable.
6. Photo and text questions never fail, but nothing said what answers them. A photo question needs at least one photo and a text question needs some text.
7. Scoring did not cover rounding halves, an inspection with every question not applicable, a weight of 0, or a number question with no range. Halves round up, an all-N/A inspection has no score (shown as —), a weight of 0 is allowed and a number question needs a min, a max or both.
8. "Failed answers first" didn't say in what order. They are listed high priority first, then in template order, so Fire exit clear comes before Stockroom tidy.
9. Section 6 creates actions when an inspection is completed, but the Phase 2 prompt builds them. Phase 1 now says actions start in Phase 2 and the report shows the seeded ones until then.
10. Section 4 lets inspectors see "their own inspections" while R6 lets them see "sites they are assigned to". Section 4 now says inspectors see the inspections they carried out or are assigned, at their sites, so Sam does not see Luis's I-0042.
11. Nothing said who may start a scheduled inspection or change answers. Its assignee or the site manager may start it and becomes its inspector, only that inspector or an admin changes answers, and managers can view an in-progress inspection without editing it.
12. Section 7 creates scheduled inspections days ahead, but nothing said which template version they use if a new one is published in between. An inspection uses the version published when it is started.
13. The checks name I-0042, A-0031 and A-0032, but the seed gave no numbering for its history. The daily checklists start 22 days before today, which makes the October audits I-0040 (Harbor), I-0041 (Hilltop) and I-0042 (Riverside), and the first seeded action A-0030.
14. Harbor's 95% needs one failed answer the seed didn't name, and I-0042's two not-applicable answers weren't named either. Harbor failed Shelves fully stocked (A-0030, done Oct 8), Hilltop passed everything, and I-0042 marked Window displays up to date and Pallet truck parked safely not applicable.
15. The monthly audit schedules had a day of the month but no due time. They are due at 17:00 on the 6th.
16. The seed named only 3 of the audit's 20 questions and gave no store addresses. Section 14 now lists every question and the three addresses.
17. Section 11 didn't say whether Reset clears the development clock, which time zone the set-clock field uses, or whether moving the clock expires sign-ins. The offset survives Reset, the field is in company time and sessions use real time.
18. R8 blocks removing a site with open actions but didn't say what removing one does otherwise. Its past inspections stay (shown as "Removed site"), its schedules are paused and it leaves everyone's site list.
19. R8 didn't say who may be a site manager or whether demoting one counts as deactivating them. A site manager is an active person with the manager role, and demoting one is refused like deactivating until the site has another manager.
20. Phase 1 needs Settings for the time zone, and Today (the home screen) only arrives in Phase 3. Phase 1 now builds Settings, and the Inspections list is the home page until Phase 3.
21. Nothing said what an empty database holds. It loads the seed data when the app starts, and a real deployment replaces the seed people in People.
22. Phase 2 asked for "the action ... emails" while the due-today and overdue reminders need Phase 3's hourly job, and Phase 3 named only "the missed and overdue emails". Phase 2 now writes the action-created and repeat-failure emails, and Phase 3 the missed, due-today and overdue ones.
23. "Due action_due_days later" didn't say later than what, or in which time zone. Days count from the completion date in the company time zone.
24. "Assigned to the site manager" didn't say when the manager is read. It is the site's manager when the inspection is completed.
25. "Past due_on" didn't say whether the due date itself is overdue. An open action is overdue from the day after due_on in company time; on due_on it shows Due today.
26. A repeat failure compares with "the previous completed inspection from the same template" without saying whether other versions, missed inspections or renamed questions count. Any version counts, missed and unfinished ones don't, and "the same question" is the same question id.
27. R7 flags repeat failures on actions, but Action had no field for it. Section 5 now says the flag is worked out from section 6's rule wherever it is shown, like Answer.failed, and seeded actions are not repeats.
28. The repeat-failure email went to "Admins" without saying how many emails one inspection sends. Each repeated question sends one email to each active admin.
29. Section 4 lets inspectors see actions assigned to them, and R4 reminds the assignee, but nothing said who may close one. Admins and the site's manager close and reassign actions; inspectors cannot.
30. Actions could be reassigned to anyone. They can go only to an active person who works at the site, and reassigning sends no email.
31. Screen 4's "open and overdue first, by site" had two possible orders. Actions are grouped overdue, then open, then done, and sorted by site and due date within each group.
32. Closing evidence had no limits. A close note is up to 2,000 characters, with up to 5 photos of up to 10 MB each.
33. The Notification outbox had no timestamp or number, so it could not be listed by time. It now has number (N-0001) and created_at.
34. Emails link to inspections and actions, but the app had no address to build links from. Links use the app's base URL setting.
35. Screen 6's "(admin)" could cover only the Outbox or every screen in that list. Templates, Schedules, People, Settings and the Outbox are all admin only.
36. R7 flags repeats "on the reports" without saying which. That means the inspection report and the Sites screen.
37. The seeded actions predate the app, so nothing said whether loading them sends email. Seeding sends nothing and the outbox starts empty.
38. "Weekly and monthly ones 3 days before" didn't say at what time. They are created at 00:00 company time three calendar days before the due date, so the Nov 6 audit appears on Nov 3.
39. Nothing said what the job does after a gap, such as an outage or a clock jumped forward weeks. It never back-fills: an inspection whose window passed while the job wasn't running is not created later and sends no missed email.
40. Section 7 made due inspections missed but didn't cover one that was started and not finished. A started scheduled inspection is missed at the same time and its answers are kept read-only; inspections started by hand are never missed.
41. "Not completed by its due time plus 12 hours" didn't say whether that minute counts. A 09:00 checklist is missed from 21:00:00.
42. Missed and overdue emails go to the site manager, who may be inactive. The inspection is still marked missed and the action still overdue, and no email is sent.
43. R4's reminders "the day they fall due" and "the day after" didn't say which job run sends them or what happens if the job misses that day. Due-today goes on the first run of the due date and overdue on the first run after it, once per action, and closed actions get none.
44. Screen 1 lists inspections "due today and overdue" without saying where past-due ones and ones coming up go. Today shows overdue from earlier days, due today (with an Overdue badge once past its time), in progress, and coming up in the next 7 days.
45. "My open actions" could mean actions at my sites or actions assigned to me. It means open actions assigned to me.
46. Nothing said who may run the hourly job or how a real scheduler calls it. Run job now is admin only, and a scheduler calls the same endpoint with a secret token.
47. A real hourly timer could fire between moving the development clock and pressing Run job now, changing what the checks see. The timer is off in development and on in production.
48. Schedules had "weekday or day_of_month" with no numbering, and nothing for months without a 31st or daylight-saving changes. Weekdays are 1 (Monday) to 7 (Sunday), day 29 to 31 falls on a shorter month's last day, and due times stay local across clock changes.
49. Schedule edits were not covered: deleting, pausing, a new assignee, an inactive assignee or a template with no published version. Schedules pause rather than delete, a new assignee takes over inspections not yet started, an inactive assignee leaves them unassigned, and a template with no published version is skipped and flagged.
50. Section 13's "site closed" had no status in the data model. Inspection.status now includes site_closed, which the site's manager or an admin sets on a due or missed scheduled inspection.
51. "Completing an inspection that was started from a schedule fulfils it" left open whether a hand-started inspection of the same template that day also does. Only the scheduled inspection itself fulfils it.
52. "Run job now" had nothing to show afterwards. Each run writes an event with what it created, marked missed and emailed, and shows that summary.
53. Screen 5's "latest scores" didn't say whether daily checklists and audits are combined. Sites shows the latest score per template; they are never averaged together.
54. "Trend over 6 months" had no definition. It is the current month and the five before, each showing the average score of inspections completed that month and how many were completed and missed.
55. Repeat failures on Sites had no time window or grouping. They cover the same 6 months, grouped by question, with whether it is still failing.
56. Screen 5 didn't say who sees Sites or whose data its figures use. Everyone sees their own sites, and the figures use only the inspections and actions that person can see.
57. "Open actions" on Sites didn't say whether overdue ones count. They do, with the overdue count shown beside them.
58. The export's date range didn't say which date places an inspection or action in it. Dates are calendar days in company time, both ends included; an inspection is dated by completion, else due date, and an action by the day it was raised.
59. A check expects the inspections export to show a checklist "as missed", but section 12's columns had no status. The inspections export now has a status column.
60. The export's site filter didn't cover an empty choice or a manager naming another site. Empty means all the person's sites, and another site is refused.
61. Section 12 lets admins and managers export while section 4 lists export only for admins. Both export; managers only for their sites.
62. The CSV files had no format. They are UTF-8 with a header row, RFC 4180 quoting and dates in company time, a cell starting with =, +, - or @ gets a leading apostrophe, and score is blank unless completed.
63. R10's "every change writes an event" didn't say whether exports count. Each download writes an event with who exported what.
64. Screen 5 didn't say whether each site has its own page. It is one screen with a row and a card per site.
65. The checks quote fixed dates (Oct 14, 21:01 on Oct 15, Nov 3) while the seed is relative to today. To run them, set the development clock to Thursday, October 15, 2026, 10:00 before Reset to seed data.

**What we did not test:**
- Production sign-in: everyone used the development "sign in as" switcher; Google sign-in limited to the company domain was built but never tried with real credentials.
- Real email delivery: every email was logged in the outbox; no email provider was configured.
- A real scheduler: the hourly job ran only from Run job now after moving the development clock; its automatic timer, which is off in development, never ran.
- Hosting: the checks ran on localhost with SQLite and photos on local disk.
- Phone cameras and a lost connection: photos were uploaded as files in Chromium, and the "not saved" message was checked by the builder, not by an acceptance check.
- Template editing beyond renaming one question, "site closed", reassigning actions and editing schedules: covered by unit tests only, with no acceptance check.
- Phones beyond one 390-pixel Chromium viewport; no physical phone was used.
