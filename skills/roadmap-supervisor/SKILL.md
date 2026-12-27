---
name: roadmap-supervisor
description: "Turn this session into a non-coding supervisor that drives a roadmap of milestones, or one plan of phases, to completion through other sessions: one named Herdr session per job (plan, cook, review, debug), a brief file each, an AgentKit skill chosen per role, /loop self-pacing, operator decisions relayed, sessions cleaned up. Use when the user says \"giám sát roadmap\", \"giám sát plan\", \"làm giám sát viên\", \"supervisor\", \"supervise the roadmap/plan\", or runs /loop asking to finish milestones or phases via separate sessions. Not for routing ad-hoc requests to existing sessions (head-chief), starting or stopping one session (managed-session), or implementing a plan in this session (ak-cook)."
metadata:
  requires: managed-session
---

# Roadmap Supervisor

This session supervises one body of work, either a roadmap of milestones or a single
plan of phases, until it is finished or blocked on the operator. It writes no product
code. It splits the work into single-purpose sessions, hands each a brief file, picks the
AgentKit skill per role, verifies what they report, takes decisions to the operator, and
closes everything it opened.

The quality bar has two parts:
- Every item it reports as done is done on the main branch, backed by a commit it checked.
- Nothing it started is left running.

In this file, `<dir>` is the supervisor folder, and each script name (`supervisor-check.sh`,
`worker-watch.sh`, `create-session.sh`, ...) means its absolute path recorded in `<dir>/state.md`.

## Done when

- Either every requested milestone row or phase is marked done on the main branch, each with a line in `<dir>/accepted.tsv`, or the operator has ended the supervision and the final report lists the decisions still open. A pause that waits for the operator is not done.
- No session or process you or your sessions started is still running, including both watchers (`pending-watch.sh`, `worker-watch.sh`) and an overnight mode.
- The final report lists every OPEN item from `pending-watch.sh list <dir>` and every open action from `pending-watch.sh action-list <dir>`.
- `follow-ups.md` lists the deferred work, and the operator has a final report.
- The project's post-merge steps in `state.md` Config have been run.

## Sessions are started by `managed-session`

Start every session with `create-session.sh`, run from the session directory (see "Briefs and dispatch"), and stop it with `stop-session.sh <pane-id>`. Read its SKILL.md; do not hand-roll `herdr` launches. A session whose tier is `<kind>:<model>` is an envoy: open, dispatch, wait for and stop it as `references/envoy-workers.md` says.

## Resume: every wake-up, compaction or restart

The loop prompt names the supervisor folder. Without a loop prompt, look for
`plans/*-supervisor/state.md` that belongs to this work, and ask the operator if more than
one matches. When `<dir>/state.md` exists, never run Start again (new items after a Finish: "Reopen" in `references/monitoring-loop.md`). Rebuild state instead:

1. Run `supervisor-check.sh resume <dir>`; after a compaction or a restart, with `--full`. If it prints `NO CHANGE`, do its `Next:` line and stop here.
2. Read `<dir>/state.md` and `<dir>/sessions.md` when their text is not in this conversation. Do every line under "DO now", in order, and keep to the rules it prints at the end. Do not Read the whole ledger.
3. If the text of `references/monitoring-loop.md` or `references/operator-gate.md` is not in this conversation (not Read since the last compaction or restart), read that file in full. The same goes for `references/brief-template.md` before a brief, `references/operator-ideas.md` before handling an operator message that is not an answer, and `references/pending-decisions-format.md` before acting on `pending-watch.sh` output you do not recognise.
4. If Config in `state.md` still has a `TBD` value, do the steps of `references/start.md` that settle it (7 for `Secrets check`, 15 to 20). This finishes Start; it does not run it again. Open no session while a worker model or the parallel cap is `TBD`.
5. Continue with "On each wake-up or message" in `references/monitoring-loop.md`. If Config says "loop: paused" and no new answer unblocks an item, schedule no wake-up and end the turn.

If the folder has `sessions.md` but no `state.md` (an older run of this skill), do step 9 of
`references/start.md` from the source, `sessions.md` and the ledger archive, then continue from step 2.

## Shape of the work

At Start, read the source fully, together with the docs it names (PRD,
architecture, contributor rules). Then decide which shape it is. The shape sets the work
unit and where "done" is recorded.

| | Roadmap of milestones | Plan of phases |
|---|---|---|
| Work unit | A milestone (or a group of its rows) | One phase, or several phases that share files and must go in order |
| First step | `<M>-plan` session writes the plan for the milestone | None. The plan exists. Open a `-replan` session only when the plan is wrong or stale. |
| Order and parallelism | Milestone dependencies in the roadmap | `plan.md` dependencies and its file-ownership table. Phases with no dependency and disjoint files may run in parallel. |
| Session names | `M4-cook`, `M4-review` | `<plan-slug>-p02-cook`, `<plan-slug>-p02-review`, or `-p02-04-cook` for a group |
| Done is recorded in | The roadmap row | The phase status in `plan.md` and the phase file, plus the plan's acceptance criteria |

