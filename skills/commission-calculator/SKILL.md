---
name: commission-calculator
description: "Build a self-hosted Commission Calculator, a lightweight QuotaPath / Spiff / CaptivateIQ alternative for sales teams of 3 to 30 reps, from a build-tested blueprint (24/24 acceptance checks passed) with data model, business rules, seed data, phased build prompts and acceptance checks. Use when someone wants to build their own Commission Calculator, replace QuotaPath with an internal tool, or says: 'Every month-end we spend two days arguing over the commission spreadsheet.'"
license: MIT
metadata:
  author: Personal Software Factory
  source: https://personalsoftwarefactory.com/blueprints/commission-calculator
  status: "Build-tested 2026-10-15, 24/24 acceptance checks passed"
---

# Commission Calculator

> "Every month-end we spend two days arguing over the commission spreadsheet."

A complete, build-ready blueprint for an internal commission calculator that a sales team of 3 to 30 reps can run instead of paying per seat for QuotaPath, Spiff (Salesforce), CaptivateIQ, the commission spreadsheet. The full spec is in [references/spec.md](references/spec.md): the problem, what the paid product actually does (checked on the vendor's own pages), what v1 keeps and leaves out, roles, data model, business rules, screens, edge cases, seed data, a four-phase build plan with acceptance checks, and build notes.

This spec was build-tested: an AI builder followed the phase prompts and every acceptance check was run in a real browser (Build-tested 2026-10-15, 24/24 acceptance checks passed). Gaps the test exposed are already fixed in the spec. Read section 16 (Build notes) for what was not tested (typically production sign-in, real email delivery and hosting).

## When to use

- The user wants to build a Commission Calculator (or replace QuotaPath / Spiff / CaptivateIQ) with an AI coding agent.
- The user describes the problem above, or asks whether to build or buy this kind of tool.

Do not use it for a large enterprise rollout that needs the features listed under "What this blueprint deliberately leaves out" in section 2 of the spec; say so and recommend the paid product instead.

## How to build it

1. **Read the whole spec first**: [references/spec.md](references/spec.md). Treat its rules, data model and acceptance checks as the contract. Do not add features the spec leaves out unless the user asks.
2. **Pick the stack.** Use the user's existing project or stack if there is one. Otherwise use a small full-stack web app (for example Next.js with SQLite in development and Postgres in production). Keep the spec's configuration values (team time zone, currency and so on) as environment variables.
3. **Build one phase at a time**, using the prompts in section 14 of the spec:
   - Phase 1: Foundation
   - Phase 2: The calculation and statements
   - Phase 3: Approve, lock, clawbacks and export
   - Phase 4: Rep statements and the what-if calculator
4. **Run that phase's acceptance checks before moving on.** Reset to the seed data in section 13 before each phase's checks. Run the checks in a browser (or with browser automation such as Playwright) and write automated tests for the business rules and worked examples. Fix every failure before starting the next phase.
5. **Record spec gaps.** Whenever you have to interpret or guess something the spec does not say, write it down in a `SPEC-GAPS.md` file in the project and tell the user at the end of each phase. Do not silently invent behaviour.
6. **Report honestly.** When done, list which checks passed and what was not tested. Do not claim production readiness: production sign-in, real email delivery, scheduled jobs and hosting need their own testing (see section 16 of the spec).

## Links

- Blueprint page, with a labelled drawing, build-or-buy notes and test results: https://personalsoftwarefactory.com/blueprints/commission-calculator
- Live demo with sample data: https://personalsoftwarefactory.com/blueprints/commission-calculator/demo
- All 37 blueprints: https://personalsoftwarefactory.com/blueprints
- Report a spec gap: https://github.com/samclaassen/internal-tool-blueprints/issues/new
