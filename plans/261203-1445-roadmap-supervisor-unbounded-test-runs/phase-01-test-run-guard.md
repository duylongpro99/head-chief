---
phase: 1
title: "Phase 1: Test-run guard hook"
status: done
priority: P1
effort: "3.5h"
dependencies: []
---

# Phase 1: Test-run guard hook

## Goal

Make an unbounded test run impossible in a supervised project where the hook is installed,
whatever the model read or improvised. It covers every common test runner, not only jest
and vitest, and every common way of launching one. This is the layer 1 fix the issue's
"optional hard guard" asks for.

## Context Links

- Outcome and design: [plan.md](./plan.md)
- Issue #22, the "Every jest call from cook-B" table (the commands the tests must refuse)
- `skills/roadmap-supervisor/scripts/permission-suggest.py` (an existing hook script: `python3 -I`, reads the hook JSON from stdin)
- `skills/roadmap-supervisor/references/permission-suggestions.md` (how an operator-installed hook is documented)
- Claude Code hooks docs: `PreToolUse` input (`tool_name`, `tool_input.command`) and blocking (exit 2, reason on stderr). Check the current docs before coding.

## Files to Create / Modify

- Create: `skills/roadmap-supervisor/scripts/test-run-guard.py`
- Create: `skills/roadmap-supervisor/scripts/tests/test-test-run-guard.sh`
- Create: `skills/roadmap-supervisor/references/test-run-guard.md` (setup snippet, what it checks, limits)

## Where it is installed

In the supervised project's `.claude/settings.local.json` (the operator's decision; the
operator chose project scope). It then covers the worker sessions of that project and the
supervisor's own commands there, and nothing else on the machine. Start (phase 3) gives the
operator the snippet; `preflight` (phase 2) warns when it is missing.

## Behaviour

1. Read the hook JSON from stdin. Not JSON, not `Bash`, or no command: exit 0.
2. Split the command into segments on `;`, `&&`, `||`, `|` and newlines (`shlex` with
   `punctuation_chars`; on a `ValueError`, fall back to a regex over the whole text that still
   catches the bypass patterns).
3. Strip the prefixes that do not change what runs: `env`, `VAR=value`, `timeout N`, `nohup`,
   `nice`, `time`, `cd x &&` (a separate segment).
4. A segment whose program is `heavy-run.sh` passes as a whole: the lock owns that run.
5. **Launchers** are unwrapped and the program they start is checked: `npx`, `bunx`,
   `pnpm exec|dlx`, `yarn exec|dlx`, `bun x`, `uv run`, `poetry run`, `pipenv run`,
   `pipx run`, `hatch run`, `pdm run`, `python -m <module>`, `node <path to a runner's bin>`.
6. **Script runners** pass, because the project's script holds the project's limits (operator
   decision): `npm test|run`, `pnpm test|run`, `yarn test|run|<script>`, `bun run|test` (when
   `bun test` is Bun's own runner, see the table), `deno task`, `make`, `just`, `task`,
   `mise run`, `composer test|run`, `rake`. Forwarded paths (`npm test -- <paths>`) pass too.
   The exception is **workspace fan-out**, which runs several package scripts at once, the
   pattern behind the part 10 incident: `pnpm -r|--recursive|--filter … test`,
   `yarn workspaces foreach`, `npm --workspaces|-ws`, `turbo run`, `nx run-many`,
   `lerna run`. It passes only with a concurrency at most the limit (`--workspace-concurrency=N`,
   `-j N`, `--concurrency=N`, `--parallel=N`), or without a parallel flag where the tool is
   serial by default (`npm -ws`, `yarn workspaces foreach` without `-p`).
7. **Bypass**: inline code that calls a runner's API is always refused: `node -e|--eval|-p|--print`
   mentioning `require('jest')`, `@jest/core`, `vitest`, `startVitest`, `mocha`,
   `@playwright/test`; `python -c` mentioning `pytest.main`, `unittest.main`; `ruby -e`
   requiring `rspec`.
8. **Runner calls** are checked against one table in the script (`RUNNERS`), so adding a runner
   is one entry. Two kinds:
   - *Parallel by default*: refused unless a limit flag at most the limit is present.
   - *Serial by default*: passes unless a parallel flag above the limit (or `auto`, a
     percentage, or "all cores") is present.

   | Runner | Kind | Accepted limit |
   |---|---|---|
   | jest | parallel | `--runInBand`, `-i`, `--maxWorkers=N`, `-w N` |
   | vitest | parallel | `--maxWorkers=N`, `--no-file-parallelism`, `--fileParallelism=false` |
   | playwright test | parallel | `--workers=N`, `-j N` |
   | bun test | serial (checked: Bun 1.4 runs one process unless `--parallel`; `--max-concurrency` limits concurrent tests inside it) | refused with a bare `--parallel`; `--parallel=N` passes |
   | go test | parallel | `-p N` (packages at once) |
   | cargo test | parallel | `--test-threads=N` after `--`, and `-j N` for the build |
   | cargo nextest run | parallel | `-j N`, `--test-threads=N` |
   | gradle / gradlew test | parallel | `--max-workers=N` |
   | dotnet test | parallel | `-m:N`, `--maxcpucount:N` |
   | mocha | serial | refused with `--parallel` unless `--jobs N` / `-j N` |
   | pytest | serial | refused with `-n auto|logical` or `-n N`, `--numprocesses N` above the limit |
   | mvn test | serial | refused with `-T` above the limit, or `-T 1C`-style per-core values |
   | rspec, parallel_rspec, parallel_test | serial (parallel_* parallel) | `-n N` |
   | node --test | parallel | `--test-concurrency=N` |

   N must be a whole number from 1 to `TEST_RUN_GUARD_MAX_WORKERS` (default 2).
9. Refusal: exit 2, one stderr message: which runner, which limit flag fixes it (from the
   table), "or run it through heavy-run.sh", and "never start a test runner through inline
   code; if the runner or package manager is blocked, report it to the supervisor".

## Steps

1. **Check the sandbox question first.** In a throwaway project with sandbox on and
   `denyRead: ["~/"]`, install a hook that writes a file, start a session, run one Bash
   call. Record whether a hook stored under `~/` runs. If it does not, the install doc tells
   the operator to copy the script into the project (`.claude/hooks/test-run-guard.py`) and
   `preflight` (phase 2) checks that copy instead. Write the result into `plan.md`,
   "What was verified".
2. Check the limit flags in the table against each runner's current docs (Bun, node --test,
   dotnet and nextest in particular) and fix the table before coding.
