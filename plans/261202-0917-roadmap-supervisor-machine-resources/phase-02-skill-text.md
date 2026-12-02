---
phase: 2
title: "Phase 2: Skill text at the steps"
status: completed
priority: P1
effort: "1.5h"
dependencies: [1]
---

# Phase 2: Skill text at the steps

## Goal

Say the rule once at each step where the mistake happens, pointing at the scripts of
phase 1. No Gotchas section and no new resume rule.

## Context Links

- Outcome and design: [plan.md](./plan.md)
- `skills/roadmap-supervisor/SKILL.md` ("One session, one job", Resources)
- `skills/roadmap-supervisor/references/start.md` (steps 4, 6, 8, 14)
- `skills/roadmap-supervisor/references/brief-template.md` (Context, Checks, Rules)
- `skills/roadmap-supervisor/references/monitoring-loop.md` (wake-up step 5)
- `skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh`

## Files to Create / Modify

- Modify: `skills/roadmap-supervisor/SKILL.md`
- Modify: `skills/roadmap-supervisor/references/start.md`
- Modify: `skills/roadmap-supervisor/references/brief-template.md`
- Modify: `skills/roadmap-supervisor/references/monitoring-loop.md`
- Modify: `skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh`

## Tasks & Steps

### 1. `SKILL.md`

- "Parallel runs": add that disjoint write scopes do not mean spare CPU or memory, that every
  heavy command (Config, "Heavy commands") runs through `heavy-run.sh` so only one runs on
  the machine at a time, and that no session is opened in a turn where `resume` printed a
  HIGH load line.
- The opening paragraph that lists the scripts whose paths come from `state.md`: add
  `heavy-run.sh`.
- Resources: one line for `scripts/heavy-run.sh`.
- Keep the file at most 17,000 bytes (14,542 today).

### 2. `references/start.md`

- Step 4: "the five absolute script paths", and keep the `Machine` line preflight printed.
- Step 6: the baseline test run goes through `heavy-run.sh`. When the project docs give a
  way to limit the workers of a local test run (an environment variable or a flag), note it
  as the test command's prefix.
- Step 8, Config: add the machine line (cores, memory), the `heavy-run.sh` path, and "Heavy
  commands": the test command, plus any full build or end-to-end command the project docs
  name.
- Step 14: replace "(recommend 3)" with "recommend the cap preflight printed, and say which
  machine it was computed from".

### 3. `references/brief-template.md`

- Context: after "Running in parallel", one line: other sessions share this machine.
- Checks: the full suite line becomes
  `<heavy-run.sh> -c '<test command with its env prefix>'`, with the sentence: "Run the full
  suite and every other heavy command (<list from Config>) only this way: it waits while
  another session's heavy run is going. A single test file runs without it. If it gives up
  waiting, report it; do not run the command bare."
- Rules: next to "Stop every process you start", add "Start no second heavy command while
  one of yours is running."
- The sentence at the top ("grep it for the commands it must contain before dispatching")
  already makes the supervisor check a brief for `heavy-run.sh`; name it there as one of
  those commands.

### 4. `references/monitoring-loop.md`

Wake-up step 5, where "Advance" is defined: add the second condition, "and `resume` printed
no HIGH load line in this turn". One more sentence: when the load line was HIGH on two
fallback wake-ups in a row, tell the operator in chat which sessions are running and what
the load line says; stop no session for it.

### 5. `test-skill-limits.sh`

Add two checks:

- "the brief template runs the full suite through heavy-run.sh": `grep` for `heavy-run.sh`
  inside the Checks block of `references/brief-template.md`.
- "the Parallel runs rule names heavy-run.sh": `grep` in the "Parallel runs" bullet of
  `SKILL.md`.

## Validation

```bash
for t in skills/roadmap-supervisor/scripts/tests/test-*.sh tests/test-install.sh; do bash "$t" || exit 1; done
wc -c skills/roadmap-supervisor/SKILL.md   # at most 17000
```

Read each changed step once more against the scripts: every path, flag and output word the
text names (`HIGH`, `Machine:`, `heavy-run.sh -c`) must match what phase 1 built.

## Risks and rollback

- Text that names an output the script does not print sends the supervisor looking for
  something that never comes. The read-back above is the check. Rollback is reverting this
  phase's commit; the scripts of phase 1 work without it.
