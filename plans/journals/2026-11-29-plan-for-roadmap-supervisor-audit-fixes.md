---
title: Plan for roadmap-supervisor audit fixes
date: 2026-11-29
summary: Turned the 2026-11-29 skill audit into a 5-phase fix plan
---

# Plan for roadmap-supervisor audit fixes

## What happened
Turned `plans/reports/skill-audit-261129-1435-roadmap-supervisor.md` into
`plans/261129-1442-roadmap-supervisor-audit-fixes/` (5 phases, about 9.5h of work plus one blocked phase).

## Decision
- Child sessions open in the preflighted directory: preflight prints the session directory, and session creation runs `(cd <dir> && create-session.sh ...)`. This removes the `Unknown command: /ak-cook` failure at its source.
- One numbered Finish list, kept in the reference and including the permission step. The 390-line reference is split into `monitoring-loop.md` and `operator-gate.md`, and SKILL.md drops below 15 500 bytes.
- Operator choices: ask through the ledger first at Start, then the dialog; keep the fixed Vietnamese text (single user); write the eval scenarios but run only `--dry`.
- Cutting state.md read cost waits on measurements from another long supervision.

## Next steps
Run `/ak:cook` on the plan in a worktree based on `fix/roadmap-supervisor-preflight`. Three repos link the skill into the primary checkout, so that checkout must not switch branches.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
