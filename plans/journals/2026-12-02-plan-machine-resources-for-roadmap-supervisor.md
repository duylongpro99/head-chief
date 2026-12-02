---
title: "Plan: machine resources for roadmap-supervisor"
date: 2026-12-02
summary: "Planned a lock for heavy commands, a parallel cap recommended from the machine and a load line on resume, after two parallel worker sessions nearly froze the operator's machine."
---

# Plan: machine resources for roadmap-supervisor

## What happened

The supervisor of the creels repository reported that two worker sessions with disjoint write scopes ran the full test suite at the same time. The 1-minute load reached about 76 on 10 cores and the 16 GB machine ran out of memory and swap. A review of the skill showed that nothing in it considers CPU or memory: "Parallel runs" looks only at write scopes, Start recommends a constant cap of 3, the brief template sets no limit on test runs, and the wake-up steps never read the load. The review also found that `supervisor-check.sh accept` runs the test command itself, so the supervisor is one more heavy runner.

## Decision

- The rule is not written as a "gotcha". `test-skill-limits.sh` forbids that section, and the lessons register asks for the highest layer that can hold a rule.
- The main fix is a script, `heavy-run.sh`, that runs a command while holding one machine-wide lock. Workers run the full suite through it, and `accept` does the same.
- `preflight` prints cores, memory and a recommended parallel cap; `resume` prints the load and forbids a new session when it is high. This uses no slot of `resume-rules.txt`.
- How many workers one test run uses stays the project's setting. The skill only makes heavy runs take turns.
- High load never stops a running session.

## Next steps

- The operator answers the five validation questions in `plans/261202-0917-roadmap-supervisor-machine-resources/plan.md`, then the plan is executed in three phases.
- Phase 1 measures the load of normal work before the high-load threshold is fixed; that number is not known yet.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
