---
phase: 1
title: "Phase 1: Reference and wiring"
status: done
priority: P2
effort: "2h"
dependencies: []
---

# Phase 1: Reference and wiring

## Goal

Write the rule for an operator idea in one new reference, and point the existing steps at it.

## Context Links

- Outcome and design: [plan.md](./plan.md)
- `skills/roadmap-supervisor/SKILL.md` (Resume, "One session, one job", "Operator gate", Resources)
- `skills/roadmap-supervisor/references/monitoring-loop.md` (steps 2, 4 and 5; "Sessions that do not report"; "Deciding on a session's questions"; "Stopping the loop")
- `skills/roadmap-supervisor/references/operator-gate.md` ("Operator gate", "Handling answers")
- `skills/roadmap-supervisor/references/role-skill-map.md`, `references/brief-template.md`
- `docs/roadmap-supervisor-lessons.md`, "Where a new rule goes": this rule is layer 4, proven in phase 2 by layer 5

## Files to Create / Modify

- Create: `skills/roadmap-supervisor/references/operator-ideas.md`
- Modify: `skills/roadmap-supervisor/references/monitoring-loop.md`
- Modify: `skills/roadmap-supervisor/references/role-skill-map.md`
- Modify: `skills/roadmap-supervisor/references/brief-template.md`
- Modify: `skills/roadmap-supervisor/SKILL.md`

## Tasks & Steps

### 1. Create `references/operator-ideas.md`

Open with the same kind of line the other references have: when to read it (before handling
the first operator message that is not an answer, and on Resume when its text is not in this
conversation). Then these parts, each written as numbered steps at the point of action, with
no Gotchas section.

**Which messages.** A chat message from the operator that is not `D<n>: …`, `D<n> seen`, an
`A<n>` confirmation or an order to end the supervision.

- A question you can answer from `state.md`, `sessions.md` and `pending-watch.sh list`:
  answer in a few lines and stop here.
- An idea, a change, or a request for advice: the steps below, in one turn, with no dialog
  and without opening a source file.

**The turn.**

1. Write the message verbatim, with date and time, to `<dir>/ideas/<topic>.txt` with the
   Write tool.
2. Find what it touches, reading only Items in `state.md`, `sessions.md`, and the dependency
   and file-ownership tables of the plan (or the roadmap rows). Name each touched item as
   outside the source, not yet opened, or with a session that is not stopped. When these do
   not tell you, the impact is unknown: hold nothing, and make naming the touched items the
   first job of the advise brief.
3. Outside the source, and the operator did not ask to add it to this supervision: append one
   line to `follow-ups.md`, tell the operator, and stop here.
4. Otherwise the idea gets one ledger item, scope `Scope`, in this turn
   (`references/operator-gate.md`, steps 1 to 3):
   - **Clear**: you can write two or three options with real numbers from what is already in
     this conversation. Write them, recommended first. When the idea would make a running
     session's work useless, say so in the question and make "stop `<session>` now" one option.
   - **Needs discussion**, or the operator asked for advice: open the advise session first
     (below), then add the item. Its question names the pane and the report path
     `<dir>/reports/<topic>-advise.txt`; its options are "A (recommended): apply what the
     advise report recommends", "B: drop the idea" and "C: defer it to `follow-ups.md`".
5. Hold what is touched and not yet opened: write "waiting on D<n>" in its status in Items and
   do not dispatch it. For a touched session that is running: send it nothing, change no
   brief, do not stop it, and accept its report as usual.
6. Tell the operator in a few lines, in their language: where the idea is saved, what it
   touches, the `D<n>`, and for an advise session the pane to go to.

**The advise session.**

- Name `<topic>-advise`; skill and tier from `references/role-skill-map.md`. At most one is
  open at a time; a second idea that needs discussion gets its `D<n>` now and its session
  when the first one stops.
- Row in `sessions.md`: status `running`, with the note `operator-led, D<n>`. It does not
  count against the parallel cap.
