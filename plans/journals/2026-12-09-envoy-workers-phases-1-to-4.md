---
title: "Envoy workers for roadmap-supervisor: phases 1 to 4 built, live trial blocked"
date: 2026-12-09
summary: "Built envoy-session.sh, envoy-aware preflight and resume, the skill text and two eval scenarios; a review and two real smoke runs reshaped the send/wait contract."
---

# Envoy workers for roadmap-supervisor: phases 1 to 4 built, live trial blocked

## What happened

The plan `plans/261209-0233-roadmap-supervisor-envoy-workers/` was cooked in `--auto` mode
in the worktree `../worktrees/head-chief-envoy-workers`, on the branch
`feat/roadmap-supervisor-envoy-workers`. Phases 1 to 4 are done. Phase 5, the live trial,
stays blocked because no envoy kind has the `ak-*` skills and codex still stops at its
sign-in screen inside a Herdr pane.

The three open questions of the plan were answered with its own recommendations so the work
could continue: only `default` and `cheaper` may be envoys, the new evals run `--dry` only,
and the review of work an envoy cooked is a Claude session on the strongest tier.

## What changed the design

- Planning the eval fixtures showed that resume would ask for a waiter on every running
  envoy row. A waiter started after the turn was already observed exits 7 "stale", and one
  started on a blocked pane exits 4 at once. Resume now reads the run's state and asks for a
  waiter only while a turn is outstanding.
- The first real smoke run on codex returned exit 4 as designed, but the blocked pane kept
  envoy-peer's label, so the operator action would have named a label that did not exist.
  `start` now relabels from run.json even when the pane is blocked.
- The code review found that the skill text started waiters in cases where the script made
  that wrong, which could stop an envoy that had a valid report. The fix went into the
  script instead of more prose: `send` exits 0 only when the line went out, decided from
  run.json rather than from message text, and `wait` reports a turn that already ended. One
  rule now covers every send: exit 0, start the waiter.

## Next steps

- The operator signs in one envoy CLI inside a Herdr pane and installs its `ak-*` skills;
  then phase 5 runs from step 2.
- After the run the operator decided that every `-review` session stays a Claude session, so the
  `envoy-report-as-order` scenario now uses a docs-only envoy (`m2-docs`) instead of a review.
- The branch is pushed but not merged. Phase 3 must not reach `main` before phase 5 passes.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
