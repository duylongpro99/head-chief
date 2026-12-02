---
phase: 1
title: "Phase 1: Scripts: lock, machine line, load line"
status: completed
priority: P1
effort: "3h"
dependencies: []
---

# Phase 1: Scripts: lock, machine line, load line

## Goal

Make overlapping heavy runs impossible for anyone who uses the wrapper, and make the
machine's size and load visible to the supervisor without a model having to remember to look.

## Context Links

- Outcome and design: [plan.md](./plan.md)
- `skills/roadmap-supervisor/scripts/supervisor-check.sh` (`cmd_preflight`, `cmd_resume`, the test run in `cmd_accept` near line 373)
- `skills/roadmap-supervisor/scripts/tests/test-supervisor-check.sh` (harness: throwaway repository, stubs on `PATH`)
- `docs/roadmap-supervisor-lessons.md`, "Where a new rule goes"

## Files to Create / Modify

- Create: `skills/roadmap-supervisor/scripts/heavy-run.sh`
- Create: `skills/roadmap-supervisor/scripts/tests/test-heavy-run.sh`
- Modify: `skills/roadmap-supervisor/scripts/supervisor-check.sh`
- Modify: `skills/roadmap-supervisor/scripts/tests/test-supervisor-check.sh`

## Tasks & Steps

### 1. Measure first

Before fixing a threshold, record in this plan folder (`reports/load-baseline.md`) the
1-minute load and free-memory percentage of this machine in three states: idle, one full
test run of a real project, and a supervision with two or three sessions that are not
running tests. Use `sysctl -n vm.loadavg`, `sysctl -n hw.ncpu` and `memory_pressure | tail -n 1`.
If normal work already crosses "load above twice the cores" or "free memory below 10
percent", stop and ask (plan.md, "Stop and ask only if").

### 2. `heavy-run.sh`

Usage: `heavy-run.sh [--timeout <seconds>] -- <command> [args...]`, or
`heavy-run.sh [--timeout <seconds>] -c '<shell command line>'` for a command with
environment prefixes or pipes.

- The lock is a directory made with `mkdir` (atomic, and present on macOS, where `flock` is
  not): `${HEAVY_RUN_LOCK:-${XDG_STATE_HOME:-$HOME/.local/state}/roadmap-supervisor/heavy-run.lock}`.
- Inside it, one file `owner`: PID, start time, working directory and the command.
- When the lock exists: read `owner`. If that PID is gone (`kill -0` fails), remove the lock
  and try again. Otherwise print one line to stderr, once, then once a minute:
  `heavy-run: waiting for PID <pid> (<cwd>: <command>), running since <time>`. Poll every
  `${HEAVY_RUN_POLL_SECONDS:-5}` seconds.
- After `--timeout` (default 1800) without the lock: exit 75 with
  `heavy-run: gave up after <n>s; PID <pid> still holds the lock. Report this; do not run the command without the lock.`
- With the lock: run the command, remove the lock in an `EXIT` trap and on `INT` and `TERM`,
  and exit with the command's exit code.
- No model, no dependency beyond bash and coreutils. With no arguments, print the usage.

### 3. `supervisor-check.sh preflight`

- Add `heavy-run.sh` to the "Script paths" list (a fifth path; FAIL when it is not executable).
- Print one line: `Machine: <n> cores, <g> GB memory; recommended parallel cap: <c>`, with
  `c = floor(g / 8)`, at least 1 and at most 3. macOS: `sysctl -n hw.ncpu` and `hw.memsize`.
  Linux: `nproc` and `MemTotal` in `/proc/meminfo`. When neither works, print
  `Machine: unknown; recommended parallel cap: 2` and do not fail.
- Test seams: `SUPERVISOR_CHECK_NCPU`, `SUPERVISOR_CHECK_MEM_GB`.

### 4. `supervisor-check.sh resume`

- Print `load: <1-min load> on <n> cores, memory free <p>%` after the `test command:` line.
  macOS: `sysctl -n vm.loadavg` and the last line of `memory_pressure`. Linux:
  `/proc/loadavg` and `MemAvailable` over `MemTotal`. A value that cannot be read prints as `?`
  and never counts as high.
- When the load is above twice the cores, or free memory is below 10 percent, append
  `(HIGH)` to the line and add a "DO now" line:
  `The machine is overloaded: open no new session this turn. If the previous wake-up was also HIGH, tell the operator which sessions are running tests.`
- When Config in `state.md` has no `heavy-run.sh` path, add a "DO now" line that asks to run
  `preflight` and record it, as the existing check does for the session dir.
- Test seams: `SUPERVISOR_CHECK_LOADAVG`, `SUPERVISOR_CHECK_NCPU`, `SUPERVISOR_CHECK_MEMFREE_PCT`.
  Keep both thresholds as two variables at the top of the script.

### 5. `supervisor-check.sh accept`

Run the test command through `heavy-run.sh -c "$TESTCMD"` from the repository, with the
script's sibling path. A timeout (exit 75) prints `FAIL  tests (heavy-run lock not free)` and
the wrapper's message, not a test failure.

### 6. Tests

`test-heavy-run.sh` (each with its own `HEAVY_RUN_LOCK` in a temp folder and
`HEAVY_RUN_POLL_SECONDS=1`):

- two heavy-run calls started together do not overlap (each command appends `start` and
  `end` to one file; the file never shows two `start` lines in a row);
- heavy-run exits with the command's exit code and leaves no lock;
- heavy-run takes over a lock whose owner PID is gone;
- heavy-run gives up with exit 75 after the timeout and does not run the command;
- heavy-run removes the lock when it is interrupted.

`test-supervisor-check.sh`, new cases:

- preflight prints the machine line and the heavy-run path;
- resume prints the load line and no order at normal load;
- resume forbids a new session when the load is high;
- resume asks for the heavy-run path when Config has none;
- accept runs the tests through the heavy-run lock (hold the lock from the test, start
  `accept` in the background, check it waits, release, check it passes).

## Validation

```bash
for t in skills/roadmap-supervisor/scripts/tests/test-*.sh; do bash "$t" || exit 1; done
```

Every existing test still passes; the new names above appear as `ok` lines.

## Risks and rollback

- `accept` is the gate for "done": a bug in the wrapper would block every acceptance. The
  test for exit codes and the existing `accept` tests cover it. Rollback is reverting this
  phase's commits; nothing persists except an empty lock folder under `~/.local/state`.
- The tests start background processes. Each test stops what it started in its `EXIT` trap,
  as `test-supervisor-check.sh` does for the watcher.
