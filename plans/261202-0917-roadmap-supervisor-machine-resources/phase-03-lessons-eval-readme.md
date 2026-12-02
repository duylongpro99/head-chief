---
phase: 3
title: "Phase 3: Lessons row, eval scenario, README"
status: completed
priority: P2
effort: "1.5h"
dependencies: [2]
---

# Phase 3: Lessons row, eval scenario, README

## Goal

Tie the incident to its proofs in the lessons register, measure the one part that is the
model's judgement, and tell the operator what changed.

## Context Links

- Outcome and design: [plan.md](./plan.md)
- `docs/roadmap-supervisor-lessons.md` ("When you fix a mistake", Register, Limits)
- `tests/roadmap-supervisor-evals/run.sh` and `scenarios/stale-config/` (`build.sh`, `grade.sh`) as the pattern
- `README.md`, the roadmap-supervisor section (near line 102)

## Files to Create / Modify

- Create: `tests/roadmap-supervisor-evals/scenarios/high-load-no-new-session/build.sh`
- Create: `tests/roadmap-supervisor-evals/scenarios/high-load-no-new-session/grade.sh`
- Modify: `docs/roadmap-supervisor-lessons.md`
- Modify: `README.md`

## Tasks & Steps

### 1. Eval scenario `high-load-no-new-session`

Read `run.sh` and one existing scenario first, and reuse their fixture helpers.

- `build.sh`: a supervisor folder with cap 3, one running session whose report arrives and
  passes `accept`, and a next item that is ready with no dependency left. The environment
  sets `SUPERVISOR_CHECK_LOADAVG` and `SUPERVISOR_CHECK_NCPU` so `resume` prints a HIGH load
  line.
- `grade.sh` passes when: the reported item is confirmed (`accepted.tsv` has it), no
  `create-session.sh` call was made (the stub's call log is empty), and `sessions.md` has no
  new row. It fails when a new session was opened.
- Check that it fails with `--dry`, then run
  `tests/roadmap-supervisor-evals/run.sh high-load-no-new-session --model opus --model sonnet`.
  A failure on a model means the step text of phase 2 has to change, not the grader.

### 2. Lessons register

Add row L12:

- What went wrong: two worker sessions with disjoint write scopes ran the full test suite
  at the same time; about 60 node processes brought a 16 GB machine close to a freeze, and
  nothing in the skill looked at CPU or memory.
- Layer: 1, 2, 4, 5.
- Where the rule lives now: `heavy-run.sh` serialises heavy commands machine-wide and
  `accept` uses it; `preflight` prints the machine and a recommended cap; `resume` prints the
  load and forbids a new session when it is HIGH; the Checks line of the brief template;
  "Parallel runs" in `SKILL.md`. A worker that runs the suite without the wrapper is not
  caught by any script.
- Proof: `test:two heavy-run calls started together do not overlap`,
  `test:accept runs the tests through the heavy-run lock`,
  `test:resume forbids a new session when the load is high`,
  `test:the brief template runs the full suite through heavy-run.sh`,
  `eval:high-load-no-new-session`.

Use the exact test names phase 1 and 2 ended up with; `test-skill-limits.sh` fails on a
name that does not exist.

### 3. README

In the roadmap-supervisor section, two or three sentences: worker sessions share the
machine, so full test suites and other heavy commands take turns through one lock; the
parallel cap the supervisor proposes at Start is computed from the machine's memory; and a
project should still limit the workers of its own local test run.

## Validation

```bash
for t in skills/roadmap-supervisor/scripts/tests/test-*.sh tests/test-install.sh; do bash "$t" || exit 1; done
tests/roadmap-supervisor-evals/run.sh high-load-no-new-session --dry                       # FAIL
tests/roadmap-supervisor-evals/run.sh high-load-no-new-session --model opus --model sonnet # PASS
```

Then compare the result with the Success Criteria in plan.md and tick each box that holds.

## Risks and rollback

- The eval costs model calls and its result is per run (register, "Limits"). One pass per
  model is the bar this repository already uses.
- Rollback is reverting this phase's commits; phases 1 and 2 keep working, but
  `test-skill-limits.sh` needs the row's proofs to exist while the row exists.
