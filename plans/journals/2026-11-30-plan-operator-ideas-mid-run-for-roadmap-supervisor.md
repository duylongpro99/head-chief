---
title: "Plan: operator ideas mid-run for roadmap-supervisor"
date: 2026-11-30
summary: "Planned a named rule for ideas and advice the operator raises during a supervision: triage in the supervisor, deep advice in a separate session."
---

# Plan: operator ideas mid-run for roadmap-supervisor

## What happened

An advise session asked how the roadmap-supervisor skill should respond when the operator raises a new idea or asks for advice in the middle of a run. Scouting showed that the wake-up steps recognise only `D<n>: ...`, `D<n> seen` and an `A<n>` confirmation, so a free-form operator message is handled by improvisation. One live supervisor had improvised well (a `D4 · Scope` item with three costed options, the running phase left alone), which is where the question came from. The operator's worry was that handling ideas would dilute the supervisor's context.

## Decision

- The supervisor triages in one turn, with no dialog and without opening source files: it saves the idea, reads the impact from `state.md` Items, `sessions.md` and the plan tables, and adds a ledger item.
- An idea that needs discussion goes to a `<topic>-advise` session running `ak-advise` or `ak-brainstorm`, which the operator talks to in its own pane.
- A running session the idea touches keeps running on its old brief; only items not yet opened are held. Nothing is applied until the operator answers the `D<n>`.
- The plan uses one `D<n>` per idea from the first turn, not the operator action `A<n>` the advice first proposed: `pending-watch.sh action-done` takes the operator's own words, so the supervisor could not close such an action itself.
- An operator-led session is exempt from the "stuck on a prompt" and "ended its turn without a report" rules, from the parallel cap and from the pause condition. Without this the supervisor would answer or replace the advise session while it waits for the operator.

## Next steps

- Execute `plans/261130-0228-roadmap-supervisor-operator-ideas/plan.md`: the reference and wiring, two eval scenarios with a lessons row, then the README paragraph and a live trial.
- The live trial has to confirm that a dialog in the advise pane does not hold back the supervisor's wake-ups; this is believed, not tested.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
