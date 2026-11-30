---
title: "roadmap-supervisor: operator ideas and advice mid-run"
description: "Give the roadmap-supervisor skill a named rule for an idea, a change or a request for advice the operator raises during a run: triage in one turn, deep advice in a separate session."
status: in-progress
priority: P2
effort: 5h
branch: feat/roadmap-supervisor-operator-ideas
tags: [feature, docs, roadmap-supervisor]
blockedBy: []
blocks: []
created: 2026-11-30
---

# roadmap-supervisor: operator ideas and advice mid-run

## Overview

Give the roadmap-supervisor skill a named rule for an idea, a change or a request for advice
that the operator raises while a supervision runs. Today every flow goes one way: the
supervisor asks, the operator answers. The wake-up steps recognise only `D<n>: …`,
`D<n> seen` and an `A<n>` confirmation (`skills/roadmap-supervisor/references/monitoring-loop.md`,
step 2), so a free-form operator message is handled by improvisation. One real run handled
it well (a `D4 · Scope` item with three costed options, the running phase left alone), but
nothing makes the next run do the same, and a supervisor that reads code to think an idea
through spends the context it needs for the whole roadmap.

The rule: the supervisor triages in one turn from what it already holds, and anything that
needs reading or discussion goes to a separate `<topic>-advise` session that the operator
talks to directly.

## Accepted outcome (from the operator, 2026-11-29 advise session)

| Topic | Decision |
|---|---|
| Where the thinking happens | Triage in the supervisor; deep advice in a separate session |
| Advisory skills | The advise session may use AgentKit's advisory skills (`ak-advise`, or `ak-brainstorm` for a design problem) |
| A running session the idea touches | It keeps running on its old brief and is accepted as usual; only items not yet opened are held |
| Who applies a change | Nobody until the operator answers the idea's `D<n>`; the supervisor never stops a session or sends scope on its own |
| Small questions | A question the supervisor can answer from `state.md`, `sessions.md` and the ledger is answered directly |
| Accepted ideas | An idea inside the supervised source becomes items of this supervision; an idea outside it goes to `follow-ups.md` unless the operator asks to supervise it |

## Design

```mermaid
flowchart TD
    M[Operator chat message that is not D-n, D-n seen or A-n] --> Q{Answerable from state.md,<br/>sessions.md, ledger?}
    Q -->|yes| ANS[Answer in a few lines]
    Q -->|no: idea, change, advice| S[Save verbatim to dir/ideas/topic.txt]
    S --> I{Impact, read from Items,<br/>sessions.md, plan tables only}
    I -->|outside the source| F[One line in follow-ups.md]
    I -->|touches an item| C{Can write 2-3 options<br/>with real numbers now?}
    C -->|yes| D1[Add D-n · Scope with the options]
    C -->|no, or operator asked for advice| ADV[Open topic-advise, operator-led]
    ADV --> D2[Add D-n · Scope: apply the advice / drop / defer]
    D1 --> H[Hold touched items not yet opened: waiting on D-n.<br/>Running sessions: untouched]
    D2 --> H
    ADV -.report by SendMessage.-> R[Save report, tell the operator, stop the session]
    R --> W[Operator answers D-n]
    H --> W
    W --> AP[Apply: -replan, new session, or scope to the running session]
```

Rules the design keeps:

- No dialog while a session is not stopped (`SKILL.md`, "Operator gate"). The advise session
  runs its own dialogs in its own pane.
- A worker message never answers a `D<n>` (resume rule 1). What the operator says in the
  advise pane reaches the supervisor only as a worker report, so the `D<n>` answer is still
  required.
- The ledger is written only through `pending-watch.sh`. No new ledger kind and no script
  change.

### One change from the advice, with its evidence

The advice proposed an operator action `A<n>` to keep the invitation to the advise pane
visible, and a `D<n>` only after the advise report. This plan uses one `D<n>` from the first
turn on both paths instead. Reason: `pending-watch.sh action-done` takes the operator's own
words (`cmd_action_done`, `scripts/pending-watch.sh:370`), and the supervisor would have had
to close the action itself when the report arrived. One `D<n>` per idea also matches the
existing vocabulary: held items read "waiting on D<n>", and the pause rule already waits on
OPEN `D<n>` items. The cost: the ledger item is written before the advice exists, so its
recommended option is "apply what the advise report recommends", and the concrete options
reach the operator in chat when the report arrives.