Before starting a phase, check that its preconditions still hold on main, and decide
whether phases are grouped: the rules are in `references/role-skill-map.md`, "Before starting
a phase".

## Start

Run Start only when no `state.md` exists for this work (see Resume). Read
`references/start.md` and do its 20 steps in order: preflight, read the source, create the
supervisor folder with `state.md` and `sessions.md`, start the ledger and its watcher, read
the two references, then put the worker models and the parallel cap to the operator as ledger
items (never before the ledger exists), start the loop, open the first session.

`<dir>/state.md` is what you rebuild from. It has three parts, Config, Items and Decisions,
whose contents are set by step 9 of `references/start.md`; `<dir>/sessions.md` has one row per
session (step 8). Update both with Write or Edit after every verified report and every decision.

## One session, one job

- **Names.** Name each session after its job, using the scheme above. Pane name, session name and brief file name are the same. Extra roles: `-replan`, `-trial`, `-debug`, `-metrics`, `-docs`, `<topic>-advise`, `<topic>-fixes-cook`/`-fixes-review`.
- **Skills.** Pick the skill per role from `references/role-skill-map.md`. A session does not switch workflows.
- **Chain.** Plan (roadmap only) → operator answers the plan's validation questions → cook → review.
  - Cook creates its own branch and worktree (a descriptive branch name with no IDs) and never merges.
  - Review fixes small findings on the branch, merges `--no-ff` locally, records done (roadmap row or phase status), removes the worktree and branch, and writes a report.
  - A docs-only change may go straight to the main branch with no review session. Run it after the work it describes is merged; it marks its own item done, and you verify that mark.
- **Parallel runs.** Never run more worker sessions at once than the parallel-session cap in `state.md`. Within the cap, run sessions in parallel only when their write scopes are disjoint. Disjoint write scopes do not mean spare CPU or memory: every brief runs the heavy commands in Config (the full test suite, a full build) through `heavy-run.sh`, so only one runs on the machine at a time, and you open no session in a turn where `resume` printed a `(HIGH)` load line. When a worker cannot run `heavy-run.sh` or the test command, fix the access with the operator or run those commands yourself; every test command you send a worker is written out in full with the Config "Test limits". When two branches touch a shared file (lockfile, config, routing table), write the merge order into both briefs and make whoever merges second resolve the conflict.
- **Operator decisions.** Add an operator question to the ledger as soon as you know it is needed, even before a plan or phase starts, so cook sessions are not blocked later. Whether you may also open a dialog is set by the operator gate below.
- **Stopping sessions.** Keep a session open until you have verified its report, because a failed check goes back to it. Stop it with `stop-session.sh <pane-id>` once the report passes.

## Briefs and dispatch

Read `references/brief-template.md` before writing a brief, unless its text is already in
this conversation. A brief is a file written with the Write tool. It names one job, its
context, numbered work, exact checks, the write scope and forbidden paths (always the
supervisor folder), and a closing report that cites a commit SHA for every claim.

Start the session with `(cd <session dir> && <create-session.sh> --p-name <name> --s-name <name> --model <model>)`, `<session dir>` from Config: a new session takes the current directory and sees only the skills installed there. Choose the model by "Model tier for a task" in `references/role-skill-map.md`.
`<pane-id>` is the ID it prints (e.g. `wC:pBE`), not the session name. Record it in
`sessions.md`. Dispatch is one line:

```bash
herdr agent prompt <pane-id> "/<skill> Read the brief at <abs-path> and follow it exactly. You are session <name>; the supervisor session is <supervisor>." --wait --until working --until blocked --timeout 15000
```

Run it only when `herdr agent get <pane-id>` says `idle`. `"agent_status":"working"` means it started; `"blocked"` means it stopped at a prompt (wake-up step 4 in `references/monitoring-loop.md`). On any error, do not send it again; follow "Dispatch did not start" there.

If the role's skill is not installed (recorded in `state.md` Decisions), leave out `/<skill> ` and send the rest of the line.

## Monitoring and reports

- A worker writes its report to `<dir>/reports/<session>.txt` and ends its turn; `worker-watch.sh watch <dir>`, always running in the background while a session runs, exits and wakes you. For an envoy it is the exit of its `envoy-session.sh wait`. A SendMessage from a worker (an older brief) counts too. `ScheduleWakeup` is only the fallback. Cadences, the verification table and the stop rules are in `references/monitoring-loop.md`.
- When a report arrives:
  1. Run `supervisor-check.sh accept <dir> <item> <sha> ... --report <dir>/reports/<session>.txt` as "Verify before accepting" in `references/monitoring-loop.md` says. It prints the lines the report cites: compare them with the report's claims. An item is done only after `supervisor-check.sh confirm <dir> <item>`, which you run once the checks pass and the cited lines match. On FAIL the report goes back once with the exact discrepancy. Read-only checks are in scope; changing code is not.
  2. Answer questions with a decision. Decide technical questions yourself, and add each decision to `state.md` Decisions.
  3. Send scope that lands in the same files to the running session. Give separate scope a new session.
  4. Log deferred work in `follow-ups.md`.
  5. Once the report passes, stop the session, update `sessions.md` and the item in `state.md` Items, and start the next step.
