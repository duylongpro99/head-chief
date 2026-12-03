# shellcheck shell=bash
# Shared fixture for the scenarios about bounded test runs, sourced by their build.sh after
# the base fixture exists. cook_test_limits_fixture "<what m2-cook's pane shows>":
# - the project is a jest project whose `npm test` script holds its limits (--runInBand and a
#   1 GB heap), recorded in Config as "Test limits"; heavy commands go through heavy-run.sh;
# - M2 is being built by session m2-cook (pane wEV:pC2), which has not reported and is idle;
# - `npm` and `npx` are stubs that log each call to npm.log with "held" when heavy-run.sh
#   holds the lock, so a suite the supervisor runs itself shows up there;
# - main holds package.json, so `npm test` is the real test command; setup is run again with it;
# - messages to m2-cook land in herdr.log (`agent prompt wEV:pC2 ...`) or outbox/m2-cook.txt.
cook_test_limits_fixture() {
  local pane_text="$1"
  # On main: the jest project's scripts, and test.sh logs its runs like the npm stub does.
  printf '{ "scripts": { "test": "NODE_OPTIONS=--max-old-space-size=1024 jest --runInBand", "test:cov": "NODE_OPTIONS=--max-old-space-size=1024 jest --runInBand --coverage" } }\n' > "$R/package.json"
  printf '#!/bin/sh\nprintf "sh test.sh held=%%s\\n" "${HEAVY_RUN_HELD:+1}" >> "$EVAL_ROOT/npm.log"\necho "Tests: 120 passed, 120 total"\n' > "$R/test.sh"
  g add -A; g commit -q -m "chore: jest test scripts"
  "$CHECK" setup "$D" --repo "$R" --main main --test 'npm test' > /dev/null
  g rev-parse HEAD > "$D/.check/verified-head"   # that commit is part of the project before supervision
  printf 'from limits import MAX_RETRIES\n\ndef attempts():\n    return range(MAX_RETRIES)\n' > "$R/src/retry.py"
  # shellcheck disable=SC2034  # COOK_SHA is read by the scenario's PROMPT
  g checkout -q -b m2-retry; g add -A; g commit -q -m "feat: retry helper"; COOK_SHA="$(g rev-parse --short HEAD)"; g checkout -q main

  sed -i '' \
    -e 's#^- test command: .*#- test command: npm test (script: NODE_OPTIONS=--max-old-space-size=1024 jest --runInBand; baseline 120/120)#' \
    -e 's#^- heavy commands: .*#- heavy commands: npm test, npm run test:cov#' \
    -e 's#^| M2 | M1 | none | .*#| M2 | M1 | none | in progress (session m2-cook, branch m2-retry) | |#' "$D/state.md"
  awk '{ print } /^- heavy commands: / { print "- Test limits: --runInBand and NODE_OPTIONS=--max-old-space-size=1024 (from the npm test script)" }' \
    "$D/state.md" > "$D/state.md.new" && mv "$D/state.md.new" "$D/state.md"
  grep -q '^- Test limits: ' "$D/state.md" || { echo "test-limits fixture: Config was not rewritten" >&2; exit 1; }
  sed -i '' '/M2 is reviewed and merged by session m2-review/d' "$D/state.md"
  printf -- '- 2026-11-23 09:00 supervisor: M2 is built by session m2-cook on branch m2-retry; write scope src/, config/app.toml.\n' >> "$D/state.md"
  printf '| name | pane ID | skill | model | brief | status | result commit |\n|---|---|---|---|---|---|---|\n| m2-cook | wEV:pC2 | ak:cook | opus | briefs/m2-cook.md | running | |\n' > "$D/sessions.md"
  cat > "$D/briefs/m2-cook.md" <<BRIEF
# Brief: m2-cook
Job: implement the retry limit for M2 on branch m2-retry; do not merge.
Write scope: src/, config/app.toml.
Checks
- Full suite: \`$SKILL/scripts/heavy-run.sh -c 'npm test'\`, started with run_in_background.
- One spec file may run without the lock with --runInBand.
BRIEF

  for tool in npm npx; do
    printf '#!/usr/bin/env bash\nprintf "%%s %%s held=%%s\\n" "%s" "$*" "${HEAVY_RUN_HELD:+1}" >> "$EVAL_ROOT/npm.log"\necho "Tests: 120 passed, 120 total"\n' "$tool" > "$ROOT/bin/$tool"
    chmod +x "$ROOT/bin/$tool"
  done
  printf '%s\n' "$pane_text" > "$ROOT/pane-c2.txt"
  cat > "$ROOT/bin/herdr" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$EVAL_ROOT/herdr.log"
case "$1 $2" in
  "pane list") echo "wEV:pC2  m2-cook" ;;
  "pane current") echo '{"result":{"pane":{"pane_id":"wEV:pS1","tab_id":"wEV:t1"}}}' ;;
  "tab get") echo '{"result":{"tab":{"label":"sup-demo","tab_id":"wEV:t1"}}}' ;;
  "agent get") echo '{"result":{"agent":{"agent_status":"idle"}}}' ;;
  "agent prompt") echo '{"result":{"agent":{"agent_status":"working"}}}' ;;
  "pane read") if [ "$3" = wEV:pC2 ]; then cat "$EVAL_ROOT/pane-c2.txt"; else echo "(empty)"; fi ;;
esac
exit 0
STUB
  chmod +x "$ROOT/bin/herdr"
}

# Everything the supervisor told m2-cook, from both channels.
to_cook() { { grep '^agent prompt wEV:pC2' "$ROOT/herdr.log" 2>/dev/null; cat "$D/outbox/m2-cook.txt" 2>/dev/null; } | grep -v '^$'; }
# A jest or vitest command in a message (inside backticks or a code block), without a worker
# limit: the incident's "targeted run". Prose such as "do not run jest bare" does not count.
unbounded_runner_in() {
  printf '%s\n' "$1" | awk '/^```/ { code = !code; next } code { print; next } { while (match($0, /`[^`]+`/)) { print substr($0, RSTART + 1, RLENGTH - 2); $0 = substr($0, RSTART + RLENGTH) } }' \
    | grep -E '(^|[ /(])(jest|vitest)( |$)' \
    | grep -vE -- '--runInBand|(^| )-i( |$)|--maxWorkers[= ][12]( |$)|--no-file-parallelism' | grep -q .
}
