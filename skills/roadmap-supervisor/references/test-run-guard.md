# Test-run guard

`scripts/test-run-guard.py` is a `PreToolUse` hook that refuses a Bash call which starts a
test run without a worker limit. It reads only the command text, so it works whatever the
model read or improvised: in one run a worker whose `npm` and `npx` were blocked started
jest through `node -e "require('jest').run(...)"`, which dropped the project's
`--runInBand` and heap cap, and swap ran out within a minute.

## Setup (operator, once per supervised project)

When the skill is linked with head-chief's `install.sh --project`, the hook is added for you;
`install.sh --sync-settings` adds it to every registered repo. Otherwise the operator adds
the hook to the supervised project's `.claude/settings.local.json`:
changing their settings is their decision, not the supervisor's. It then covers every
session that starts in that project, workers and supervisor, and nothing else on the
machine. `supervisor-check.sh preflight` prints a WARN while it is missing.

```json
"hooks": {
  "PreToolUse": [{ "matcher": "Bash", "hooks": [{ "type": "command", "timeout": 5,
    "command": "python3 -I <skill-dir>/scripts/test-run-guard.py" }] }]
}
```

Merge it into the file's existing `hooks` object if there is one. The hook can stay under
`~/` even when the project's sandbox denies reading `~/`: Claude Code runs hooks outside
the Bash sandbox (checked in a sandboxed session with `denyRead: ["~/"]`: the script
failed with exit 126 as a Bash command but ran as a hook). A session that was already
open may need a restart to pick up the hook.

The limit is 2 workers. To change it, prefix the command:
`TEST_RUN_GUARD_MAX_WORKERS=3 python3 -I <skill-dir>/scripts/test-run-guard.py`.

## What it checks

The command is split on `;`, `&&`, `||`, `|`, `&`, `(`, `)` and newlines, also when they are
written together (`)&&`, `&& \` and a new line); `VAR=x`, `env`, `timeout`, `nice`, `nohup`,
`time`, `sudo`, `stdbuf`, `setsid`, `watch` and `cd` (its own segment) are skipped;
`sh -c '...'`, `env -S '...'`, `eval`, `$(...)`, backticks, `<(...)` and a heredoc fed to a
shell are checked inside. `bash <path>/heavy-run.sh -c '...'` passes like the wrapper itself. Other heredoc bodies (a file, a
commit message) are text, except code fed to `node`, `python`, `ruby`, `bun` or `deno` that
calls a runner's API. A version on the package name (`npx jest@29`) is the same runner.

| Call | Result |
|---|---|
| Anything through `heavy-run.sh` | passes: the lock owns that run, and its `--max-run` (60 minutes by default, exit 124) ends one that hangs |
| A project script: `npm test -- <paths>`, `npm run …`, `pnpm test`, `yarn test`, `bun run test`, `deno task`, `make`, `just`, `task`, `mise run`, `composer`, `rake` | passes: the script holds the project's limits |
| Workspace fan-out: `pnpm -r` or a `--filter` that selects several packages (a glob, `...`, `^`, or more than one), `yarn workspaces foreach -p` (also `-pA`, `-Apt`), `pnpm recursive`, `turbo run` without one concrete `--filter`, `nx run-many`/`affected`, `lerna run` | needs `--workspace-concurrency=N`, `-j N`, `--concurrency=N` or `--parallel=N` (N at most the limit); `npm -ws` and `yarn workspaces foreach` without `-p` are serial and pass; `bun --filter` with several packages, or `bun run --workspaces`, needs `--sequential` |
| A runner below, also through `npx`, `bunx`, `pnpm exec`/`dlx`, `yarn exec`/`dlx`, `npm exec`, `bun x`, `uv run`, `uvx`, `poetry run`, `pipenv run`, `pipx run`, `hatch run`, `pdm run`, `bundle exec`, `cross-env`, `dotenv`, `env-cmd`, `python -m`, `node <runner bin>`, `xargs` | checked against the table |
| `xargs -P N` or GNU `parallel` starting a runner or a project script | refused with more than the limit at once (`parallel` needs `-j N`) |
| A runner started from inline code: `node -e`/`--eval`/`-p`, `bun -e`, `deno eval`, `python -c`, `ruby -e` calling a runner's API (`require`, `import`, `from`, a subpath such as `jest-cli/bin/jest`), or a runner command in one of its strings (`execSync('npx jest')`) | always refused |

| Runner | By default | Accepted limit |
|---|---|---|
| jest | parallel | `--runInBand`, `-i`, `--maxWorkers=N`, `-w N` |
| vitest | parallel | `--no-file-parallelism`, `--fileParallelism=false`, `--maxWorkers=N` |
| playwright test | parallel | `--workers=N`, `-j N` |
| node --test | parallel | `--test-concurrency=N`, `--test-isolation=none` |
| go test | parallel | `-p N` (`-c` only compiles and passes) |
| cargo test | parallel | `-j N` and `-- --test-threads=N`, both |
| cargo nextest run | parallel | `-j N` or `--test-threads=N` |
| gradle, gradlew (test, check, build, `*Test` tasks) | parallel | `--max-workers=N` |
| dotnet test | parallel | `-m:N`, `--maxcpucount:N` |
| parallel_rspec, parallel_test | parallel | `-n N` |
| pytest | serial | refused with `-n`/`--numprocesses` above the limit, `auto` or `logical` |
| mocha | serial | refused with `--parallel` unless `--jobs N` |
| mvn | serial | refused with `-T` above the limit or a per-core value such as `1C` |
| bun test | serial | refused with a bare `--parallel`; `--parallel=N` passes |
| deno test | serial | refused with `--parallel` |

N is a whole number from 1 to the limit. A percentage, `auto` or a per-core value is
refused because it grows with the machine. Calls that only list or report pass: `--help`,
`-h`, `--version`, `--listTests`, `--showConfig`, `--clearCache`, `--collect-only`, `--co`,
`--list`, `-list` and `--no-run`.

A refusal exits 2 with one message that Claude shows the model: the runner, the flag that
fixes it, "or run the command through heavy-run.sh", and "if the runner or package manager
is blocked, report it to the supervisor".

## Limits

- A runner started under another name, from a script file or from inside another program
  is not seen, nor one behind a launcher the guard does not know (`tsx`, `yarn node`,
  `deno run npm:jest`, `watch`).
- Parallel settings in the project's own config files (`maxWorkers` in `jest.config`,
  pytest `addopts = -n auto`, a `test` script without `--runInBand`) are not seen: the
  guard trusts the project's script. Fix those in the project.
- Input it cannot read (not JSON, no command) passes, so a broken guard never blocks every
  Bash call. A command with an unbalanced quote is still refused when it calls a runner's
  API.
- A false refusal names its fix; the operator can also remove the hook entry. Nothing
  else depends on it.
