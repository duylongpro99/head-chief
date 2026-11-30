---
phase: 3
title: "Phase 3: README and live trial"
status: in-progress
priority: P2
effort: "1h"
dependencies: [2]
---

# Phase 3: README and live trial

## Goal

Tell operators how to raise an idea during a supervision, and confirm in one real run the
three things no headless eval can show.

## Context Links

- `README.md`, the roadmap-supervisor paragraphs (around "Ask a session to "supervise the roadmap"" and the ledger paragraph after it)
- `skills/roadmap-supervisor/references/operator-ideas.md` (from phase 1)
- `.claude/rules/documentation-management.md`: read the README section before editing, and check each claim against the reference afterwards

## Files to Create / Modify

- Modify: `README.md`
- Create: `plans/261130-0228-roadmap-supervisor-operator-ideas/reports/live-trial.md`

## Tasks & Steps

### 1. README

After the ledger paragraph, add a short paragraph: during a supervision you can type an idea
or ask for advice in the supervisor's chat. It saves the idea, tells you which items it
touches, and adds a `D<n>` for it; sessions already running continue, and only items not yet
started wait. For an idea that needs discussion it opens a `<topic>-advise` session, and you
talk to that session in its own pane. Nothing changes until you answer the `D<n>`. Link to
the reference instead of repeating its steps.

### 2. Live trial (needs Herdr and the operator)

A cook session cannot do this part alone: the operator has to type in two panes. Run it in
the next real supervision, or in a throwaway one on a small plan, with at least one worker
session running.

1. In the supervisor's chat, type an idea that needs discussion.
2. Check, and write each result with the evidence to `reports/live-trial.md`:
   - **Dialog isolation.** While a dialog is open in the advise pane, send or wait for a
     worker report: the supervisor still wakes and handles it. This was believed, not tested.
   - **Advise session state.** What `herdr agent get <pane>` reports while the advise session
     waits for the operator (`blocked`, `idle` or other), and that the supervisor leaves it
     alone across at least one fallback wake-up.
   - **Dispatch.** `/ak-advise` started from the one-line dispatch and followed the brief.
   - **No source reads.** In the turn that received the idea, the supervisor opened no file
     outside the supervisor folder and the plan.
   - **Report and answer.** The advise report arrived by SendMessage, the supervisor saved
     it and named the `D<n>`, and it applied nothing before the operator's answer.
3. Read the run's `skill-feedback.md` at Finish for any line about idea handling.

### 3. Close

- If every check holds, mark this phase and the plan done.
- If dialog isolation fails, stop: this is a stop condition of the plan. The fallback to
  bring to the operator is an advise session that asks in plain chat text only.
- Any other failed check: fix the step text in `operator-ideas.md`, add the case to the
  lessons row when it is a mistake of judgement, and rerun the affected eval.

## Verification

- `grep -n 'operator-ideas.md' README.md` finds the link, and the link resolves.
- `reports/live-trial.md` has a result and its evidence for each of the five checks.
- The full test loop from phase 2 still passes after the README change (`tests/test-install.sh` reads the repository layout).

## Risks and rollback

The README paragraph is the only change to shipped files in this phase; revert it with the
branch. The trial changes nothing in the skill unless a check fails.
