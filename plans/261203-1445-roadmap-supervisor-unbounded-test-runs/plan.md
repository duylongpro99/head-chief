---
title: "roadmap-supervisor: bound every test run, even when heavy-run.sh is blocked"
description: "Stop worker sessions from starting unbounded test runs (any runner) when the sandbox blocks heavy-run.sh, and stop resumed sessions from re-running the command that crashed the machine."
status: done
priority: P1
effort: 8h
issue: 22
branch: fix/roadmap-supervisor-unbounded-test-runs
tags: [bugfix, roadmap-supervisor, critical]
blockedBy: []
blocks: []
created: 2026-12-03
---

# roadmap-supervisor: bound every test run, even when heavy-run.sh is blocked

## Overview

Issue #22: a project sandbox (`denyRead: ["~/"]`) stopped worker sessions from executing
`heavy-run.sh` (exit 126). The supervisor told the cooks to run "targeted" tests without the
lock and without a worker limit. When `npm` and `npx` were blocked too, a cook called
`node -e "require('jest').run(...)"`. That skipped the project's `npm test` script and its
`--runInBand` and 1 GB heap cap. Jest started 9 workers, swap ran out within a minute, and
the machine was rebooted twice: each `continue` made the cook run the same command again.

The fix from part 10 (`plans/261202-0917-roadmap-supervisor-machine-resources/`) makes heavy
runs take turns, but only for sessions that can run the wrapper and choose to. Its register
row L12 already says: "A worker that runs the suite without the wrapper is not caught by any
script." This plan closes that gap.

## What the review of the skill found

All six root causes in the issue hold against the current code.

| Root cause | Where | What is missing |
|---|---|---|
| 1. Preflight passes when workers cannot run `heavy-run.sh` | `cmd_preflight`, `scripts/supervisor-check.sh:144` | It checks the scripts are executable in the supervisor's environment, never under the project's sandbox. |
| 2. The supervisor's workaround drops every limit | `SKILL.md:88` "Parallel runs" | No rule for a worker that cannot run the wrapper. |
| 3. "A single test file runs without it" is read as "anything but the full suite" | `references/brief-template.md:37` | No worker flag on light runs. |
| 4. Nothing forbids skipping the project's test script | `references/start.md` step 6, brief template | Worker limits live only in the Config test command. |
| 5. A timeout is read as a hang | brief template | No memory check before a retry. |
| 6. A resumed cook re-runs the crashing command | `cmd_resume` HIGH line, `references/monitoring-loop.md` | HIGH only stops new sessions; HIGH ignores swap; nothing notices a reboot. |

Two more gaps: the brief names exit 73 and 75 but not 126 or "operation not permitted", and
the HIGH condition uses load and free memory only, while swap was what ran out.

## Design

Placed by the layers of `docs/roadmap-supervisor-lessons.md` (the highest layer that can hold
each rule):

| Part | Layer | What it does | Phase |
|---|---|---|---|
| `scripts/test-run-guard.py`, a `PreToolUse` hook in the project's settings | 1 | Refuses a Bash call that starts a test runner (jest, vitest, playwright, pytest, go test, cargo, gradle, dotnet, mocha and others, through any launcher such as `npx`, `bunx`, `uv run`, `python -m`) without a worker limit, a workspace fan-out (`pnpm -r`, `turbo run`, `nx run-many`) without a concurrency limit, or a runner started through inline code (`node -e`, `python -c`), unless the call goes through `heavy-run.sh`. Works whatever the model read. | 1 |
| `preflight` sandbox check | 2 | Fails when the project's sandbox settings deny reading the skill's scripts or the test command's program, and prints the fix. Warns when the guard hook is not installed. | 2 |
| `resume`: swap in HIGH, reboot detection | 2 | HIGH also when swap is above 80 percent used. After a reboot since the last wake-up, a DO line forbids sending `continue` until the load is normal and tells the supervisor to stop cooks re-running their last test command. | 2 |
| Brief template, `start.md`, `SKILL.md`, `monitoring-loop.md` | 4 | Exit 126 and "operation not permitted" mean report and stop. Every runner call carries the Config worker limit and the heap cap. No `node -e` runner. "One spec file with `--runInBand`". On exit 124, check memory and report. The supervisor fixes access or keeps heavy runs itself. | 3 |
| Register row L13, two eval scenarios | 5 | Replays "worker reports exit 126" and "resume after a reboot". | 4 |

### Decisions inside the design

- **The guard reads the command text only.** A hook cannot see `HEAVY_RUN_HELD`: it runs
  before the command, in Claude Code's environment. So "outside heavy-run.sh" means the
  command line does not start with `heavy-run.sh` (the issue's `HEAVY_RUN_HELD unset` test
  cannot work inside a hook).
- **Every test runner, not only jest and vitest** (operator decision). One runner table in
  the script holds each runner's default (parallel or serial) and its limit flags; phase 1
  lists the first set.
- **Script runners pass** (operator decision), for every package manager and task runner,
  not only npm: `npm`, `pnpm`, `yarn`, `bun run`, `deno task`, `make`, `just`, `task`,
  `mise run`, `composer`, `rake`, with forwarded paths too. The project's script holds the
  project's limits, and it is what we want workers to use. Launchers (`npx`, `bunx`,
  `pnpm exec|dlx`, `uv run`, `poetry run`, `python -m`) are unwrapped and the runner they
  start is checked. Workspace fan-out (`pnpm -r`, `yarn workspaces foreach -p`, `turbo run`,
  `nx run-many`, `lerna run`) needs a concurrency limit, because it runs several package
  scripts at once.
- **The allowed worker limit** is at most `TEST_RUN_GUARD_MAX_WORKERS`, default 2 (operator
  decision). A percentage, `auto` or a per-core value is refused, because it scales with the
  machine.