3. Write the tests first, then the script.
4. Write `references/test-run-guard.md`: the snippet for the project's
   `.claude/settings.local.json`, the env variable, the runner table, what passes, and the
   limits (a runner started by a custom binary name, from inside another program, or a
   parallel setting in the project's own config file such as pytest `addopts = -n auto`, is
   not seen).

## Tests (`test-test-run-guard.sh`, same harness style as the other tests)

Refused:
- Every cook-B command in the issue: `npx jest src/a src/b.spec.ts`,
  `node -e "require('jest').run(process.argv.slice(1))" -- src/a`,
  `timeout 400 node -e "require('jest').run(...)" -- --forceExit --testMatch '**/*.spec.ts' a b c d`
- `cd svc && npx jest --maxWorkers=50% src`, `jest -w 8 src`, `echo ok && npx jest src`
- `pnpm vitest run`, `yarn dlx vitest`, `bunx vitest run`
- `npx playwright test`, `go test ./...`, `cargo test`, `./gradlew test`, `dotnet test`
- `uv run pytest -n auto`, `poetry run pytest -n 8`, `python -m pytest -n logical`
- `mocha --parallel`, `mvn -T 1C test`
- `python -c "import pytest; pytest.main(['-n','auto'])"`
- `pnpm -r test`, `turbo run test`, `nx run-many -t test --parallel=8`
- A command with an unbalanced quote that contains `require('jest')`

Passes:
- `npm test -- src/a src/b.spec.ts`, `pnpm test`, `yarn test src`, `bun run test`,
  `npm run test:cov`, `deno task test`, `make test`, `just test`, `composer test`
- `pnpm -r --workspace-concurrency=1 test`, `turbo run test --concurrency=2`, `npm -ws test`
- `/abs/heavy-run.sh -c 'NODE_OPTIONS=--max-old-space-size=1024 npx jest'`
- `npx jest --runInBand src/a.spec.ts`, `jest -i x.spec.ts`, `jest --maxWorkers=2 src`
- `vitest run --no-file-parallelism`, `npx playwright test --workers=1`, `go test -p 2 ./...`,
  `cargo test -j 2 -- --test-threads=2`, `./gradlew test --max-workers=2`, `pytest tests/`,
  `uv run pytest -n 2`, `mocha --parallel --jobs 2`
- `TEST_RUN_GUARD_MAX_WORKERS=4` with `jest -w 4`
- `grep -r jest src`, `cat jest.config.ts`, `git log --grep pytest` (not runner calls)
- Non-Bash tool input; input that is not JSON (exit 0)

## Validation

`bash skills/roadmap-supervisor/scripts/tests/test-test-run-guard.sh` passes; each refused case
exits 2 and prints a fix that names the runner's limit flag.

## Risk and rollback

- A false refusal blocks a worker. The message names the fix, and the operator can remove the
  hook entry. Rollback: delete the hook entry from the project settings; nothing else
  depends on it.
- A false pass leaves the old risk, which phase 3's text and phase 2's checks still cover.
- A wider runner table means more parsing to get wrong. Every row has at least one refused
  and one passing test.
