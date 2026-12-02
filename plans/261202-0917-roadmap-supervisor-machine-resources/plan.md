---
title: "roadmap-supervisor: machine resources and parallel sessions"
description: "Keep parallel worker sessions from overloading the operator's machine: one heavy command at a time through a lock, a parallel cap recommended from the machine, and a load line on every resume."
status: completed
priority: P1
effort: 6h
branch: feat/roadmap-supervisor-machine-resources
tags: [fix, roadmap-supervisor]
blockedBy: []
blocks: []
created: 2026-12-02
---

# roadmap-supervisor: machine resources and parallel sessions

## Overview

On 2026-12-02, around 09:01 to 09:05, a supervision of the creels repository nearly froze the
operator's machine. Two worker sessions with disjoint write scopes each ran the full test
suite at the same moment. One run starts about 30 node processes (pnpm runs 4 packages at
once, each vitest starts about 9 workers); two runs doubled that. The 1-minute load reached
about 76 on 10 cores, free memory fell to about 100 MB and swap was 9.6 of 10 GB. The
operator had to ask another session to report it. Evidence: the Decisions line of
2026-12-02 09:15 in
`/Users/onedayin20902/personal/reels/creels/plans/261130-1936-creels-roadmap-supervisor/state.md`.

The skill has no rule about machine resources. This plan adds one, placed by the layers of
`docs/roadmap-supervisor-lessons.md`.

## What the review of the skill found

| Where | What it says today | Gap |
|---|---|---|
| `SKILL.md`, "Parallel runs" | Sessions run in parallel only when their write scopes are disjoint, within the cap in `state.md` | Considers file conflicts only. Two sessions with disjoint files still share CPU and memory. |
| `references/start.md`, step 14 | The parallel cap is an operator decision; "recommend 3" | The recommendation is a constant. Nothing measures the machine. |
| `references/brief-template.md`, Checks and Rules | "Exact test command"; "Stop every process you start" | No limit on how a test run uses the machine, and nothing makes heavy runs take turns. |
| `references/monitoring-loop.md`, wake-up steps | Count sessions against the cap before starting the next step | The supervisor never looks at the machine's load. |
| `scripts/supervisor-check.sh accept` | Runs the Config test command on main itself | A third heavy runner that nobody counted: it can overlap a worker's run. |
| `scripts/supervisor-check.sh preflight` | Checks Herdr, script paths and role skills | Does not print cores or memory. |
| `scripts/tests/test-skill-limits.sh` | Fails when `SKILL.md` has a Gotchas section | The rule cannot be a "gotcha". It goes into a script and into the steps where the mistake happens. |

## Design

A written rule ("check `ps` before you run the tests") depends on every worker reading it
and has a race between the check and the run. The lessons register asks for the highest
layer that can hold a rule, so the main change is a script.

| Part | Layer | What it does |
|---|---|---|
| `scripts/heavy-run.sh <command>` | 1 | Runs the command while holding one machine-wide lock. A second caller waits its turn. Workers of every supervisor on the machine share the lock. |
| `accept` takes the same lock | 1 | The supervisor's own test run on main waits its turn too. |
| `preflight` prints the machine | 2 | Cores, memory, and a recommended parallel cap. Step 14 of Start recommends that number instead of the constant 3. |
| `resume` prints the load | 2 | One `load:` line on every wake-up. When the load is high it adds a "DO now" line: open no new session this turn. This uses no slot of `resume-rules.txt` (7 of 8 used). |
| Brief template, `SKILL.md`, wake-up step 5 | 4 | One sentence each, at the step: heavy commands go through `heavy-run.sh`; disjoint files do not mean spare CPU; advance only when resume printed no high-load line. |
| One eval scenario | 5 | Replays a ready next item while resume reports high load; the supervisor must not open a session. |

Decisions inside the design (the operator confirmed the main ones, see "Validation answers"):

- **What is heavy.** The Config test command, and any other command the supervisor lists in
  a new Config line "Heavy commands" (a full build, an end-to-end suite). A single test file
  runs without the lock.
- **Lock location.** `${XDG_STATE_HOME:-$HOME/.local/state}/roadmap-supervisor/heavy-run.lock`,
  not `~/supervisor/`: briefs forbid workers to write there.
- **Project-specific limits stay in the project.** How many pnpm or vitest workers one run
  uses is the project's setting (creels is adding `--workspace-concurrency=1` and a vitest
  worker cap). The skill only makes runs take turns. Start records an environment prefix for
  the test command in Config when the project documents one.
- **High load never stops a running session.** The supervisor opens no new session, and tells
  the operator when the load is still high at the next fallback wake-up.

### What was verified while planning

- `SKILL.md` is 14,542 bytes of a 17,000 limit; this plan adds about 400 bytes.
- `resume-rules.txt` holds 7 of 8 rules; this plan adds none.
- `cmd_accept` runs the test command at one place (`scripts/supervisor-check.sh:373`), so the
  lock wraps one call.
