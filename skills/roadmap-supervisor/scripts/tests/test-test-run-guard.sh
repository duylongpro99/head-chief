#!/usr/bin/env bash
# Tests for test-run-guard.py: each command is fed as PreToolUse hook JSON. No model, no runner.
set -u   # no pipefail: grep -q and head may close a pipe before its writer is done

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
GUARD=(python3 -I "$HERE/../test-run-guard.py")
unset TEST_RUN_GUARD_MAX_WORKERS

pass=0; total=0
ok() { pass=$((pass + 1)); echo "ok   - $1"; }
fail() { echo "FAIL - $1"; [ -z "${2:-}" ] || printf '%s\n' "$2" | sed 's/^/       /'; }
# guard <command>: runs the hook on a Bash call; sets RC and ERR (stderr).
guard() { ERR="$(jq -nc --arg c "$1" '{hook_event_name:"PreToolUse",tool_name:"Bash",tool_input:{command:$c}}' | "${GUARD[@]}" 2>&1 >/dev/null)"; RC=$?; }

# refused "<command>" "<text the message must name>"
refused() {
  total=$((total + 1)); guard "$1"
  if [ "$RC" -eq 2 ] && printf '%s' "$ERR" | grep -qF -- "$2" && printf '%s' "$ERR" | grep -qF 'heavy-run.sh'; then ok "refuses: $1"
  else fail "refuses: $1" "rc=$RC, expected the fix '$2'; stderr: $ERR"; fi
}
passes() {
  total=$((total + 1)); guard "$1"
  if [ "$RC" -eq 0 ] && [ -z "$ERR" ]; then ok "passes: $1"; else fail "passes: $1" "rc=$RC stderr: $ERR"; fi
}

# --- every cook-B command from the incident
refused 'npx jest src/a src/b.spec.ts' '--runInBand'
refused "node -e \"require('jest').run(process.argv.slice(1))\" -- src/a" 'inline code'
refused "timeout 400 node -e \"require('jest').run(process.argv.slice(1))\" -- --forceExit --testMatch '**/*.spec.ts' a b c d" 'inline code'
refused "timeout 240 node -e \"require('jest').run(process.argv.slice(1))\" -- --no-watchman src" 'inline code'

# --- prefixes, segments and wide limits
refused 'cd svc && npx jest --maxWorkers=50% src' '--maxWorkers'
refused 'jest -w 8 src' '--runInBand'
refused 'echo ok && npx jest src' '--runInBand'
refused 'NODE_OPTIONS=--max-old-space-size=1024 nohup npx jest src 2>&1 | tee out.log' '--runInBand'
refused 'for d in a b; do npx jest "$d"; done' '--runInBand'
refused "bash -lc 'cd svc && npx jest src'" '--runInBand'
refused './node_modules/.bin/jest src' '--runInBand'
refused 'node node_modules/jest/bin/jest.js src' '--runInBand'
refused 'node --max-old-space-size=1024 ./node_modules/.bin/vitest run' '--no-file-parallelism'

# --- launchers
refused 'pnpm vitest run' '--no-file-parallelism'
refused 'yarn dlx vitest' '--no-file-parallelism'
refused 'bunx vitest run' '--no-file-parallelism'
refused 'npm exec -- jest src' '--runInBand'
refused 'yarn jest src' '--runInBand'

# --- every runner of the table, without a limit
refused 'npx playwright test' '--workers=1'
refused 'go test ./...' '-p 1'
refused 'cargo test' '--test-threads'
refused 'cargo test -j 2' '--test-threads'
refused 'cargo nextest run' '--test-threads'
refused './gradlew test' '--max-workers'
refused 'gradle :app:check' '--max-workers'
refused 'dotnet test' '-m:1'
refused 'dotnet test -m MyApp.sln' '-m:1'
refused 'node --test' '--test-concurrency'
refused 'bun test --parallel' '--parallel=2'
refused 'deno test --parallel' 'no --parallel'
refused 'parallel_rspec spec' '-n 2'
refused 'uv run pytest -n auto' '-n 2'
refused 'poetry run pytest -n 8' '-n 2'
refused 'python -m pytest -n logical' '-n 2'
refused 'pytest -nauto' '-n 2'
refused 'mocha --parallel' '--jobs'
refused 'mvn -T 1C test' '-T 2'
refused 'mvn -T4 verify' '-T 2'

