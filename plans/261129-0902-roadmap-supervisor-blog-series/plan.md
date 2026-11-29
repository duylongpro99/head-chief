---
title: "Blog series: building roadmap-supervisor"
description: "Nine Vietnamese blueprint posts on cris_blog that walk the roadmap-supervisor skill from its first commit to today, one problem and its fix per post."
status: pending
priority: P2
effort: 6h
tags: [blog, cris-blog, roadmap-supervisor, docs]
created: 2026-11-29
---

# Blog series: building roadmap-supervisor

## Overview

Write a series on cris_blog that shows how the roadmap-supervisor skill took shape and
improved. Each post names one real problem the skill hit, what we learned, and how it was
fixed, in timeline order from 2026-11-17 to 2026-11-29. Posts go out through the cris-blog
MCP (`create_post`), one PR per post on `agent/post/<slug>`; nothing is live until the blog
owner merges.

## Decisions (from the user, 2026-11-29)

| Topic | Decision |
|---|---|
| Split | 9 posts by problem (table below) |
| Privacy | Hide other repo names but keep concrete, real examples; keep the leaked-secret incident without naming the system, DB type or value |
| `date` | Event date of the work the post covers |
| Cadence | Open all 9 PRs in one pass (part 1 carries `newSeries`) |

## Post map

| Part | Date | Problem → fix | Sources |
|---|---|---|---|
| 1 | 2026-11-17 | One person coordinating many worker sessions by hand → the first skill (SKILL.md, brief template, role-skill map) | `b99b7da` |
| 2 | 2026-11-17 | Operator questions lost to scroll, compaction, cancelled dialogs → pending-decisions ledger + no-model watcher; live trial disproved "a report closes the dialog" | PR #4, plan 261117, journals 11-17 |
| 3 | 2026-11-17 | Watcher bugs: wake loop, swallowed answers, stale pid, orphan watcher → guards + owner-gone exit (tests 7 → 11) | `d119d6d`, PR #5 |
| 4 | 2026-11-20 | Operator sees `⏳N` but not where the ledger is → clickable desktop notification | PR #6, #7 |
| 5 | 2026-11-22 | Ledger grows, scattered per project, numbers reused → `answers`, archive, CAS writes, shared `~/supervisor`, non-git projects (tests 30 → 36) | PR #8, #9, #10, plan 261122, journals 11-22 |
| 6 | 2026-11-24 | A Gotchas list does not stop repeat mistakes → acceptance gate in a script, model tier per task, eval scenarios, lessons register | PR #14 |
| 7 | 2026-11-27 | Workers stall on the same permission prompts → prompt log hook, suggested allow rules, shared rules across repos/worktrees | PR #15, #17 |
| 8 | 2026-11-28 | Operator steps pushed out of view; a session printed a live password → operator-actions ledger, secret-scan gate | PR #16 |
| 9 | 2026-11-29 | Skill audit: improvised path probes, wrong session folder, duplicated procedures, eval checks that never fail → preflight, single owner per procedure | PR #18, #19, plan 261129-1442, audit report, journals 11-29 |

## Phases

| # | Phase | Status |
|---|-------|--------|
| 1 | [Source pack and anonymization map](./phase-01-start.md) | Done |
| 2 | [Series and part 1](./phase-02-series-and-part-1.md) | Done |
| 3 | [Parts 2 to 9](./phase-03-parts-2-to-9.md) | In progress (blocked until PR #16 merges) |
| 4 | [Verify PRs and track](./phase-04-verify-and-track.md) | Pending |

## Success Criteria

- [ ] 9 open PRs on cris_blog: one creates series `roadmap-supervisor` (prefix `RS`, total 9) with part 1, the others add parts 2–9.
- [ ] Every post passes `create_post` validation and the writing guide's self-check (one "Đọc nhanh" callout, a figure or table for each `##` with a process, comparison or ≥3 numbers, ≤1 Playground, ≤2 SelfCheck).
- [ ] Every number and claim traces to a commit, PR body, plan, journal or test count in this repo.
- [ ] No other repo name, personal email, absolute home path, or secret value appears in any post.
- [ ] Parts read in date order, and each one ends by naming the problem the next part solves.

## Non-goals

- No changes to the skill or to cris_blog code (no new Playground model).
- No merging; the blog owner merges.
- No English version.

<!-- slug: roadmap-supervisor-blog-series -->
