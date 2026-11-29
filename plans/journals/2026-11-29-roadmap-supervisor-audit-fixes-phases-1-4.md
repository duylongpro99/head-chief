---
title: "roadmap-supervisor audit fixes, phases 1-4"
date: 2026-11-29
summary: "Sessions open from the preflighted folder, one Finish list, Start questions via the ledger, two new eval scenarios; review caught two eval checks that could never fail."
---

# roadmap-supervisor audit fixes, phases 1-4

## What happened
Implemented phases 1-4 of `plans/261129-1442-roadmap-supervisor-audit-fixes` in a worktree (`fix/roadmap-supervisor-audit-fixes`), because supervisors in reels and os-widget load the skill from the main checkout. `main` already held the preflight fix (#18), so the worktree branched from `main`.

- e6fd290: `preflight` prints `Session directory:`; sessions start with `(cd <session dir> && create-session.sh ...)`; "Dispatch did not start" stops and reopens on `Unknown command: /<skill>` and reads the pane without blank lines. Herdr's fixed 5 s stall window confirmed from `herdr agent prompt --help`.
- 31de673: `monitoring-and-operator-gate.md` (390 lines) split into `monitoring-loop.md` and `operator-gate.md`; one Finish list with the permission step before `close`; SKILL.md 16,741 -> ~13,900 bytes.
- 6ced6a7: Start is 19 steps; no operator decision is asked before `pending-watch.sh init`.
- ec4a22b: `dispatch-unknown-command` and `start-asks-before-ledger` scenarios; `run.sh` gains PROMPT and a preflight-findable managed-session stub.
- 968e81f: review fixes.

## What the review caught
Two new eval checks could never fail: a grader ran `decisions` in a child shell where `$D` was unset, and the dispatch fixture ran claude from the same folder as the session dir, so a missing `cd` was invisible. Both now proven to fail on a wrong result. Lesson: for every eval check, grade a hand-made wrong outcome before trusting `--dry` FAIL alone.

## Decisions
- Lesson rows numbered L8-L10 (plan said L5-L7; those IDs were taken).
- Lint findings in `permission-suggestions.md` reworded, not exempted.

## Next steps
- Fast-forward the main checkout only when no `pending-watch.sh watch` runs, or with operator approval.
- Run `run.sh all --model opus --model sonnet` when the operator chooses to spend on evals.
- Phase 5 stays blocked on measurements from a long supervision.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