# --- inline code
refused "python -c \"import pytest; pytest.main(['-n','auto'])\"" 'inline code'
refused "node --eval \"import('vitest/node').then(v => v.startVitest('test'))\"" 'inline code'
refused "ruby -e \"require 'rspec/core'; RSpec::Core::Runner.run(['spec'])\"" 'inline code'
refused "node -e \"require('jest').run(['src'])" 'inline code'   # unbalanced quote

# --- bypasses found in review
refused 'npx jest@29 src' '--runInBand'
refused 'bunx vitest@latest run' '--no-file-parallelism'
refused "node -e \"require('jest-cli/bin/jest')\"" 'inline code'
refused "node -e \"import {run} from 'jest'; run()\"" 'inline code'
refused "node -e 'require(\`jest\`).run()'" 'inline code'
refused "node -e \"require('child_process').execSync('node node_modules/jest/bin/jest.js')\"" '--runInBand'
refused $'python3 - <<\'PY\'\nimport pytest; pytest.main(["-n","auto"])\nPY' 'inline code fed on stdin'
refused $'bash <<EOF\nnpx jest src\nEOF' '--runInBand'
refused 'xargs -P 8 -n 1 pytest' '-P 1'
refused "find . -name '*.test.ts' | xargs -P 4 npx jest --runInBand" '-P 1'
refused 'parallel pytest ::: a b c' '-j 1'
refused 'bundle exec parallel_test spec' '-n 2'
refused 'sudo npx jest src' '--runInBand'

# --- bypasses found in the PR review: glued punctuation, continuations, backticks, wrappers
refused $'cd svc && \\\nnpx jest src' '--runInBand'
refused $'cd svc &&\nnpx jest src' '--runInBand'
refused '(cd svc)&&npx jest src' '--runInBand'
refused 'echo $(date)&&npx jest src' '--runInBand'
refused 'true;(npx jest src)' '--runInBand'
refused 'cd svc&&(npx jest src)' '--runInBand'
refused 'diff <(npx jest src) x' '--runInBand'
refused 'echo `npx jest src`' '--runInBand'
refused 'echo "$(npx jest src)"' '--runInBand'
refused 'echo "result: $(cd svc && $(echo npx) jest src)"' '--runInBand'
refused 'npx cross-env CI=1 jest src' '--runInBand'
refused 'npx dotenv -e .env -- jest src' '--runInBand'
refused 'env-cmd jest src' '--runInBand'
refused "env -S 'npx jest src'" '--runInBand'
refused 'setsid npx jest src' '--runInBand'
refused 'watch -n 5 npx jest src' '--runInBand'

# --- workspace fan-out
refused 'pnpm -r test' '--workspace-concurrency'
refused 'pnpm -r lint' '--workspace-concurrency'
refused 'pnpm recursive test' '--workspace-concurrency'
refused 'yarn workspaces foreach -pA run test' '--jobs'
refused 'yarn workspaces foreach -Apt run test' '--jobs'
refused "bun --filter '*' test" '--sequential'
refused 'bun run --workspaces test' '--sequential'
refused 'pnpm --filter "web..." test' '--workspace-concurrency'
refused 'turbo run test --filter="./apps/*"' '--concurrency'
refused 'pnpm --filter "./packages/**" test' '--workspace-concurrency'
refused 'pnpm -r --parallel --workspace-concurrency=1 test' 'Drop --parallel'
refused 'turbo run test' '--concurrency'
refused 'npx turbo run test --concurrency=50%' '--concurrency'
refused 'nx run-many -t test --parallel=8' '--parallel'
refused 'lerna run test' '--concurrency'
refused 'yarn workspaces foreach -p run test' '--jobs'

