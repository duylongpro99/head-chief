---
phase: 3
title: "Phase 3: Skill text: brief, Start, SKILL.md, loop"
status: done
priority: P1
effort: "1.5h"
dependencies: [1, 2]
---

# Phase 3: Skill text: brief, Start, SKILL.md, loop

## Goal

Put each rule at the step where the mistake happened (layer 4), for the cases no script can
stop: a model choosing a workaround, guessing a hang, or resuming into a crash.

## Context Links

- Outcome and design: [plan.md](./plan.md)
- `skills/roadmap-supervisor/references/brief-template.md`, "Checks" (lines 33-40)
- `skills/roadmap-supervisor/references/start.md`, steps 4 and 6 and the Config part of step 8
- `skills/roadmap-supervisor/SKILL.md`, "Parallel runs" (line 88) and the references list (line 156 on)
- `skills/roadmap-supervisor/references/monitoring-loop.md`, the session table, "Gone, or cannot continue" (line 131), wake-up step 5
- `skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh` (byte and rule limits)

## Files to Modify

- `skills/roadmap-supervisor/references/brief-template.md`
- `skills/roadmap-supervisor/references/start.md`
- `skills/roadmap-supervisor/SKILL.md`
- `skills/roadmap-supervisor/references/monitoring-loop.md`

## Steps

1. **Brief template, Checks.** Replace the "single test file" sentence and extend the list:
   - Every test runner call (jest, vitest, pytest, go test, cargo, playwright, any runner),
     targeted ones too, carries `<worker limit from Config>` and keeps the project's heap cap.
     Prefer the project's script through its package manager or task runner
     (`npm test -- <paths>`, `pnpm test`, `make test`).
   - One spec file may run without the lock, with the runner's single-worker flag
     (`--runInBand` for jest). Anything wider goes through `heavy-run.sh`.
   - Never start a runner through inline code (`node -e`, `python -c`) or a hand-built command
     that skips the project's test script.
   - Exit 126, 75 or 73, or "operation not permitted" on the wrapper, a package manager or a
     launcher: report it and stop. Do not work around it.
   - Exit 124 or a run that seems hung: check `memory_pressure`, `sysctl vm.swapusage` and
     `<heavy-run.sh> --holder`, report what they show, and do not rerun.
   - After a restart or a `continue`, do not re-run the test or heavy command you were
     running until the supervisor confirms it is safe.
2. **Start.** Step 4: a sandbox FAIL from preflight is fixed (operator action) before any
   session opens; a guard WARN becomes an operator action to add the hook to the project's
   `.claude/settings.local.json`, with the snippet from `references/test-run-guard.md`. Step 6: record a Config line "Test limits": the worker
   flag and heap cap the project's test script uses (default `--runInBand` when it has none).
   Step 8: add "Test limits" to the Config list.
3. **SKILL.md, "Parallel runs".** One sentence: when a worker cannot run `heavy-run.sh` or the
   test command, fix the access with the operator or run those commands yourself; every test
   command you send a worker is written out in full with the Config test limits. Add
   `references/test-run-guard.md` to the references list. Keep the file under 17,000 bytes.
4. **Monitoring loop.** In "Gone, or cannot continue" and wherever a session is resumed or
   sent `continue`: run `resume` first; with a HIGH or reboot line, wait and tell the operator.
   Add a table row: "A worker reports exit 126 or operation not permitted" → fix access or
   take the heavy run; never reply with a lighter command without limits.

## Validation

- `bash skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh` passes.
- Add to `test-skill-limits.sh`: `the brief template names exit 126 and the node -e ban` and
  `the brief template asks for the worker limit on every runner call` (grep checks, like the
  existing heavy-run check).

## Risk and rollback

Text only. A rule that is too strict shows up as workers reporting instead of testing, which
the supervisor can answer. Rollback: revert the commit.