### What was verified while planning

- `supervisor-check.sh resume` prints every `sessions.md` row whose status cell starts with
  `running`, whole, and orders nothing for a pane that is still open. A status of `running`
  with the note `operator-led, D<n>` needs no script change.
- `SKILL.md` is 13,935 bytes of a 17,000 limit; `resume-rules.txt` holds 7 of 8 rules. This
  plan adds about 600 bytes to `SKILL.md` and no resume rule.
- The eval harness lets a scenario replace the prompt (`PROMPT`) and the `herdr` stub
  (`tests/roadmap-supervisor-evals/run.sh`), so an operator chat message can be replayed
  without changing `run.sh`.

## Phases

| # | Phase | Depends on | Status |
|---|-------|------------|--------|
| 1 | [Reference and wiring](./phase-01-start.md) | — | Done |
| 2 | [Eval scenarios and lessons row](./phase-02-eval-scenarios-and-lessons.md) | 1 | Done |
| 3 | [README and live trial](./phase-03-live-trial-and-readme.md) | 2 | README done; live trial waits on the operator |

All three phases run in order on one branch, `feat/roadmap-supervisor-operator-ideas`.
Phases 1 and 2 edit disjoint files, but phase 2 grades the text phase 1 writes.

## Success Criteria

- [x] `skills/roadmap-supervisor/references/operator-ideas.md` exists and is named by step 2 of "On each wake-up or message" in `monitoring-loop.md`, by Resume step 3 and by Resources in `SKILL.md`.
- [x] `role-skill-map.md` has an `-advise` row (skill, job, writes, base tier) and `SKILL.md` lists `-advise` among the extra roles.
- [x] `monitoring-loop.md` exempts an operator-led session from "stuck on an interactive prompt", from "Ended its turn without a report", from the parallel cap and from keeping the loop out of a pause.
- [x] `tests/roadmap-supervisor-evals/run.sh operator-idea-mid-run --model opus --model sonnet` and `… operator-idea-needs-advice --model opus --model sonnet` print PASS, and both print FAIL with `--dry`.
- [x] `docs/roadmap-supervisor-lessons.md` has a row for this gap whose proofs exist.
- [x] `for t in skills/roadmap-supervisor/scripts/tests/test-*.sh tests/test-install.sh; do bash "$t" || exit 1; done` passes, with `SKILL.md` at most 17,000 bytes.
- [x] `README.md` says how to raise an idea during a supervision.
- [ ] The live trial in phase 3 is recorded in this plan folder.

## Non-goals

- The supervisor interviewing the operator, or running `ak-advise` in its own session.
- The supervisor applying a requirements change before the operator answers.
- Any change to `pending-watch.sh` or `supervisor-check.sh`, a new ledger kind, or an eighth resume rule.

## Risks

| Risk | Mitigation |
|---|---|
| The supervisor treats the waiting advise session as stalled and answers its prompt or replaces it | The exemptions in phase 1, graded by `operator-idea-needs-advice` |
| A dialog in the advise pane holds back the supervisor's wake-ups after all | Believed not to (another session); the live trial in phase 3 checks it and is a stop condition |
| The supervisor reads source code during triage anyway | The reference forbids it and sends an unclear impact to the advise session; the headless eval cannot see Read calls, so the live trial checks this |
| The operator decides twice for a discussed idea (in the advise pane, then `D<n>`) | Accepted cost of keeping "a worker message never answers"; the chat line gives the one answer to type |

## Stop and ask only if

- A test or an eval fails and the cause cannot be explained.
- The change turns out to need an edit to `pending-watch.sh` or `supervisor-check.sh`.
- The live trial shows that a dialog in the advise pane blocks the supervisor's wake-ups.

<!-- slug: roadmap-supervisor-operator-ideas -->
