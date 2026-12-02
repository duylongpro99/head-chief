---
title: Cook machine resources for roadmap-supervisor
date: 2026-12-02
summary: Heavy commands now take turns through one machine-wide lock; the load threshold moved from twice to six times the cores after measuring.
---

# Cook machine resources for roadmap-supervisor

## What happened

I implemented the plan `plans/261202-0917-roadmap-supervisor-machine-resources` on the branch `feat/roadmap-supervisor-machine-resources` (one local commit, not pushed).

- `scripts/heavy-run.sh` runs one heavy command at a time through a lock folder under `~/.local/state/roadmap-supervisor/`. `supervisor-check.sh accept` runs its test command through it.
- `preflight` prints the machine and a parallel cap computed from memory. `resume` prints a `load:` line and forbids a new session when it is HIGH.
- The brief template, "Parallel runs" in SKILL.md, the Start steps and the Advance rule in the monitoring reference carry the rule at their step. Lessons row L12 and the eval scenario `high-load-no-new-session` tie it to proofs.

## What I got wrong first

- The first version of the lock was not safe. An independent review showed that a wrapper killed with TERM or HUP released the lock while the command it had started kept running, and that an unwritable lock folder made the wrapper loop without ever reaching its timeout. I had tested the interrupt case only with a command that was the wrapper's direct child, so the test passed while the bug existed.
- The fix: stop the whole process tree on a signal, record the command's PID in the owner file so the lock stays held while that command lives, exit 73 at once when the lock cannot be created, and let only the holder of a takeover folder remove a stale lock.
- My first eval fixture merged only half of milestone M2. The opus run rejected the report for that reason, correctly, and the scenario failed for a cause that had nothing to do with load. The fixture now delivers the whole milestone.

## Decision

The operator had chosen "1-minute load above twice the cores" pending a measurement. One creels test run, already limited to one package at a time, measured 1.8 to 5.2 times the cores on this 10-core machine; the incident was 7.6. The operator then chose six times the cores, or free memory below 10 percent. The margin is narrow on both sides. Details: `plans/261202-0917-roadmap-supervisor-machine-resources/reports/load-baseline.md`.

## Evidence

- All script tests and `tests/test-install.sh` pass.
- `run.sh high-load-no-new-session --model opus --model sonnet` printed PASS for both, and FAIL with `--dry`. A control run on a calm machine opened a session, so the grader does tell the two cases apart.
- The eval ran with a load of 30 on 8 cores, before the threshold changed. After the change the fixture uses 60; only `--dry` was rerun.

## Next steps

- Push the branch and open a pull request when the operator asks.
- Running supervisors have no `heavy-run.sh` path in Config; their next `resume` asks them to run `preflight` and record it.
- Not done: an idle baseline, a check against PID reuse, and a shorter lock wait for `accept` (it can wait up to 30 minutes behind a worker's run).

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