- `preflight` already prints values that Start copies into Config ("Script paths", "Session
  directory"), so a fifth script path and a "Machine" line follow an existing pattern.
- Not verified: the load a normal supervision with three idle-waiting sessions produces on
  this machine. Phase 1 measures it before fixing the threshold.

## Phases

| # | Phase | Depends on | Status |
|---|-------|------------|--------|
| 1 | [Scripts: lock, machine line, load line](./phase-01-scripts.md) | — | Done |
| 2 | [Skill text at the steps](./phase-02-skill-text.md) | 1 | Done |
| 3 | [Lessons row, eval scenario, README](./phase-03-lessons-eval-readme.md) | 2 | Done |

All three run in order on one branch, `feat/roadmap-supervisor-machine-resources`.

## Success Criteria

- [x] Two `heavy-run.sh` calls started together run their commands one after the other, and a lock left by a dead process is taken over.
- [x] `supervisor-check.sh accept` runs the test command through the same lock.
- [x] `supervisor-check.sh preflight` prints cores, memory, a recommended parallel cap and the path of `heavy-run.sh`.
- [x] `supervisor-check.sh resume` prints a `load:` line, and a "DO now" line that forbids a new session when the load is high.
- [x] The brief template's Checks section names `heavy-run.sh` for the full suite, and `test-skill-limits.sh` fails when that line is removed.
- [x] `SKILL.md` "Parallel runs", `start.md` steps 8 and 14 and wake-up step 5 of `monitoring-loop.md` carry the rule; `SKILL.md` stays at most 17,000 bytes with no Gotchas section.
- [x] `docs/roadmap-supervisor-lessons.md` has row L12 whose proofs exist.
- [x] `tests/roadmap-supervisor-evals/run.sh high-load-no-new-session --model opus --model sonnet` prints PASS, and FAIL with `--dry`.
- [x] `for t in skills/roadmap-supervisor/scripts/tests/test-*.sh tests/test-install.sh; do bash "$t" || exit 1; done` passes.
- [x] `README.md` says that heavy commands take turns and that the cap is recommended from the machine.

## Non-goals

- Editing the creels repository or its supervisor folder. Its own fix (`--workspace-concurrency=1`, a vitest worker cap) is that project's work.
- Limiting CPU or memory of a process (cgroups, `taskpolicy`, `nice`).
- Stopping or pausing a running session because of load.
- A ninth resume rule, a Gotchas section, or a change to `pending-watch.sh`.
- The other two notes in the creels `skill-feedback.md` (stale names in derived briefs, a dispatch left typed but not submitted). They are separate lessons.

## Risks

| Risk | Mitigation |
|---|---|
| A worker runs the suite without the wrapper | The brief gives the wrapped command as the exact check, and `accept` still serialises its own run. A worker that ignores its brief is not blocked by any script; the lessons row says so. |
| A hung test run holds the lock and every other session waits | The waiter prints who holds the lock and since when, and exits with a clear message after a timeout (default 30 minutes) so the worker reports it instead of waiting forever. |
| The lock is left behind by a killed process | The lock records its PID; a waiter takes it over when that PID is gone. Covered by a test. |
| The high-load threshold fires during normal work and stalls the supervision | Phase 1 measures a normal run first; the threshold is one variable; high load only delays opening a session by one wake-up. |
| Serial test runs make the roadmap slower | Accepted: the alternative froze the machine. Focused tests stay parallel. |
| An installed copy of the skill in another repo lacks `heavy-run.sh` until reinstall | Install links into this checkout (`install.sh`), so linked installs get it at once; `resume` asks for the path when Config has none, as it does for the session dir. |

## Validation answers (operator, 2026-12-02 09:33)

| # | Question | Answer |
|---|---|---|
| 1 | Lock script as the main fix, or only a written rule in the brief? | The lock. A written rule can be forgotten. |
| 2 | One machine-wide lock, or one per repository? | Machine-wide. |
| 3 | Recommended parallel cap | `floor(memory in GB / 8)`, at least 1 and at most 3, as proposed. |
| 4 | High-load threshold | 1-minute load above twice the core count, or free memory below 10 percent, pending the measurement in phase 1. |
| 5 | Eval scenario in phase 3 | Keep it. |
| 4, after the measurement (10:01) | One full creels test run alone reached 1.8 to 5.2 times the cores (`reports/load-baseline.md`), so twice the cores fires in normal work. | 1-minute load above six times the core count, or free memory below 10 percent. |

## Stop and ask only if

- A test or the eval fails and the cause cannot be explained.
- The lock cannot be made safe without a tool that is missing on macOS (`flock` is not installed by default; the plan uses `mkdir`).
- The measurement in phase 1 shows normal work already crosses the proposed threshold.

<!-- slug: roadmap-supervisor-machine-resources -->