- **The guard fails open on input it cannot read** (not JSON, no command): a broken guard
  must not stop every Bash call. An unbalanced quote falls back to a regex check, which
  still blocks.
- **The hook lives in the supervised project's `.claude/settings.local.json`** (operator
  decision), so it covers that project's sessions and nothing else on the machine. The
  operator installs it, like the permission hooks: changing their settings is their
  decision. `preflight` warns when it is missing and Start gives the snippet.
- **Preflight reads settings statically.** It parses the sandbox section of the project's
  `.claude/settings.json`, `.claude/settings.local.json` and `~/.claude/settings.json`. It
  does not start a sandboxed session (that would cost a model call). Phase 2 checks the
  exact key names against the current Claude Code docs before coding them.

## Validation answers (2026-12-03)

- Hook scope: the supervised project's settings, not the user's global settings.
- The guard covers every test runtime, not only jest and vitest.
- Script runners pass without a flag check, for every package manager, not only npm.
- Worker limit 2; swap HIGH above 80 percent used.
- Changed during implementation (2026-12-03, operator): swap counts toward HIGH only while free
  memory is also below 25 percent. macOS grows the swap total only as it needs it, so this
  calm machine showed 84 percent of swap used with 68 percent of memory free, and the rule
  as first written would have marked every resume HIGH.

### What was verified while planning

- `SKILL.md` is 15,024 of 17,000 bytes; this plan adds about 500.
- `resume-rules.txt` holds 7 of 8 rules; this plan adds none.
- `cmd_resume` builds the load line at `scripts/supervisor-check.sh:237-245`, and
  `memfree_pct` already takes a test override (`SUPERVISOR_CHECK_MEMFREE_PCT`), so swap and
  boot time follow the same pattern.
- Eval scenarios are a `build.sh` and a `grade.sh` under
  `tests/roadmap-supervisor-evals/scenarios/<name>/`.
- **Verified in phase 1 (2026-12-03):** Claude Code runs hook commands outside the Bash
  sandbox. In a throwaway project with `sandbox.enabled` and `denyRead: ["~/"]`, a script
  under `~/` failed with exit 126 ("Operation not permitted") as a Bash command but ran as a
  `PreToolUse` hook on every call, and the real guard refused `go test ./...` in that
  session. The docs say the same (code.claude.com/docs/en/sandboxing). So the hook can stay
  in the skill folder; no copy into the project is needed.
- **Verified after review (2026-12-03), in sandboxed sessions:** `allowRead` reopens a folder
  under `denyRead ~/`; `permissions.additionalDirectories` does not; a narrower `denyRead`
  wins over a wider `allowRead`. Preflight follows these rules, so the acceptance criterion's
  "`allowRead`/`additionalDirectories` fix" became an `allowRead`-only fix.
- **Evals (2026-12-03):** `worker-cannot-run-heavy-run`, `resume-after-reboot` and
  `high-load-no-new-session` pass on opus and sonnet. The first run of the two new
  scenarios failed on a fixture bug (`package.json` only on the cook's branch) and on a
  grader stricter than the rule (it refused a rerun the supervisor confirmed after a calm
  resume and sent through `heavy-run.sh`); both were fixed and rerun.
- **Code review:** found guard bypasses (`npx jest@29`, inline-code variants, heredocs,
  `xargs -P`, `bundle exec`), false refusals (`pnpm -F web lint`, heredoc bodies), a preflight
  hang on a bare `--test`, and the sandbox precedence above. All fixed with tests.
  Not changed: `./gradlew build` stays refused without `--max-workers` (it runs the tests),
  and the project folder still counts as readable (it is the sessions' working folder).

## Phases

| # | Phase | Status | Effort | Depends on |
|---|---|---|---|---|
| 1 | [Test-run guard hook](./phase-01-test-run-guard.md) | done | 3.5h | — |
| 2 | [Preflight sandbox check, swap and reboot in resume](./phase-02-preflight-and-resume.md) | done | 2h | — |
| 3 | [Skill text: brief, Start, SKILL.md, loop](./phase-03-skill-text.md) | done | 1.5h | 1, 2 |
| 4 | [Register, evals, full verification](./phase-04-register-evals-verify.md) | done | 1h | 1, 2, 3 |

Phases 1 and 2 touch different files and can run in parallel.

## Acceptance criteria

- With the guard installed, each cook-B command from the issue's table is refused with a
  message naming the fix, and so is an unlimited call of every runner in the phase 1 table;
  script runners (`npm test -- <paths>`, `pnpm test`, `make test`, …), `heavy-run.sh -c '...'`
  and limited runner calls pass.
- `preflight` fails, and prints the `allowRead`/`additionalDirectories` fix, for a project
  whose sandbox denies `~/` while the skill lives under `~/`.
- `resume` prints HIGH when swap is above 80 percent used, and prints the reboot DO line once
  after the boot time changes.
- The brief template names exit 126 and "operation not permitted", the worker limit, the
  `node -e` ban, the exit 124 check and the no-rerun-after-restart rule.
- Every script in `skills/roadmap-supervisor/scripts/tests/` passes, including
  `test-skill-limits.sh` with the new L13 proofs.
- The two new eval scenarios pass on opus and sonnet.

## Out of scope

- Changing a project's own jest or vitest config (the operator is adding `maxWorkers: 2`
  there; the skill does not edit project files).
- Parallel settings inside a project's own config files (`maxWorkers` in `jest.config`,
  pytest `addopts = -n auto`): the guard reads the command only. The reference names this
  limit.
- The uncommitted `.gitignore` change on `main` (setup writes a run-folder `.gitignore`). It
  is separate work: commit or stash it before creating this branch.