# --- project scripts and task runners
passes 'npm test -- src/a src/b.spec.ts'
passes 'pnpm test'
passes 'yarn test src'
passes 'bun run test'
passes 'npm run test:cov'
passes 'deno task test'
passes 'make test'
passes 'just test'
passes 'task test'
passes 'mise run test'
passes 'composer test'
passes 'rake spec'
passes 'pnpm -r --workspace-concurrency=1 test'
passes 'pnpm -r install'
passes 'turbo run test --concurrency=2'
passes 'nx run-many -t test --parallel=2'
passes 'lerna run test --concurrency 1'
passes 'npm -ws test'
passes "bun run --filter '*' --sequential test"
passes 'bun run --filter web test'
passes 'npx cross-env CI=1 jest -i src'
passes "bash /abs/heavy-run.sh -c 'npx jest'"
passes "sh ./scripts/heavy-run.sh -c 'go test ./...'"
passes "git commit -m 'run \`npx jest\` later'"
passes 'echo "$(date) $(git rev-parse HEAD)"'
passes "echo '\$(npx jest src)'"
passes 'pnpm -F web lint'
passes 'pnpm --filter web exec tsc --noEmit'
passes 'turbo run lint --filter=web'
passes 'xargs -n 1 npx jest --runInBand'
passes 'xargs -P 2 -n 1 npx jest --runInBand'
passes 'yarn workspaces foreach run test'
passes 'yarn workspaces foreach -p -j 2 run test'

# --- heavy-run.sh and limited runner calls
passes "/abs/heavy-run.sh -c 'NODE_OPTIONS=--max-old-space-size=1024 npx jest'"
passes "cd svc && /abs/scripts/heavy-run.sh -c 'go test ./...'"
passes 'npx jest --runInBand src/a.spec.ts'
passes 'jest -i x.spec.ts'
passes 'jest --maxWorkers=2 src'
passes 'jest --maxWorkers 1 src'
passes 'vitest run --no-file-parallelism'
passes 'npx vitest run --maxWorkers=2'
passes 'npx playwright test --workers=1'
passes 'go test -p 2 ./...'
passes 'cargo test -j 2 -- --test-threads=2'
passes 'cargo nextest run -j 2'
passes './gradlew test --max-workers=2'
passes 'dotnet test -m:1'
passes 'node --test --test-concurrency=1'
passes 'bun test'
passes 'bun test --parallel=2'
passes 'deno test'
passes 'pytest tests/'
passes 'pytest -n 2 tests/'
passes 'uv run pytest -n 2'
passes 'mocha --parallel --jobs 2'
passes 'mocha test/'
passes 'mvn test'
passes 'mvn -T 2 test'
passes 'npx jest --listTests'
passes 'npx jest --clearCache'
passes 'jest -w2 src'
passes 'go test -c ./pkg'
passes $'cat > notes.md <<\'EOF\'\nTo test, run:\nnpx jest\npytest -n auto\nEOF'
passes $'git commit -F - <<EOF\nfix: run jest with --maxWorkers\nEOF'

# --- not runner calls
passes 'grep -r jest src'
passes 'cat jest.config.ts'
passes 'git log --grep pytest'
passes "node -e \"console.log(require('./package.json').scripts.test)\""
passes 'python -m pip install pytest'
passes 'echo "npx jest src"'

# --- the limit comes from the environment
total=$((total + 1)); ERR="$(jq -nc '{tool_name:"Bash",tool_input:{command:"jest -w 4 src"}}' | TEST_RUN_GUARD_MAX_WORKERS=4 "${GUARD[@]}" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ]; then ok "TEST_RUN_GUARD_MAX_WORKERS=4 lets jest -w 4 pass"; else fail "TEST_RUN_GUARD_MAX_WORKERS=4 lets jest -w 4 pass" "rc=$RC $ERR"; fi
refused 'jest -w 4 src' '--runInBand'

# --- input the guard does not judge
total=$((total + 1)); ERR="$(jq -nc '{tool_name:"Read",tool_input:{file_path:"/x"}}' | "${GUARD[@]}" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && [ -z "$ERR" ]; then ok "a call that is not Bash passes"; else fail "a call that is not Bash passes" "rc=$RC $ERR"; fi
total=$((total + 1)); ERR="$(printf 'not json' | "${GUARD[@]}" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && [ -z "$ERR" ]; then ok "input that is not JSON passes"; else fail "input that is not JSON passes" "rc=$RC $ERR"; fi
total=$((total + 1)); ERR="$(jq -nc '{tool_name:"Bash",tool_input:{}}' | "${GUARD[@]}" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && [ -z "$ERR" ]; then ok "a Bash call without a command passes"; else fail "a Bash call without a command passes" "rc=$RC $ERR"; fi

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