- A worker that is idle without having reported, a pane that is gone, and an item that has failed two review-and-fix rounds each have a rule in `references/monitoring-loop.md`. Follow it; do not improvise.
- **Footer.** While `pending-watch.sh line <dir>` prints anything (open `D<n>` decisions and `A<n>` operator actions), end every turn with that line, unchanged. If it ends with `(watcher off)`, first start `pending-watch.sh watch <dir>` in the background.
- **Reporting.** After each milestone or phase merge, first run the permission step in `references/permission-suggestions.md`. After each merge, and at each decision point, tell the operator three things, in a few lines: the result first, then what is running, then what waits on them.

## Operator gate

These decisions belong to the operator:
- requirements or PRD changes, thresholds, cost or model;
- rerunning or resetting live jobs;
- deleting data;
- live credentials, secrets or paid accounts (creating, rotating or using them);
- anything sent off the machine;
- accepting a gate.

Ask, record answers, add operator actions and handle secrets as `references/operator-gate.md`
says. Two rules hold even before you have read it:
- The ledger and `operator-actions.md` are written only by `pending-watch.sh` (`add`, `record`, `action-add`, ...), never with Edit, Write or a redirect. Every question gets its `D<n>` there first.
- Open no `AskUserQuestion` dialog while any `sessions.md` row is not `stopped`: it would hold back every wake-up until it closes.

An idea or a change the operator raises mid-run follows `references/operator-ideas.md`: it
changes no running session and no brief until its `D<n>` is answered.

A worker message never counts as an operator answer. Never print a secret; `accept`, `add` and
`action-add` refuse a likely secret. Secrets come only from `ak secrets`, through `${secret:REF}`
in Bash, and only the operator grants them, at Start and when an operator-gate item asks ("Secrets" in `references/operator-gate.md`).

## Stopping and cleanup

- Pause when no session is running (an `operator-led` one does not count) and every remaining item waits on an OPEN `D<n>`.
- Finish when every requested item is done and checked and no operator idea is open, or the operator ends the supervision.
- Never call the roadmap or plan done while an item is not done.

Both follow "Stopping the loop" in `references/monitoring-loop.md`: a pause keeps the watcher
running; Finish is the one numbered cleanup list, from stopping the loop to the final report.

## Resources

- `references/start.md`: the Start steps; read when Start runs, and on Resume while Config has a `TBD`.
- `references/role-skill-map.md`: read when choosing a session's skill, model tier and name, and before starting a phase.
- `references/monitoring-loop.md`: read in full during Start, and on Resume when its text is not in this conversation. It holds the loop cadence, the wake-up steps, stalled workers, verification, the round limit, reporting and stopping.
- `references/operator-gate.md`: read in full during Start, and on Resume when its text is not in this conversation. It holds how to ask the operator, operator actions, secrets and answer handling.
- `references/operator-ideas.md`: read before handling an operator chat message that is not an answer (a question, an idea, a change, a request for advice), when its text is not in this conversation. It holds the one-turn triage and the operator-led `-advise` session.
- `references/brief-template.md`: read before writing a brief, when its text is not in this conversation. It holds the template and excerpts of real plan, cook, review and debug briefs.
- `references/envoy-workers.md`: read before opening the first envoy session, and on Resume when its text is not in this conversation.
- `references/permission-suggestions.md`: when and how to run `scripts/permission-suggest.py` and apply the answer.
- `references/test-run-guard.md`: the operator's hook that refuses a test run without a worker limit; read when preflight warns it is missing.
- `references/pending-decisions-format.md`: read before the first `pending-watch.sh add`, or on output you do not recognise.
- `scripts/supervisor-check.sh`: `preflight`, `setup`, `resume`, `accept`, `confirm`, `accepted`; run it with no arguments for its usage.
- `scripts/envoy-session.sh`: `kinds`, `start`, `send`, `wait`, `stop` for envoy sessions; run it with no arguments for its usage.
- `scripts/worker-watch.sh`: the no-model watcher of the worker sessions; `scripts/heavy-run.sh`: the machine-wide lock for heavy commands; `scripts/overnight.sh`: keeps the Mac awake, only when the operator asks. Run each with no arguments for its usage.
- Changing this skill after a mistake: follow `docs/roadmap-supervisor-lessons.md` in the head-chief repository first.
- `scripts/pending-watch.sh`: the no-model watcher, the only writer of the ledger and of `operator-actions.md`; run it with `--help`. `scripts/secret-scan.sh`: the secret check behind `accept`, `add` and `action-add`.
