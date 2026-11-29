---
title: "Phase 3: Parts 2 to 9"
status: in-progress
---

# Phase 3: Parts 2 to 9

## Overview

Write parts 2–9 and open one PR each, right after part 1 (the user chose to open all PRs in one pass).

## Context Links

- Post map in [plan.md](./plan.md); facts in `research/source-pack.md`
- `mcp__cris-blog__writing_guide`

## Requirements

Every part uses the same skeleton so readers see the pattern of how the skill improves:

1. `<Callout label="Đọc nhanh">`: problem, fix, one number.
2. `## Vấn đề`: what the operator saw, with one real anonymized example.
3. `## Vì sao`: root cause; a wrong assumption when there was one (part 2: the dialog; part 9: checks that could never fail).
4. `## Cách giải quyết`: the change, with a short command or file excerpt.
5. `## Kiểm chứng`: tests, live trial or review findings, with numbers.
6. `## Bài học` and one line pointing to the next part (part 9 points to what is still open: phase 5 of the audit plan, the cost of running evals).

Per-part figures (choose by content, per the guide):

| Part | Figure |
|---|---|
| 2 | `<Stepper>` of the ledger lifecycle (add → watch badge → answer by dialog/chat/file → record); `<SelfCheck>` "Báo cáo của worker có đóng dialog đang mở không?" |
| 3 | Table of 4 bugs → symptom → fix; tests 7 → 11 |
| 4 | Table of Herdr vs terminal-notifier notification capabilities |
| 5 | `<Stepper>` of a CAS write (snapshot → build → compare → write or exit 3); table of review data-loss paths; tests 30 → 35 → 36 |
| 6 | `<Stepper>` of `supervisor-check.sh` setup → accept → confirm; table "Gotchas line → where it lives now" |
| 7 | `<Stepper>` prompt → log → suggest (≥3 repeats) → ledger item → apply → hook allows; `<SelfCheck>` on why a compound command still gets the dialog |
| 8 | `<ScenarioTabs>` of before/after for an operator step and for a printed secret |
| 9 | Table of audit findings → fix; SKILL.md bytes 16,741 → ~13,900 |

Frontmatter per part: `kind: blueprint`, `series: roadmap-supervisor`, `partNo` 2–9, `date` from the post map, `title` equal to its `upcoming` entry, `description` ≤240 chars, shared `tags` plus one topical tag.

## Implementation Steps

1. For each part in order 2 → 9: draft `drafts/rs-0N.mdx` from the source pack.
2. Run the self-check list and the privacy grep on each draft.
3. Call `create_post` for each part. On `issues`, fix and retry. If a part is refused because series `roadmap-supervisor` is not on `main` yet, stop opening PRs, record the refused parts in `drafts/prs.md`, and tell the user they open after part 1 merges.
4. Record each PR URL in `drafts/prs.md`.

## Todo

- [x] Drafts 2–9
- [x] Self-check and privacy grep on each
- [ ] `create_post` for each, PR URLs recorded (refusal recorded 2026-11-29: series not on `main` until PR #16 merges; see `drafts/prs.md`)

## Success Criteria

8 PRs open, or every refusal recorded with its exact `issues` text and a resume step.

## Risk Assessment

- The series check may need the series on `main`. The writing guide only says a `partNo` listed in `upcoming` may be written, so this is likely fine; step 3 covers the refusal without hiding it.
- Repeating the same skeleton can read mechanically. Mitigation: open each part from the operator's concrete moment, not a template sentence.
