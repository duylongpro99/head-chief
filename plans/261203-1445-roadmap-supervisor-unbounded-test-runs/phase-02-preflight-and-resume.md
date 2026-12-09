---
phase: 2
title: "Phase 2: Preflight sandbox check, swap and reboot in resume"
status: done
priority: P1
effort: "2h"
dependencies: []
---

# Phase 2: Preflight sandbox check, swap and reboot in resume

## Goal

Catch at Start that workers will not be able to run `heavy-run.sh` or the test command, and
make `resume` see swap pressure and a reboot, so the supervisor does not send `continue`
into the same crash.

## Context Links

- Outcome and design: [plan.md](./plan.md)
- `skills/roadmap-supervisor/scripts/supervisor-check.sh`: `cmd_preflight` (line 144), `memfree_pct` (line 138), the load line in `cmd_resume` (lines 237-245), `HIGH_LOAD_PER_CORE` (line 75)
- `skills/roadmap-supervisor/scripts/tests/test-supervisor-check.sh` (throwaway repo, env overrides)
- Claude Code settings docs: the `sandbox` section (filesystem read deny/allow lists, `additionalDirectories`). Check the exact key names before coding.

## Files to Modify

- `skills/roadmap-supervisor/scripts/supervisor-check.sh`
- `skills/roadmap-supervisor/scripts/tests/test-supervisor-check.sh`

## Steps

### Preflight

1. Add `sandbox_check` (a small `python3 -I` block, JSON parsing only). It merges the
   sandbox settings of `<project>/.claude/settings.json`, `<project>/.claude/settings.local.json`
   and `~/.claude/settings.json`. When the sandbox is on:
   - For the skill's script folder: when a deny-read entry covers it (after `~` expansion and
     prefix matching) and no allow-read or additional directory covers it, print
     `FAIL: worker sessions cannot read <dir> under the project sandbox (denyRead <entry>)`
     and the two fixes: add the folder to the allow list or `additionalDirectories`, or copy
     the skill into `<project>/.claude/skills/`.
   - For the test command from `--test` (or Config, when setup ran): resolve its first
     program with `command -v` (`npm`, `pnpm`, `npx`); when its real path is denied the same
     way, print the same kind of FAIL naming the program.
   - The guard hook (phase 1): when the project's `.claude/settings.local.json` (or
     `.claude/settings.json`) has no `PreToolUse` entry naming `test-run-guard.py`, print
     `WARN: test-run guard hook not installed; see references/test-run-guard.md` (not a FAIL).
2. Preflight takes `--test '<cmd>'` optionally, so Start can pass it before setup.
3. Overrides for tests: `SUPERVISOR_CHECK_HOME` for the user settings path.

### Resume

4. `swap_used_pct`: override `SUPERVISOR_CHECK_SWAP_USED_PCT`; macOS parses
   `sysctl -n vm.swapusage` (`total = …M used = …M`); Linux uses `SwapTotal`/`SwapFree`.
   No swap or unreadable: prints nothing and never counts as high.
5. `HIGH_SWAP_USED_PCT=80`. The load line becomes
   `load: X on N cores, memory free F%, swap used S%`, HIGH when any of the three is past
   its threshold. The HIGH DO line adds: "send no `continue` and no test command to any
   session this turn".
6. `boot_time`: override `SUPERVISOR_CHECK_BOOTTIME`; macOS `sysctl -n kern.boottime`
   (`sec = N`); Linux `btime` from `/proc/stat`. Store it in `.check/boot-time`. When the
   stored value exists and differs, add a DO line once: "The machine restarted since the last
   wake-up. Before telling any session to continue, check this load line is not HIGH, and
   tell each worker not to re-run the test or heavy command it was running until you confirm
   it is safe." Then store the new value.
7. Update the usage comment at the top of the script.

## Tests (add to `test-supervisor-check.sh`)

- `preflight fails when the project sandbox denies the skill folder` (temp project with
  `.claude/settings.json` denying a temp home that holds the skill copy) and prints the fix.
- `preflight passes when the skill folder is in the sandbox allow list`.
- `preflight fails when the test command's program is under a denied folder`.
- `preflight warns when the test-run guard hook is not installed`.
- `resume marks HIGH when swap is above 80 percent used`.
- `resume tells the supervisor about a reboot once` (two runs with a changed boot time,
  then a third with the same value prints no reboot line).

## Validation

`bash skills/roadmap-supervisor/scripts/tests/test-supervisor-check.sh` passes; run
`supervisor-check.sh preflight` and `resume` once on this machine and read the real lines.

## Risk and rollback

- A wrong key name would make the sandbox check silent. The docs check in the context links
  and the temp-project tests guard that. Rollback: revert the commit; no state format
  changes except the new `.check/boot-time` file, which older code ignores.
