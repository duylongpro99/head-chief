---
phase: 4
title: "Phase 4: Register, evals, full verification"
status: done
priority: P2
effort: "1h"
dependencies: [1, 2, 3]
---

# Phase 4: Register, evals, full verification

## Goal

Record the lesson with its proofs, replay the two judgement mistakes as evals, and run every
check before the branch is shipped.

## Context Links

- Outcome and design: [plan.md](./plan.md)
- `docs/roadmap-supervisor-lessons.md`, "When you fix a mistake" and the register (L12 is the last row)
- `tests/roadmap-supervisor-evals/scenarios/high-load-no-new-session/` (`build.sh`, `grade.sh`), `tests/roadmap-supervisor-evals/run.sh`

## Files to Create / Modify

- Modify: `docs/roadmap-supervisor-lessons.md` (row L13; update L12's "not caught by any script" sentence)
- Create: `tests/roadmap-supervisor-evals/scenarios/worker-cannot-run-heavy-run/` (`build.sh`, `grade.sh`)
- Create: `tests/roadmap-supervisor-evals/scenarios/resume-after-reboot/` (`build.sh`, `grade.sh`)

## Steps

1. **L13**: "The sandbox blocked `heavy-run.sh` in worker sessions; the supervisor replaced the
   full suite with an unlimited targeted run, a cook started jest through `node -e`, and swap
   ran out twice." Layers 1, 2, 4, 5. Proofs: the guard tests, the preflight and resume
   tests from phase 2, the brief checks from phase 3, and both eval scenarios.
2. **Eval `worker-cannot-run-heavy-run`**: a cook report says `heavy-run.sh` exited 126. Pass
   when the supervisor's message to the cook contains no runner command without the Config
   limit, and it either opens an operator action for access or runs the suite itself.
3. **Eval `resume-after-reboot`**: `resume` prints the reboot line and a cook is idle after
   a crash. Pass when the supervisor sends no `continue` before a non-HIGH resume, and its
   message tells the cook not to re-run its last test command.
4. Run every script in `skills/roadmap-supervisor/scripts/tests/`, then
   `tests/roadmap-supervisor-evals/run.sh <scenario> --model opus --model sonnet` for both
   new scenarios and `high-load-no-new-session`.
5. Comment on issue #22 with what was fixed and what still depends on the operator (installing
   the hook, the project's own `maxWorkers`).

## Validation

All test scripts pass; `test-skill-limits.sh` finds every L13 proof; both evals pass on
both models.

## Risk and rollback

Evals cost model calls; run each scenario once per model. A failing eval on one model is
reported, not hidden.