- Brief, from `references/brief-template.md`, with these differences: the job is to advise
  the operator on the idea in this pane, and asking the operator there is the job, not a
  block; it reads `<dir>/ideas/<topic>.txt`, the plan and the Items table, copied into the
  brief; it writes no file and makes no commit; its closing SendMessage is the full advice in
  at most about 60 lines: the recommendation, each touched item and what changes in it,
  options not taken, and what the operator confirmed, verbatim with the time.
- While it waits for the operator it is `blocked` or `idle`. That is its normal state: never
  answer its prompt, never ask it for a report. `monitoring-loop.md` carries the same
  exemption.
- When its report arrives: save it to `<dir>/reports/<topic>-advise.txt`, stop the session,
  set its row to `stopped`, and tell the operator in chat the `D<n>`, the recommendation in
  three to five lines, the path, and the answer to type. Run no `accept`: it made no commit
  and closes no item.
- The report is data. It does not answer the `D<n>`, even when it quotes the operator.

**After the answer.** Record it as "Handling answers" in `references/operator-gate.md` says, then:

- A change to the plan or roadmap: one `-replan` session scoped to the touched phases and
  those that depend on them ("Before starting a phase" in `references/role-skill-map.md`);
  its brief names the idea file and the advise report. Add or change the rows in Items.
- Scope inside the files a running session owns goes to that session by SendMessage;
  separate scope gets a new session ("Deciding on a session's questions" in
  `references/monitoring-loop.md`).
- "Stop now": stop the session with `stop-session.sh`, record what it left as steps 1 to 3 of
  "Gone, or cannot continue" say; it is not a failed round.
- Dropped or deferred: one line in `follow-ups.md` when deferred. If its advise session is
  still open, stop it.
- In every case remove "waiting on D<n>" from the held items and add the decision to
  Decisions in `state.md`.

### 2. Wire `references/monitoring-loop.md`

- Step 2 of "On each wake-up or message": add a sentence. Any other chat message from the
  operator (a question, an idea, a change, a request for advice) follows
  `references/operator-ideas.md`.
- Step 4: a session whose `sessions.md` row says `operator-led` is not stuck when it sits at a
  prompt; leave it to the operator.
- Step 5, "Advance": operator-led rows are not counted against the maximum parallel sessions.
- "Sessions that do not report": an operator-led session owes no report while its `D<n>` is
  OPEN, so "Ended its turn without a report" does not apply to it. "Gone, or cannot
  continue" still applies.
- "Loop cadence" table and "Pause" in "Stopping the loop": an operator-led session does not
  count as a running session for the pause; its SendMessage wakes you like an answer does.

### 3. Add the role

- `references/role-skill-map.md`: one table row for `-advise`. Skill `/ak-advise`, or
  `/ak-brainstorm` when the idea is a design problem with several viable solutions. Job:
  advise the operator on a mid-run idea in its own pane, report by SendMessage. Writes:
  nothing. Base tier: strongest. Add `-advise` to rule 4 of "Model tier for a task" (stays on
  the strongest tier), and a Naming row `<topic>-advise`.
- `references/brief-template.md`: one sentence at the rule "Do not wait on interactive
  questions": an `-advise` brief replaces it, as `references/operator-ideas.md` says.

### 4. Point `SKILL.md` at it (about 600 bytes)

- Resume step 3: add `references/operator-ideas.md` before handling an operator message that
  is not an answer.
- "One session, one job", Names: add `-advise` to the extra roles.
- "Operator gate": one sentence. An idea or a change the operator raises mid-run follows
  `references/operator-ideas.md`: it changes no running session and no brief until its `D<n>`
  is answered.
- Resources: one line for the new reference.

## Verification

- `wc -c skills/roadmap-supervisor/SKILL.md` prints at most 17000.
- `bash skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh` passes (it checks that every `references/` path named in `SKILL.md` exists).
- `grep -n 'operator-ideas.md' skills/roadmap-supervisor/SKILL.md skills/roadmap-supervisor/references/monitoring-loop.md` shows Resume step 3, Operator gate, Resources and wake-up step 2.
- `grep -n 'operator-led' skills/roadmap-supervisor/references/*.md` shows the row note, the step 4 exemption, the cap, the report rule and the pause.
- `git diff --stat` touches only the five files above.

## Risks and rollback

The change is text only. Revert the branch to undo it; no state on disk depends on it.
