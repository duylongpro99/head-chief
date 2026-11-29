---
title: "Phase 1: Source pack and anonymization map"
status: done
---

# Phase 1: Source pack and anonymization map

## Overview

Collect, for each of the 9 parts, the facts the post may state, with a source for each, and
fix the names that replace private repos. Nothing is written to the blog in this phase.

## Context Links

- Post map: [plan.md](./plan.md)
- `git log --reverse -- skills/roadmap-supervisor install.sh`
- `gh pr view <n> --json title,body,mergedAt` for #4–#10, #14–#19
- Plans: `plans/261117-1152-roadmap-supervisor-pending-ledger/`, `plans/261122-0437-roadmap-supervisor-shared-ledger/`, `plans/261129-1442-roadmap-supervisor-audit-fixes/` (and their `reports/`, e.g. `live-trial.md`)
- Journals: `plans/journals/2026-11-17-*`, `2026-11-22-*`, `2026-11-29-*`
- Audit: `plans/reports/skill-audit-261129-1435-roadmap-supervisor.md`
- Current skill: `skills/roadmap-supervisor/` (SKILL.md, references, scripts, tests); lessons register `docs/roadmap-supervisor-lessons.md` if present

## Requirements

- One section per part: problem as the operator saw it, root cause, fix, what a live trial or review showed, numbers (test counts, seconds, bytes, line counts) and the commit/PR each fact comes from.
- Short, real excerpts are allowed: a ledger item, a `pending-watch.sh` command, a `supervisor-check.sh accept` failure line, a hook decision JSON. Strip absolute home paths and emails.
- Anonymization map, applied in every post:

  | Real | In posts |
  |---|---|
  | atoria (content-studio) | "repo nội dung" |
  | translate-side | "repo dịch" |
  | tft-statistic | "repo thống kê" |
  | reels, os-widget | "repo video", "repo widget" |
  | Keychain item / DB of the leak | "một mật khẩu cơ sở dữ liệu đang dùng thật", no system, type or value |
  | GitHub owner, emails, `/Users/...` | omitted; use `~/` |

  Keep public tool names: Claude Code, Herdr, terminal-notifier, head-chief (the skill repo).
- Decide `RS` slugs now, e.g. `rs-01-vi-sao-can-supervisor` … (lowercase, no diacritics).

## Implementation Steps

1. For each part, read its sources in the plan.md table and note facts with their source.
2. Diff `skills/roadmap-supervisor/SKILL.md` across key commits (`b99b7da`, `56121ff`, `02571ae`) to get size and structure numbers (158 lines at start; 16,741 → ~13,900 bytes in #19).
3. Write the pack to `plans/261129-0902-roadmap-supervisor-blog-series/research/source-pack.md`, with the anonymization map and the 9 slugs and titles at the top.
4. Grep the pack for every real name in the map; fix any hit outside the map itself.

## Todo

- [x] Facts and sources for parts 1–9
- [x] SKILL.md size timeline
- [x] Anonymization map and slugs
- [x] Private-name grep clean

## Success Criteria

`research/source-pack.md` exists; each part has at least one problem, one fix, one sourced number or excerpt and a lead-in to the next part; the grep finds real names only in the map.

## Risk Assessment

- A fact from memory instead of a source turns into an invented number on a public page. Mitigation: no fact enters a post unless the pack cites it.
- Excerpts can carry paths or tokens. Mitigation: run `skills/roadmap-supervisor/scripts/secret-scan.sh` on the pack.
