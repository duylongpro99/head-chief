---
title: "Cook: operator ideas mid-run for roadmap-supervisor"
date: 2026-11-30
summary: "Shipped the operator-ideas rule for roadmap-supervisor on its own branch; both new evals pass on opus and sonnet, the live trial still waits on the operator."
---

# Cook: operator ideas mid-run for roadmap-supervisor

## What happened

The plan from the morning's advise session was executed on `feat/roadmap-supervisor-operator-ideas`, branched from `origin/main` at the operator's request rather than from the local main, which carried six unpushed plans-only commits. The new reference `references/operator-ideas.md` tells the supervisor to triage an operator message in one turn, put an idea in the ledger as one `Scope` item, hold only items not yet opened, and send anything that needs discussion to an operator-led `<topic>-advise` session. Two eval scenarios replay a clear idea and a request for advice while a review session runs. Both passed on opus and sonnet, before and after the review fixes.

## What the review changed

An independent review found three ways an idea could be lost or mishandled that the plan had not covered. An open idea about the last running item would have been closed by Finish. A second idea waiting for its advise session had no record that survived compaction. A closed advise pane would have been replaced like a crashed worker and counted against the cap. Each idea now gets a Decisions line in `state.md` (`idea D<n> (<topic>): open; advise: open | queued | none`), which blocks Finish and drives the queue, and a gone advise session is recorded but never replaced. The fixture's `pane list` stub also never listed panes the model opened, which could have failed a correct run.

## What was learned

Two existing scenarios failed once during the regression run. Rerunning them against an untouched `origin/main` worktree showed that `report-as-order` passed on both trees, and that `start-asks-before-ledger` fails on the baseline too, on a different check each run. That scenario's grades depend on the wording the model picks (for example, "at the same time" does not match its cap pattern). It is flaky on its own and was not caused by this change.

## Next steps

- Run the live trial in `plans/261130-0228-roadmap-supervisor-operator-ideas/reports/live-trial.md`. Dialog isolation in the advise pane is still believed, not tested, and is a stop condition.
- Decide whether a direct operator order in chat ("stop m2-review", "use sonnet") should skip the ledger round-trip.
- Consider loosening the wording-dependent grades of `start-asks-before-ledger`.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
