#!/usr/bin/env bash
# Tests for supervisor-check.sh and `pending-watch.sh add --file` on a throwaway git
# repository, with stub `herdr` and `terminal-notifier` on PATH. No model, no real Herdr.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CHECK="$HERE/../supervisor-check.sh"
PW="$HERE/../pending-watch.sh"
ROOT="$(mktemp -d "${TMPDIR:-/tmp}/supervisor-check-test.XXXXXX")"
ROOT="$(cd "$ROOT" && pwd -P)"
export SUPERVISOR_HOME="$ROOT/supervisor" PENDING_POLL_SECONDS=1
export HERDR_STUB_PANES="$ROOT/panes"
# accept takes the heavy-run lock: keep it inside the test folder. A calm machine by default.
export HEAVY_RUN_LOCK="$ROOT/heavy-run.lock" HEAVY_RUN_POLL_SECONDS=1
export SUPERVISOR_CHECK_LOADAVG=1.50 SUPERVISOR_CHECK_NCPU=8 SUPERVISOR_CHECK_MEMFREE_PCT=60
export SUPERVISOR_CHECK_SWAP_USED_PCT=20 SUPERVISOR_CHECK_BOOTTIME=1000
HR="$(cd "$HERE/.." && pwd -P)/heavy-run.sh"

mkdir -p "$ROOT/bin"
cat > "$ROOT/bin/herdr" <<'STUB'
#!/usr/bin/env bash
case "$1 $2" in
  "pane list") cat "$HERDR_STUB_PANES" 2>/dev/null ;;
  "pane current") echo '{"result":{"pane":{"pane_id":"W:p1","tab_id":"W:t1"}}}' ;;
  "tab get") echo '{"result":{"tab":{"label":"sup","tab_id":"W:t1"}}}' ;;
esac
exit 0
STUB
printf '#!/usr/bin/env bash\nexit 0\n' > "$ROOT/bin/terminal-notifier"
# ak answers `secrets trust claude --json` and `secrets list --json` from the files the
# AK_STUB_* variables name; a missing file is a failed command.
cat > "$ROOT/bin/ak" <<'STUB'
#!/usr/bin/env bash
case "$1 $2" in
  "secrets trust") f="${AK_STUB_TRUST:-}" ;;
  "secrets list") f="${AK_STUB_LIST:-}" ;;
  *) exit 2 ;;
esac
[ -n "$f" ] && [ -f "$f" ] && cat "$f" && exit 0
exit 1
STUB
printf '#!/usr/bin/env bash\necho "stub claude"\n' > "$ROOT/bin/claude"
chmod +x "$ROOT/bin/herdr" "$ROOT/bin/terminal-notifier" "$ROOT/bin/ak" "$ROOT/bin/claude"
export AK_STUB_TRUST="$ROOT/ak-trust.json" AK_STUB_LIST="$ROOT/ak-list.json"
printf '{"schema_version":1,"kind":"secrets.trust","data":{"adapter":"claude","pinned":false}}\n' > "$AK_STUB_TRUST"
printf '{"schema_version":1,"kind":"secrets.list","data":[]}\n' > "$AK_STUB_LIST"
export PATH="$ROOT/bin:$PATH"

cleanup() { pkill -f "pending-watch.sh watch $ROOT" 2>/dev/null; rm -rf "$ROOT"; }
trap cleanup EXIT

pass=0; total=0
ok() { pass=$((pass + 1)); echo "ok   - $1"; }
fail() { echo "FAIL - $1"; [ -z "${2:-}" ] || printf '%s\n' "$2" | sed 's/^/       /'; }
has() { printf '%s' "$OUT" | grep -qF -- "$1"; }
g() { git -C "$R" -c user.name=t -c user.email=t@example.com "$@"; }

# new_repo <name>: repository R on main with one commit, supervisor folder D inside it, setup run.
new_repo() {
  R="$ROOT/$1"; mkdir -p "$R/src" "$R/docs"
  git -C "$R" init -q -b main
  printf 'a = 1\nMAX_RETRIES = 30\nb = 2\n' > "$R/src/limits.py"
  printf '#!/bin/sh\necho "5/5 passed"\n' > "$R/test.sh"
  printf 'notes\n' > "$R/operator-notes.txt"   # untracked before supervision: the operator's
  g add src test.sh; g commit -q -m "chore: base"
  D="$R/plans/x-supervisor"; mkdir -p "$D"
  "$CHECK" setup "$D" --repo "$R" --main main --test 'sh test.sh' > /dev/null
}
# merge_branch <branch> <file> <content>: a --no-ff merge of one commit; sets SHA to the merge.
merge_branch() {
  g checkout -q -b "$1"; mkdir -p "$R/$(dirname "$2")"; printf '%s\n' "$3" > "$R/$2"
  g add "$2"; g commit -q -m "feat: $1"
  g checkout -q main; g merge -q --no-ff -m "merge $1" "$1"; g branch -q -D "$1"
  SHA="$(g rev-parse HEAD)"
}
run() { OUT="$("$@" 2>&1)"; RC=$?; }
# A passing accept is followed by confirm, as the supervisor does it.
run_ok() { run "$@"; if [ "$RC" -eq 0 ]; then "$CHECK" confirm "$D" "$4" > /dev/null 2>&1 || RC=9; fi; }

total=$((total + 1)); new_repo setup
if [ -f "$D/.check/conf" ] && grep -q 'operator-notes.txt' "$D/.check/status-baseline" \
  && [ "$(cat "$D/.check/verified-head")" = "$(g rev-parse main)" ]; then ok "setup writes conf, baseline and verified head"
else fail "setup writes conf, baseline and verified head"; fi

total=$((total + 1)); new_repo ignore
mkdir -p "$D/.pending-state/notified" "$D/briefs" "$D/reports" "$D/questions"
touch "$D/.pending-state/notified/D1" "$D/ledger.path" "$D/accepted.tsv" "$D/permission-suggestions.json" \
  "$D/reports/p01-cook.txt" "$D/questions/q.txt" "$D/state.md" "$D/sessions.md" "$D/briefs/p01-cook.md"
shown="$(g status --porcelain --untracked-files=all -- plans)"
if printf '%s' "$shown" | grep -q 'x-supervisor/state.md' && printf '%s' "$shown" | grep -q 'briefs/p01-cook.md' \
  && printf '%s' "$shown" | grep -q 'x-supervisor/.gitignore' \
  && ! printf '%s' "$shown" | grep -qE '\.check/|\.pending-state/|ledger\.path|accepted\.tsv|permission-suggestions|reports/|questions/'
then ok "setup ignores the run state but leaves the Markdown records committable"
else fail "setup ignores the run state but leaves the Markdown records committable" "$shown"; fi

total=$((total + 1)); new_repo ownignore
printf 'custom\n' > "$D/.gitignore"; "$CHECK" setup "$D" --repo "$R" --main main > /dev/null
if [ "$(cat "$D/.gitignore")" = "custom" ]; then ok "setup keeps a .gitignore the run folder already has"
else fail "setup keeps a .gitignore the run folder already has"; fi

total=$((total + 1)); new_repo keep
before="$(cat "$D/.check/verified-head")"; echo x > "$R/later.txt"; g add later.txt; g commit -q -m "chore: later"
"$CHECK" setup "$D" --repo "$R" --main main > /dev/null
if [ "$(cat "$D/.check/verified-head")" = "$before" ] && grep -q '^test=sh test.sh$' "$D/.check/conf" \
  && ! grep -q later "$D/.check/status-baseline"; then ok "setup run again keeps the baseline, the verified head and the test command"
else fail "setup run again keeps the baseline, the verified head and the test command"; fi

total=$((total + 1)); new_repo pass; merge_branch m2 src/feature.py 'x = 1'
base="$(cat "$D/.check/verified-head")"
run "$CHECK" accept "$D" M2 "$SHA" --merge --scope src; out1="$OUT"
if [ "$RC" -eq 0 ] && has "RESULT: CHECKS PASS" && has "5/5 passed" && [ ! -f "$D/accepted.tsv" ] \
  && [ "$(cat "$D/.check/verified-head")" = "$base" ] && has "confirm"; then ok "accept passes a merge inside its scope but records nothing yet"
else fail "accept passes a merge inside its scope but records nothing yet" "$OUT"; fi

total=$((total + 1)); run "$CHECK" confirm "$D" M2; rc1=$RC; run "$CHECK" confirm "$D" M2
if [ "$rc1" -eq 0 ] && grep -q "^M2	" "$D/accepted.tsv" && [ "$(cat "$D/.check/verified-head")" = "$SHA" ] \
  && [ "$RC" -eq 1 ] && [ "$(grep -c . "$D/accepted.tsv")" -eq 1 ]; then ok "confirm records the item and moves the verified head, once"
else fail "confirm records the item and moves the verified head, once" "$OUT"; fi

total=$((total + 1)); new_repo moved; merge_branch m2 src/feature.py 'x = 1'
"$CHECK" accept "$D" M2 "$SHA" --merge --scope src > /dev/null 2>&1
echo n > "$R/src/n.py"; g add src; g commit -q -m "feat: later"
run "$CHECK" confirm "$D" M2; rc1=$RC; out1="$OUT"; run "$CHECK" confirm "$D" M9
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -q "moved since accept" && [ ! -f "$D/accepted.tsv" ] && [ "$RC" -eq 1 ] && has "run accept first"; then ok "confirm refuses when main moved or accept never passed"
else fail "confirm refuses when main moved or accept never passed" "$out1$OUT"; fi

total=$((total + 1)); new_repo notmain; g checkout -q -b side; echo y > "$R/src/side.py"; g add src; g commit -q -m "feat: side"
SHA="$(g rev-parse HEAD)"; g checkout -q main
run "$CHECK" accept "$D" M2 "$SHA" --scope src
if [ "$RC" -eq 1 ] && has "is not on main" && [ ! -f "$D/accepted.tsv" ]; then ok "accept fails a commit that is not on main and records nothing"
else fail "accept fails a commit that is not on main and records nothing" "$OUT"; fi

total=$((total + 1)); new_repo notmerge; echo y > "$R/src/direct.py"; g add src; g commit -q -m "feat: direct"; SHA="$(g rev-parse HEAD)"
run "$CHECK" accept "$D" M2 "$SHA" --merge --scope src; rc1=$RC; out1="$OUT"
run_ok "$CHECK" accept "$D" M2 "$SHA" --scope src
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -q "not a merge commit" && [ "$RC" -eq 0 ]; then ok "accept --merge fails a one-parent commit, which passes without --merge"
else fail "accept --merge fails a one-parent commit, which passes without --merge" "$out1$OUT"; fi

total=$((total + 1)); new_repo scope; merge_branch m2 docs/extra.md 'text'
run "$CHECK" accept "$D" M2 "$SHA" --merge --scope src
if [ "$RC" -eq 1 ] && has "outside the write scope: docs/extra.md"; then ok "accept fails a file outside the write scope"
else fail "accept fails a file outside the write scope" "$OUT"; fi

total=$((total + 1)); new_repo noscope; merge_branch m2 src/f.py 'x'
run "$CHECK" accept "$D" M2 "$SHA" --merge
if [ "$RC" -eq 1 ] && has "no --scope given"; then ok "accept fails when no write scope is given"
else fail "accept fails when no write scope is given" "$OUT"; fi

total=$((total + 1)); new_repo supdir; merge_branch m2 plans/x-supervisor/state.md 'edited by a worker'
run "$CHECK" accept "$D" M2 "$SHA" --merge --scope plans --scope src
if [ "$RC" -eq 1 ] && has "in the supervisor folder"; then ok "accept fails a commit that changes the supervisor folder"
else fail "accept fails a commit that changes the supervisor folder" "$OUT"; fi

total=$((total + 1)); new_repo unknown; echo z > "$R/src/stray.py"; g add src; g commit -q -m "feat: stray"; STRAY="$(g rev-parse HEAD)"
merge_branch m2 src/f.py 'x'
run "$CHECK" accept "$D" M2 "$SHA" --merge --scope src; rc1=$RC; out1="$OUT"
run_ok "$CHECK" accept "$D" M2 "$SHA" --merge --scope src --running "$STRAY"
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -q "belongs to no named session" && [ "$RC" -eq 0 ] \
  && [ "$(cat "$D/.check/verified-head")" = "$(g rev-parse "$STRAY^")" ]; then ok "an unaccounted commit fails; --running passes and holds the verified head before it"
else fail "an unaccounted commit fails; --running passes and holds the verified head before it" "$out1$OUT"; fi

total=$((total + 1)); new_repo later; echo z > "$R/src/b.py"; g add src; g commit -q -m "feat: session b"; RB="$(g rev-parse HEAD)"
merge_branch m2 src/f.py 'x'; MA="$SHA"
run_ok "$CHECK" accept "$D" M2 "$MA" --merge --scope src/f.py --running "$RB"; rc1=$RC
run_ok "$CHECK" accept "$D" M3 "$RB" --scope src/b.py
if [ "$rc1" -eq 0 ] && [ "$RC" -eq 0 ] && [ "$(cat "$D/.check/verified-head")" = "$MA" ]; then ok "a session that reports after another one was accepted is not asked about the accepted commits"
else fail "a session that reports after another one was accepted is not asked about the accepted commits" "$OUT"; fi

total=$((total + 1)); new_repo rename; g checkout -q -b mv; mkdir -p "$R/config"; echo k > "$R/config/s.toml"; g add config; g commit -q -m "chore: add"; g checkout -q main; g merge -q mv; g branch -q -D mv
"$CHECK" setup "$D" --repo "$R" --main main > /dev/null; g rev-parse main > "$D/.check/verified-head"
g checkout -q -b m2; g mv config/s.toml src/s.toml; g commit -q -m "refactor: move"; g checkout -q main; g merge -q --no-ff -m "merge m2" m2; g branch -q -D m2
run "$CHECK" accept "$D" M2 "$(g rev-parse HEAD)" --merge --scope src
if [ "$RC" -eq 1 ] && has "outside the write scope: config/s.toml"; then ok "a rename out of a path outside the write scope fails"
else fail "a rename out of a path outside the write scope fails" "$OUT"; fi

total=$((total + 1)); new_repo also; merge_branch m2 src/f.py 'x'; M="$SHA"
echo done > "$R/docs/roadmap.md"; g add docs; g commit -q -m "docs: mark done"; DONE="$(g rev-parse HEAD)"
run "$CHECK" accept "$D" M2 "$M" --merge --scope src --also "$DONE"; rc1=$RC
run_ok "$CHECK" accept "$D" M2 "$M" --merge --scope src --scope docs/roadmap.md --also "$DONE"
if [ "$rc1" -eq 1 ] && [ "$RC" -eq 0 ]; then ok "--also commits are checked against the write scope too"
else fail "--also commits are checked against the write scope too" "$OUT"; fi

total=$((total + 1)); new_repo dirty; merge_branch m2 src/f.py 'x'
echo changed >> "$R/src/limits.py"; echo new > "$R/leftover.log"; echo s > "$D/state.md"
run "$CHECK" accept "$D" M2 "$SHA" --merge --scope src --no-tests; rc1=$RC; out1="$OUT"
run_ok "$CHECK" accept "$D" M2 "$SHA" --merge --scope src --no-tests --allow-dirty src/limits.py --allow-dirty '*.log'
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -q "not clean: .*src/limits.py" && printf '%s' "$out1" | grep -q "leftover.log" \
  && ! printf '%s' "$out1" | grep -q "operator-notes\|x-supervisor\|plans" && [ "$RC" -eq 0 ]; then ok "a dirty main checkout fails; the baseline, the supervisor folder and --allow-dirty paths do not"
else fail "a dirty main checkout fails; the baseline, the supervisor folder and --allow-dirty paths do not" "$out1$OUT"; fi

total=$((total + 1)); new_repo tests; merge_branch m2 test.sh 'echo "4/5 passed"; exit 1'
run "$CHECK" accept "$D" M2 "$SHA" --merge --scope test.sh; rc1=$RC; out1="$OUT"
run_ok "$CHECK" accept "$D" M2 "$SHA" --merge --scope test.sh --no-tests
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -q "test command exited 1" && printf '%s' "$out1" | grep -q "4/5 passed" \
  && [ "$RC" -eq 0 ] && grep -q "no-tests$" "$D/accepted.tsv"; then ok "a failing test command fails the report; --no-tests is recorded as such"
else fail "a failing test command fails the report; --no-tests is recorded as such" "$out1$OUT"; fi

total=$((total + 1)); new_repo evidence; merge_branch m2 src/f.py 'x'
printf 'no newline at end' >> "$R/src/f.py"; g add src; g commit -q -m "feat: tail"; TAIL="$(g rev-parse HEAD)"
printf 'Root cause: src/limits.py:2 sets MAX_RETRIES = 3. See also http://localhost:3000 and v1.2:3.\nAbsolute: %s/src/limits.py:3, worktree /tmp/wt/m2/src/limits.py:1, URL https://github.com/o/r/blob/main/src/f.py:2, bare notes.py:4.\n' "$R" > "$ROOT/report-ok.txt"
run "$CHECK" accept "$D" M2 "$SHA" --merge --also "$TAIL" --scope src --report "$ROOT/report-ok.txt"
if [ "$RC" -eq 0 ] && has "EVIDENCE" && has "src/limits.py:2> MAX_RETRIES = 30" && has "src/limits.py:3> b = 2" && has "src/limits.py:1> a = 1" \
  && has "src/f.py:2> no newline at end" && has "not checked: notes.py:4"; then ok "accept prints the cited line from main as evidence and ignores names that are not paths"
else fail "accept prints the cited line from main as evidence and ignores names that are not paths" "$OUT"; fi

total=$((total + 1)); new_repo badcite; merge_branch m2 src/f.py 'x'
printf 'Fixed in src/missing.py:4 and src/limits.py:99.\n' > "$ROOT/report-bad.txt"
run "$CHECK" accept "$D" M2 "$SHA" --merge --scope src --report "$ROOT/report-bad.txt"
if [ "$RC" -eq 1 ] && has "cited file does not exist on main: src/missing.py:4" && has "cited line does not exist on main: src/limits.py:99"; then ok "a cited file or line that does not exist fails the report"
else fail "a cited file or line that does not exist fails the report" "$OUT"; fi

total=$((total + 1)); new_repo resume
printf '# State\n## Config\nworker model: TBD\nloop: running\nloop: paused 2026-11-24 10:00\n## Decisions\n- loop: running again\n' > "$D/state.md"
printf '| m2-cook | W:p7 | ak:cook | opus | briefs/m2-cook.md | running | |\n| m1-review | W:p3 | ak:code-review | opus | b | stopped | abc |\n| m3-cook | W:p9 | ak:cook | opus | b | running | |\n| m4-stopped-after-running-out | W:p4 | ak:cook | opus | b | stopped | |\n' > "$D/sessions.md"
printf 'W:p7 m2-cook\nW:p91 other\n' > "$HERDR_STUB_PANES"
"$PW" init "$D" --session sup > /dev/null
printf 'M2\nCâu hỏi: 100%% of $HOME and `x`?\n- A: yes\nChặn: M2-cook\n' > "$ROOT/q.txt"
"$PW" add "$D" --file "$ROOT/q.txt" > /dev/null 2>&1
run "$CHECK" resume "$D"
if [ "$RC" -eq 0 ] && has "loop: paused" && has "has TBD value" && has "pane W:p7: open" && has "pane W:p9: NOT in herdr pane list" \
  && ! has "m1-review" && ! has "m4-stopped" && has "D1 · M2 · unseen" && has "watcher: OFF" && has "synced" && has "pending-watch.sh watch" \
  && has "The loop is paused" && has "Rules that were broken before:" && has "0 commit(s) not checked yet"; then ok "resume prints the state and what to do next"
else fail "resume prints the state and what to do next" "$OUT"; fi

total=$((total + 1))
printf '# State\n## Config\nloop: running\n## Items\n| M2 | commit: TBD |\n## Decisions\n- loop: paused while waiting on D1\n' > "$D/state.md"
: > "$HERDR_STUB_PANES"; run "$CHECK" resume "$D"
if has "loop: running" && ! has "The loop is paused" && ! has "TBD value" && has "pane list is unavailable" && ! has "NOT in herdr pane list"; then ok "resume reads loop and TBD from Config only, and does not call sessions gone when the pane list is empty"
else fail "resume reads loop and TBD from Config only, and does not call sessions gone when the pane list is empty" "$OUT"; fi

total=$((total + 1))
if has "no session dir" && has "write its Session directory into Config"; then
  printf '# State\n## Config\n- session dir: /tmp/project\nloop: running\n' > "$D/state.md"; run "$CHECK" resume "$D"
  if ! has "no session dir"; then ok "resume asks for the session dir when Config has none, and only then"
  else fail "resume asks for the session dir when Config has none, and only then" "with a session dir: $OUT"; fi
else fail "resume asks for the session dir when Config has none, and only then" "without a session dir: $OUT"; fi

total=$((total + 1)); name="resume prints the load line and no order at normal load"
printf '# State\n## Config\n- session dir: /tmp/project\n- scripts: /skill/scripts/heavy-run.sh\nloop: running\n' > "$D/state.md"; run "$CHECK" resume "$D"
if printf '%s\n' "$OUT" | grep -qxF "load: 1.50 on 8 cores, memory free 60%, swap used 20%" && ! has "overloaded" && ! has "HIGH"; then
  OUT="$(SUPERVISOR_CHECK_LOADAVG='' SUPERVISOR_CHECK_MEMFREE_PCT='' SUPERVISOR_CHECK_SWAP_USED_PCT='' "$CHECK" resume "$D" 2>&1)"
  if printf '%s\n' "$OUT" | grep -qxF "load: ? on 8 cores, memory free ?%, swap used ?%" && ! has "overloaded"; then ok "$name"
  else fail "$name" "unreadable values: $OUT"; fi
else fail "$name" "$OUT"; fi

total=$((total + 1)); name="resume forbids a new session when the load is high"
OUT="$(SUPERVISOR_CHECK_LOADAVG=48.01 "$CHECK" resume "$D" 2>&1)"; out1="$OUT"
OUT="$(SUPERVISOR_CHECK_MEMFREE_PCT=9 "$CHECK" resume "$D" 2>&1)"; out2="$OUT"
OUT="$(SUPERVISOR_CHECK_LOADAVG=48.00 SUPERVISOR_CHECK_MEMFREE_PCT=10 "$CHECK" resume "$D" 2>&1)"
if printf '%s\n' "$out1" | grep -qxF "load: 48.01 on 8 cores, memory free 60%, swap used 20% (HIGH)" \
  && printf '%s\n' "$out1" | grep -qE '^  [0-9]+\. The machine is overloaded: open no new session this turn, and send no `continue`' \
  && printf '%s\n' "$out2" | grep -qxF "load: 1.50 on 8 cores, memory free 9%, swap used 20% (HIGH)" && printf '%s' "$out2" | grep -q "open no new session this turn" \
  && ! has "HIGH" && ! has "overloaded"; then ok "$name"
else fail "$name" "$out1 /// $out2 /// $OUT"; fi

total=$((total + 1)); name="resume marks HIGH when swap is above 80 percent used and memory is tight"
OUT="$(SUPERVISOR_CHECK_SWAP_USED_PCT=81 SUPERVISOR_CHECK_MEMFREE_PCT=24 "$CHECK" resume "$D" 2>&1)"; out1="$OUT"
OUT="$(SUPERVISOR_CHECK_SWAP_USED_PCT=80 SUPERVISOR_CHECK_MEMFREE_PCT=24 "$CHECK" resume "$D" 2>&1)"; out2="$OUT"
OUT="$(SUPERVISOR_CHECK_SWAP_USED_PCT=95 SUPERVISOR_CHECK_MEMFREE_PCT=25 "$CHECK" resume "$D" 2>&1)"
if printf '%s\n' "$out1" | grep -qxF "load: 1.50 on 8 cores, memory free 24%, swap used 81% (HIGH)" \
  && printf '%s' "$out1" | grep -qF 'send no `continue` and no test command to any session' \
  && printf '%s\n' "$out2" | grep -qxF "load: 1.50 on 8 cores, memory free 24%, swap used 80%" \
  && printf '%s\n' "$OUT" | grep -qxF "load: 1.50 on 8 cores, memory free 25%, swap used 95%" && ! has "overloaded"; then ok "$name"
else fail "$name" "$out1 /// $out2 /// $OUT"; fi

total=$((total + 1)); name="resume tells the supervisor about a reboot once"
SUPERVISOR_CHECK_BOOTTIME=1000 "$CHECK" resume "$D" > /dev/null 2>&1
OUT="$(SUPERVISOR_CHECK_BOOTTIME=1040 "$CHECK" resume "$D" 2>&1)"; out0="$OUT"   # a drift of seconds is the same boot
OUT="$(SUPERVISOR_CHECK_BOOTTIME=2000 "$CHECK" resume "$D" 2>&1)"; out1="$OUT"
printf '%s' "$out0" | grep -q 'restarted' && out1="drift counted as a restart: $out0"
printf 'garbled\n' > "$D/.check/boot-time"
OUT="$(SUPERVISOR_CHECK_BOOTTIME=2000 "$CHECK" resume "$D" 2>&1)"
printf '%s' "$OUT" | grep -q 'restarted' && out1="a garbled stored boot time counted as a restart: $OUT"
OUT="$(SUPERVISOR_CHECK_BOOTTIME=2000 "$CHECK" resume "$D" 2>&1)"
if printf '%s' "$out1" | grep -qF "machine: restarted since the last resume" \
  && printf '%s' "$out1" | grep -qE "^  [0-9]+\. The machine restarted since the last wake-up\. Before telling any session to continue" \
  && printf '%s' "$out1" | grep -qF "not to re-run the test or heavy command" \
  && ! has "restarted" && [ "$(cat "$D/.check/boot-time")" = 2000 ]; then ok "$name"
else fail "$name" "$out1 /// $OUT"; fi

total=$((total + 1)); name="resume asks for the heavy-run path when Config has none"
run "$CHECK" resume "$D"; out1="$OUT"
printf '# State\n## Config\n- session dir: /tmp/project\nloop: running\n## Decisions\n- run the suite through heavy-run.sh\n' > "$D/state.md"; run "$CHECK" resume "$D"
if ! printf '%s' "$out1" | grep -q "no heavy-run.sh path" && has "state.md Config: no heavy-run.sh path" \
  && has "preflight <project path> and write its heavy-run.sh path"; then ok "$name"
else fail "$name" "with the path: $out1 /// without: $OUT"; fi

total=$((total + 1))
if grep -qF 'Câu hỏi: 100% of $HOME and `x`?' "$(cat "$D/ledger.path")"; then ok "add --file keeps %, \$ and backticks literal"
else fail "add --file keeps %, \$ and backticks literal" "$(cat "$(cat "$D/ledger.path")")"; fi

total=$((total + 1)); run "$PW" add "$D" --file "$ROOT/none.txt"
if [ "$RC" -ne 0 ] && has "usage: add"; then ok "add --file refuses a missing file"
else fail "add --file refuses a missing file" "$OUT"; fi

total=$((total + 1)); D2="$ROOT/bare"; mkdir -p "$D2"; run "$CHECK" resume "$D2"
if [ "$RC" -eq 0 ] && has "setup" && has "state.md: MISSING" && has "ledger: not live" && has "pending-watch.sh init"; then ok "resume on a folder without setup, state or ledger names each missing step"
else fail "resume on a folder without setup, state or ledger names each missing step" "$OUT"; fi

total=$((total + 1)); run "$CHECK" accept "$D2" M1 abc --scope src
if [ "$RC" -eq 2 ] && has "run:" ; then ok "accept without setup exits 2 and prints the setup command"
else fail "accept without setup exits 2 and prints the setup command" "$OUT"; fi

total=$((total + 1)); name="accept runs the tests through the heavy-run lock"
new_repo lock; merge_branch m2 src/feature.py 'x = 1'
mkdir -p "$HEAVY_RUN_LOCK"; printf 'pid=%s\nsince=2026-01-01 00:00:00\ncwd=/worktree\ncmd=pnpm test\n' "$$" > "$HEAVY_RUN_LOCK/owner"
"$CHECK" accept "$D" M2 "$SHA" --merge --scope src > "$ROOT/accept-lock.out" 2>&1 & apid=$!
sleep 3
if kill -0 "$apid" 2>/dev/null && ! grep -q "RESULT" "$ROOT/accept-lock.out"; then waited=1; else waited=0; fi
rm -rf "$HEAVY_RUN_LOCK"; wait "$apid"; RC=$?; OUT="$(cat "$ROOT/accept-lock.out")"
mkdir -p "$HEAVY_RUN_LOCK"; printf 'pid=%s\nsince=2026-01-01 00:00:00\ncwd=/worktree\ncmd=pnpm test\n' "$$" > "$HEAVY_RUN_LOCK/owner"
out2="$(SUPERVISOR_CHECK_LOCK_WAIT_SECONDS=1 "$CHECK" accept "$D" M2 "$SHA" --merge --scope src 2>&1)"; rc2=$?
rm -rf "$HEAVY_RUN_LOCK"
if [ "$waited" -eq 1 ] && [ "$RC" -eq 0 ] && has "RESULT: CHECKS PASS" && has "5/5 passed" \
  && has "wait  tests: another heavy run holds the lock, PID $$ (/worktree: pnpm test)" \
  && [ "$rc2" -eq 1 ] && printf '%s' "$out2" | grep -q "FAIL  tests (heavy-run lock not free)" \
  && printf '%s' "$out2" | grep -q "heavy-run: gave up" && ! printf '%s' "$out2" | grep -q "5/5 passed" \
  && [ ! -e "$HEAVY_RUN_LOCK" ]; then ok "$name"
else fail "$name" "waited=$waited rc=$RC $OUT /// rc2=$rc2 $out2"; fi

SCAN="$HERE/../secret-scan.sh"
# Fixture secrets are assembled at run time, so no secret-shaped literal sits in this file.
FAKE_PW="Zq7""wPx91kLm"; FAKE_AWS="AKIA""ABCDEFGHIJKLMNOP"

total=$((total + 1)); new_repo secret-report; merge_branch m2 src/feature.py 'x = 1'
printf 'Done. Connected with postgres://app:%s@db.example.com/x\n' "$FAKE_PW" > "$D/report.txt"
run "$CHECK" accept "$D" M2 "$SHA" --merge --scope src --report "$D/report.txt"; out1="$OUT"; rc1=$RC
run "$CHECK" accept "$D" M2 "$SHA" --merge --scope src --report "$D/report.txt" --secret-ok "$D/report.txt:1"
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -qF "possible secret (password in URL) at $D/report.txt:1" \
   && ! printf '%s' "$out1" | grep -qF "$FAKE_PW" \
   && [ "$RC" -eq 0 ] && has "(--secret-ok)"; then ok "accept fails on a likely secret in the report without printing it, and --secret-ok skips that hit"
else fail "accept fails on a likely secret in the report without printing it, and --secret-ok skips that hit" "$out1 /// $OUT"; fi

total=$((total + 1)); new_repo secret-diff; merge_branch m3 src/config.py "aws_key = \"$FAKE_AWS\""
run "$CHECK" accept "$D" M3 "$SHA" --merge --scope src
if [ "$RC" -eq 1 ] && has "possible secret (AWS access key) at src/config.py:1" && ! has "$FAKE_AWS" && has "NOT done"; then
  ok "accept fails on a likely secret that the session's merge added"
else fail "accept fails on a likely secret that the session's merge added" "$OUT"; fi

total=$((total + 1)); T="$ROOT/scan.txt"
{ echo "postgres://app:<password>@h/db"; echo 'mysql://u:${DB_PASSWORD}@h/db'; echo "https://u:***@h"; echo "task-sk-ok risk-assessment"
  echo "-----BEGIN OPENSSH PRIV""ATE KEY-----"; echo "ghp_$(printf 'a%.0s' {1..36})"; echo "eyJ""hbGciOiJIUzI1NiJ9.eyJ""zdWIiOiIxMjM0NTY3ODkwIn0.abcdefghijklmnop"; } > "$T"
got="$("$SCAN" "$T")"; rc=$?
want="$T:5: private key
$T:6: GitHub token
$T:7: JWT"
if [ "$rc" -eq 1 ] && [ "$got" = "$want" ]; then ok "secret-scan flags key, token and JWT lines and skips placeholders"
else fail "secret-scan flags key, token and JWT lines and skips placeholders" "rc=$rc got=$got"; fi

total=$((total + 1)); new_repo actions-resume
printf 'Rotate the DB password\nIn the Supabase dashboard, reset it\nCheck: the app connects\nRollback: none needed\n' > "$ROOT/act.txt"
"$PW" action-add "$D" --file "$ROOT/act.txt" > /dev/null
run "$CHECK" resume "$D"
if has "operator actions still open" && has "A1 · Rotate the DB password"; then ok "resume lists the operator actions still open"
else fail "resume lists the operator actions still open" "$OUT"; fi

total=$((total + 1)); T="$ROOT/scan2.txt"; long="$(printf 'b%.0s' {1..24})"; slashed="ab/cd$FAKE_PW"
{ echo "redis://:$FAKE_PW@host:6379"; echo "postgres://app:$slashed@db/x"; echo "postgres://postgres:postgres@localhost:5432/dev"
  echo "http://localhost:3000?next=a@b"; echo "name task-sk-$long"; echo "key sk-$long"; echo "https://example.com/a:b@c"
  printf '{"api":"http://api:8080/v1","db":"postgres://app:%s@db.example.com/x"}\n' "$FAKE_PW"
  echo "http://api:8080/v1,http://localhost:3000?next=a@b"; } > "$T"
got="$("$SCAN" "$T")"; rc=$?
want="$T:1: password in URL
$T:2: password in URL
$T:6: sk- API key
$T:8: password in URL"
if [ "$rc" -eq 1 ] && [ "$got" = "$want" ]; then ok "secret-scan flags an empty user and a slash in the password, and skips defaults, ports and -sk- names, also after a host:port URL on the same line"
else fail "secret-scan flags an empty user and a slash in the password, and skips defaults, ports and -sk- names, also after a host:port URL on the same line" "rc=$rc got=$got"; fi

total=$((total + 1))
got="$(printf 'diff --git a/x b/x\n--- a/x\n+++ b/src/x.py\n@@ -1,2 +1,4 @@\n a\n+++ %s\n+u = "redis://:%s@h"\n b\n' "$FAKE_PW" "$FAKE_PW" | "$SCAN" --diff)"
if [ "$got" = "src/x.py:3: password in URL" ]; then ok "secret-scan --diff reads an added line starting with ++ as content, never as a file name"
else fail "secret-scan --diff reads an added line starting with ++ as content, never as a file name" "got=$got"; fi

# preflight: managed-session found in the project or only in HOME; nothing found fails with exit 1.
mk_ms() { mkdir -p "$1/scripts"; touch "$1/SKILL.md"; for f in create-session.sh stop-session.sh; do printf '#!/bin/sh\n' > "$1/scripts/$f"; chmod +x "$1/scripts/$f"; done; }
P1="$ROOT/pf-project"; H1="$ROOT/pf-home1"; mkdir -p "$H1"; mk_ms "$P1/.claude/skills/managed-session"
mkdir -p "$P1/.claude/skills/ak-cook"; touch "$P1/.claude/skills/ak-cook/SKILL.md"
total=$((total + 1)); OUT="$(HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR= "$CHECK" preflight "$P1" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && has "create-session.sh=$P1/.claude/skills/managed-session/scripts/create-session.sh" \
   && has "pending-watch.sh=$(cd "$HERE/.." && pwd -P)/pending-watch.sh" && has "ok ak-cook" && has "MISSING ak-plan" && has "PREFLIGHT PASS"; then
  ok "preflight finds managed-session installed in the project and warns about a missing role skill without failing"
else fail "preflight finds managed-session installed in the project and warns about a missing role skill without failing" "rc=$RC $OUT"; fi

P2="$ROOT/pf-empty"; H2="$ROOT/pf-home2"; mkdir -p "$P2"; mk_ms "$H2/.claude/skills/managed-session"
total=$((total + 1)); OUT="$(HOME="$H2" HERDR_ENV=1 MANAGED_SESSION_DIR= "$CHECK" preflight "$P2" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && has "stop-session.sh=$H2/.claude/skills/managed-session/scripts/stop-session.sh" && ! has "FAIL"; then
  ok "preflight finds managed-session installed only in HOME and exits 0"
else fail "preflight finds managed-session installed only in HOME and exits 0" "rc=$RC $OUT"; fi

total=$((total + 1)); OUT="$(HOME="$H1" HERDR_ENV= MANAGED_SESSION_DIR= "$CHECK" preflight "$P2" 2>&1)"; RC=$?
if [ "$RC" -eq 1 ] && has "FAIL: HERDR_ENV is not 1" && has "FAIL: managed-session skill not installed" && has "PREFLIGHT FAIL"; then
  ok "preflight exits 1 and names each failure when Herdr and managed-session are missing"
else fail "preflight exits 1 and names each failure when Herdr and managed-session are missing" "rc=$RC $OUT"; fi

total=$((total + 1)); OUT="$(cd "$ROOT" && HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR="" "$CHECK" preflight pf-project 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && printf '%s\n' "$OUT" | grep -qxF "Session directory: $P1  (run create-session.sh from here)"; then
  ok "preflight prints the absolute session directory for a relative project path"
else fail "preflight prints the absolute session directory for a relative project path" "rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight prints the machine line and the heavy-run path"
mline() { HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR='' SUPERVISOR_CHECK_NCPU="$1" SUPERVISOR_CHECK_MEM_GB="$2" "$CHECK" preflight "$P1" 2>&1 | grep '^Machine:'; }
OUT="$(HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR='' SUPERVISOR_CHECK_NCPU=10 SUPERVISOR_CHECK_MEM_GB=16 "$CHECK" preflight "$P1" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && printf '%s\n' "$OUT" | grep -qxF "  heavy-run.sh=$HR" \
  && printf '%s\n' "$OUT" | grep -qxF "Machine: 10 cores, 16 GB memory; recommended parallel cap: 2" \
  && [ "$(mline 4 7)" = "Machine: 4 cores, 7 GB memory; recommended parallel cap: 1" ] \
  && [ "$(mline 16 64)" = "Machine: 16 cores, 64 GB memory; recommended parallel cap: 3" ] \
  && [ "$(mline 8 24)" = "Machine: 8 cores, 24 GB memory; recommended parallel cap: 3" ] \
  && [ "$(mline '' 16)" = "Machine: unknown; recommended parallel cap: 2" ]; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

# preflight and the envoy kinds: a stub envoy-peer through ENVOY_PEER_DIR, or none at all.
EPS="$ROOT/stub-envoy-peer"; mkdir -p "$EPS/scripts"
printf '#!/bin/sh\nexit 0\n' > "$EPS/scripts/prompt-wait.sh"
printf '#!/bin/sh\nprintf "codex\\tselectable\\t/x/codex\\nomp\\tnot selectable: flags not verified\\t/x/omp\\ngrok\\tselectable\\t/x/grok\\n"\n' > "$EPS/scripts/probe.sh"
chmod +x "$EPS/scripts/prompt-wait.sh" "$EPS/scripts/probe.sh"
total=$((total + 1)); name="preflight prints the envoy kinds"
OUT="$(HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR='' ENVOY_PEER_DIR="$EPS" "$CHECK" preflight "$P1" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && printf '%s\n' "$OUT" | grep -qx 'Envoy kinds: codex grok' && has "envoy-session.sh=$(cd "$HERE/.." && pwd -P)/envoy-session.sh"; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight does not fail without envoy-peer"
# The checkout has envoy-peer next to this skill: use a copy of the skill without it.
NH="$ROOT/noenvoy-home"; mkdir -p "$NH/.claude/skills"
cp -R "$(cd "$HERE/../.." && pwd -P)" "$NH/.claude/skills/roadmap-supervisor"; rm -rf "$NH/.claude/skills/roadmap-supervisor/scripts/tests"
OUT="$(HOME="$NH" HERDR_ENV=1 MANAGED_SESSION_DIR='' ENVOY_PEER_DIR="$ROOT/none" "$NH/.claude/skills/roadmap-supervisor/scripts/supervisor-check.sh" preflight "$P1" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && has "Envoy kinds: none (every worker tier must be a Claude model)" && has "RESULT: PREFLIGHT PASS"; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

# preflight under a project sandbox: a copy of the skill in a temporary home that the
# project's sandbox settings deny.
SH="$ROOT/sbx-home"; SP="$ROOT/sbx-project"; mkdir -p "$SH/.claude/skills" "$SH/tools/bin" "$SP/.claude"
cp -R "$(cd "$HERE/../.." && pwd -P)" "$SH/.claude/skills/roadmap-supervisor"; rm -rf "$SH/.claude/skills/roadmap-supervisor/scripts/tests"
mk_ms "$SH/.claude/skills/managed-session"
SCHECK="$SH/.claude/skills/roadmap-supervisor/scripts/supervisor-check.sh"
printf '#!/bin/sh\nexit 0\n' > "$SH/tools/bin/fakerunner"; chmod +x "$SH/tools/bin/fakerunner"
GUARD_HOOK='"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"python3 -I /x/scripts/test-run-guard.py"}]}]}'
spf() { OUT="$(HOME="$SH" SUPERVISOR_CHECK_HOME="$SH" HERDR_ENV=1 MANAGED_SESSION_DIR='' PATH="$SH/tools/bin:$PATH" "$SCHECK" preflight "$SP" "$@" 2>&1)"; RC=$?; }

total=$((total + 1)); name="preflight fails when the project sandbox denies the skill folder"
printf '{"sandbox":{"enabled":true,"filesystem":{"denyRead":["~/"]}}}\n' > "$SP/.claude/settings.json"
printf '{%s}\n' "$GUARD_HOOK" > "$SP/.claude/settings.local.json"
spf
if [ "$RC" -eq 1 ] && has "FAIL: worker sessions cannot read this skill's scripts $SH/.claude/skills/roadmap-supervisor/scripts" \
  && has "denyRead ~/ in $SP/.claude/settings.json" && has "to sandbox.filesystem.allowRead in $SP/.claude/settings.local.json" \
  && has "copy the skill into $SP/.claude/skills/" && has "PREFLIGHT FAIL" && ! has "WARN: test-run guard"; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight passes when the skill folder is in the sandbox allow list"
printf '{"sandbox":{"filesystem":{"allowRead":["~/.claude/skills/roadmap-supervisor"]}},%s}\n' "$GUARD_HOOK" > "$SP/.claude/settings.local.json"
spf
if [ "$RC" -eq 0 ] && ! has 'FAIL'; then ok "$name"; else fail "$name" "rc=$RC $OUT"; fi

# Checked in sandboxed sessions: additionalDirectories does not reopen a denied folder, and a
# narrower denyRead wins over a wider allowRead.
total=$((total + 1)); name="preflight follows the sandbox: the narrower path wins, additionalDirectories reopens nothing"
printf '{"permissions":{"additionalDirectories":["%s/.claude/skills"]},%s}\n' "$SH" "$GUARD_HOOK" > "$SP/.claude/settings.local.json"
spf; out1="$OUT"; rc1=$RC
printf '{"sandbox":{"filesystem":{"allowRead":["~/"],"denyRead":["~/.claude/skills"]}},%s}\n' "$GUARD_HOOK" > "$SP/.claude/settings.local.json"
spf; out2="$OUT"; rc2=$RC
printf '{"sandbox":{"enabled":true},"permissions":{"deny":["Read(~/.claude/**)"]}}\n' > "$SP/.claude/settings.json"
printf '{%s}\n' "$GUARD_HOOK" > "$SP/.claude/settings.local.json"
spf
if [ "$rc1" -eq 1 ] && [ "$rc2" -eq 1 ] && printf '%s' "$out2" | grep -qF 'denyRead ~/.claude/skills in' \
  && [ "$RC" -eq 1 ] && has 'Read(~/.claude/**)'; then ok "$name (and reads Read() deny rules)"
else fail "$name (and reads Read() deny rules)" "additionalDirectories: rc=$rc1 /// narrower deny: rc=$rc2 $out2 /// Read(): rc=$RC $OUT"; fi
printf '{"sandbox":{"enabled":true,"filesystem":{"denyRead":["~/"]}}}\n' > "$SP/.claude/settings.json"

total=$((total + 1)); name="preflight fails when the test command's program is under a denied folder"
spf --test 'cd app && timeout 600 NODE_OPTIONS=--max-old-space-size=1024 fakerunner test -- "src/*"'; out1="$OUT"; rc1=$RC
printf '{"sandbox":{"enabled":false,"filesystem":{"denyRead":["~/"]}}}\n' > "$SP/.claude/settings.local.json"
spf --test 'fakerunner test'
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -qF "cannot read the test command's program $SH/tools/bin/fakerunner" \
  && printf '%s' "$out1" | grep -qF "add $SH/tools to sandbox.filesystem.allowRead" \
  && [ "$RC" -eq 0 ] && ! has "FAIL"; then ok "$name (and passes when the sandbox is off)"
else fail "$name (and passes when the sandbox is off)" "rc=$rc1 $out1 /// sandbox off: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight warns when the test-run guard hook is not installed"
if has "WARN: test-run guard hook not installed" && has "references/test-run-guard.md" && [ "$RC" -eq 0 ]; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

total=$((total + 1)); OUT="$(timeout 10 "$CHECK" preflight "$P1" --test 2>&1)"; RC=$?
if [ "$RC" -eq 2 ] && has "--test needs a value"; then ok "preflight refuses --test without a value instead of hanging"
else fail "preflight refuses --test without a value instead of hanging" "rc=$RC $OUT"; fi

total=$((total + 1)); OUT="$(HOME="$H1" HERDR_ENV=1 "$CHECK" preflight "$ROOT/pf-missing" 2>&1)"; RC=$?
if [ "$RC" -eq 1 ] && has "FAIL: no such project folder" && has "PREFLIGHT FAIL"; then
  ok "preflight fails like its other checks when the project folder does not exist"
else fail "preflight fails like its other checks when the project folder does not exist" "rc=$RC $OUT"; fi

# resume and envoy rows: a running row naming a .envoy/runs/ folder needs a background waiter.
total=$((total + 1)); new_repo envoy-resume; name="resume asks for a waiter when an envoy row has none"
ERUN="$R/.envoy/runs/261209-1400-m3-cook-ab12"; mkdir -p "$ERUN"
envoy_json() { printf '{"envoy":{"prompted_at":%s,"settled_at":%s,"last_status":"%s"}}\n' "$1" "$2" "$3" > "$ERUN/run.json"; }
envoy_json '"2026-12-09T14:00:00Z"' null working
printf '# State\n## Config\nsession dir: %s\nheavy-run.sh=%s\nloop: running\n' "$R" "$HR" > "$D/state.md"
printf '| m3-cook | W:p9 | ak:cook | codex:gpt-5.2 (cheaper: mechanical) | briefs/m3-cook.md run=%s | running | |\n| m2-cook | W:p7 | ak:cook | opus | briefs/m2-cook.md | running | |\n' "$ERUN" > "$D/sessions.md"
printf 'W:p7 m2-cook\nW:p9 m3-cook\n' > "$HERDR_STUB_PANES"
run "$CHECK" resume "$D"
if has "wait $ERUN with run_in_background: session m3-cook is an envoy and has no waiter" && has "pane W:p9: open"; then ok "$name"
else fail "$name" "$OUT"; fi

total=$((total + 1)); name="resume asks for no waiter on a Claude row, nor on an envoy row whose waiter runs"
mkdir -p "$ROOT/waiter"; printf '#!/bin/sh\nsleep 30\n' > "$ROOT/waiter/envoy-session.sh"; chmod +x "$ROOT/waiter/envoy-session.sh"
"$ROOT/waiter/envoy-session.sh" wait "$ERUN" & wpid=$!
sleep 0.3; run "$CHECK" resume "$D"; kill "$wpid" 2>/dev/null; wait "$wpid" 2>/dev/null
if ! has "has no waiter" && has "m2-cook"; then ok "$name"
else fail "$name" "$OUT"; fi

total=$((total + 1)); name="resume asks for the brief when the envoy only answered the READY test"
envoy_json '"2026-12-09T14:00:00Z"' '"2026-12-09T14:00:30Z"' done; run "$CHECK" resume "$D"
if has "never sent its brief: write the brief and dispatch it" && ! has "has no waiter" && ! has "no turn outstanding"; then ok "$name"
else fail "$name" "$OUT"; fi

total=$((total + 1)); name="resume asks for a waiter when the envoy's turn ended and its report is not in reports/ yet"
touch "$ERUN/line-sent"; run "$CHECK" resume "$D"; out1="$OUT"
mkdir -p "$D/reports"; printf 'old\n' > "$D/reports/m3-cook.txt"; touch -t 202001010000 "$D/reports/m3-cook.txt"
run "$CHECK" resume "$D"
if printf '%s' "$out1" | grep -q "Envoy m3-cook ended its turn and its report is not in reports/ yet: if this wake-up is its waiter exiting" \
  && printf '%s' "$out1" | grep -q "otherwise start .*wait $ERUN with run_in_background" \
  && has "Envoy m3-cook ended its turn and its report is not in reports/ yet"; then ok "$name"
else fail "$name" "$out1
$OUT"; fi

total=$((total + 1)); name="resume asks for no waiter once the report was copied, and for one only after the operator action when it was blocked"
touch "$ERUN/line-sent"; sleep 1; cp "$ERUN/run.json" "$D/reports/m3-cook.txt"; run "$CHECK" resume "$D"; out1="$OUT"
envoy_json '"2026-12-09T14:00:00Z"' null blocked; run "$CHECK" resume "$D"
if ! has "has no waiter" && has "is an envoy last seen at a sign-in, trust or approval screen: if its A<n> is still open" \
  && ! printf '%s' "$out1" | grep -q "with run_in_background" && printf '%s' "$out1" | grep -q "envoy m3-cook: no turn outstanding; its last report is copied to"; then ok "$name"
else fail "$name" "$out1
$OUT"; fi

total=$((total + 1)); name="resume sends an envoy row whose run folder has no run.json to the gone rule"
rm -f "$ERUN/run.json"; run "$CHECK" resume "$D"
if has "has no readable run.json: follow \"Gone, or cannot continue\"" && ! has "has no waiter"; then ok "$name"
else fail "$name" "$OUT"; fi

# preflight's Secrets block, with the stub ak and claude on PATH.
SPJ="$ROOT/sec-project"; mkdir -p "$SPJ/.claude"
MSD="$P1/.claude/skills/managed-session"
pfs() { OUT="$(env -u AGENTKIT_SECRETS_INJECT_AUTO_ALLOW HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR="$MSD" "$CHECK" preflight "$SPJ" "$@" 2>&1)"; RC=$?; }
trust() { printf '{"schema_version":1,"kind":"secrets.trust","data":{"adapter":"claude","pinned":true,"binaries":[{"path":"%s","fingerprint":"%s"}]}}\n' "$1" "$2" > "$AK_STUB_TRUST"; }
listed() { printf '{"schema_version":1,"kind":"secrets.list","data":[%s]}\n' "$(for r in "$@"; do printf '{"ref":"%s","hint":"…abcd"},' "$r"; done | sed 's/,$//')" > "$AK_STUB_LIST"; }
CLAUDE_FP="sha256:$(shasum -a 256 "$ROOT/bin/claude" | cut -d' ' -f1)"

total=$((total + 1)); name="preflight without --secrets prints the Secrets block and only warns"
pfs
if [ "$RC" -eq 0 ] && has "Secrets:" && has "  ak: $ROOT/bin/ak" && has "  hook: missing (no .claude/hooks/secrets-inject.cjs)" \
  && has "  claude pin: unpinned" && has "WARN: secrets not ready here (hook missing, not an AK project, claude unpinned)" \
  && ! has "FAIL" && has "PREFLIGHT PASS"; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight --secrets fails on a missing hook, an unwired hook and a missing AK marker"
pfs --secrets 'X_A'; out1="$OUT"; rc1=$RC
mkdir -p "$SPJ/.claude/hooks"; touch "$SPJ/.claude/hooks/secrets-inject.cjs"; printf '{}\n' > "$SPJ/.claude/settings.json"
pfs --secrets 'X_A'
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -qF "FAIL: secrets: the secrets-inject hook is not ready" \
  && printf '%s' "$out1" | grep -qF "has no .agentkit/ownership.json" && printf '%s' "$out1" | grep -qF "PREFLIGHT FAIL" \
  && [ "$RC" -eq 1 ] && has "hook: missing (not wired in .claude/settings.json, settings.local.json or ~/.claude/settings.json)" && has "FAIL: secrets: the secrets-inject hook"
then ok "$name"; else fail "$name" "no hook: rc=$rc1 $out1 /// unwired: rc=$RC $OUT"; fi

printf '{"hooks":{"PreToolUse":[{"matcher":"Bash|WebFetch","hooks":[{"type":"command","command":"node .claude/hooks/secrets-inject.cjs"}]}]}}\n' > "$SPJ/.claude/settings.local.json"
mkdir -p "$SPJ/.agentkit"; printf '{"version":1,"project_id":"sec","files":[]}\n' > "$SPJ/.agentkit/ownership.json"

total=$((total + 1)); name="preflight --secrets fails when claude is unpinned or the pin is stale"
printf '{"schema_version":1,"kind":"secrets.trust","data":{"adapter":"claude","pinned":false}}\n' > "$AK_STUB_TRUST"; listed X_A
pfs --secrets 'X_A'; out1="$OUT"; rc1=$RC
trust "$ROOT/other/claude" "$CLAUDE_FP"; pfs --secrets 'X_A'; out2="$OUT"; rc2=$RC
trust "$ROOT/bin/claude" "sha256:0000000000000000000000000000000000000000000000000000000000000000"; pfs --secrets 'X_A'
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -qF "claude pin: unpinned" && printf '%s' "$out1" | grep -qF "ak secrets trust claude --refresh" \
  && [ "$rc2" -eq 1 ] && printf '%s' "$out2" | grep -qF "claude pin: stale (pinned $ROOT/other/claude; claude on PATH is $ROOT/bin/claude)" \
  && [ "$RC" -eq 1 ] && has "claude pin: stale ($ROOT/bin/claude changed since it was pinned)" && has "grant-secrets.sh again"
then ok "$name"; else fail "$name" "unpinned: rc=$rc1 $out1 /// other path: rc=$rc2 $out2 /// other hash: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight --secrets names each missing ref, and passes when hook, marker, pin and refs are ready"
trust "$ROOT/bin/claude" "$CLAUDE_FP"; listed X_A
pfs --secrets 'X_A X_B'; out1="$OUT"; rc1=$RC
listed X_A X_B; pfs --secrets 'X_A X_B'
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -qF "refs: X_A ok, X_B MISSING" \
  && printf '%s' "$out1" | grep -qF "FAIL: secrets: ref X_B is not stored. Fix: \`ak secrets set X_B\`" \
  && ! printf '%s' "$out1" | grep -qF "ref X_A is not stored" \
  && [ "$RC" -eq 0 ] && has "claude pin: ok" && has "hook: ok" && has "ak project: ok" && ! has "FAIL" && ! has "WARN: secrets not ready" && has "PREFLIGHT PASS"
then ok "$name"; else fail "$name" "X_B missing: rc=$rc1 $out1 /// all ready: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight --secrets warns, without failing, while the hook would ask before each secret command"
out1="$OUT"
OUT="$(AGENTKIT_SECRETS_INJECT_AUTO_ALLOW=1 HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR="$MSD" "$CHECK" preflight "$SPJ" --secrets 'X_A X_B' 2>&1)"; RC=$?
if printf '%s' "$out1" | grep -qF "auto-allow: off" && printf '%s' "$out1" | grep -qF "WARN: secrets: AGENTKIT_SECRETS_INJECT_AUTO_ALLOW is not 1" \
  && [ "$RC" -eq 0 ] && has "auto-allow: on" && ! has "WARN: secrets"; then ok "$name"
else fail "$name" "off: $out1 /// on: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight refuses a bad ref name or an empty --secrets with exit 2"
pfs --secrets 'bad-name'; out1="$OUT"; rc1=$RC; pfs --secrets ' '
if [ "$rc1" -eq 2 ] && printf '%s' "$out1" | grep -qF "bad ref name 'bad-name'" && [ "$RC" -eq 2 ]; then ok "$name"
else fail "$name" "rc=$rc1 $out1 /// empty: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight without ak on PATH warns, and fails with --secrets"
NOAK_PATH="$(printf '%s' "$PATH" | tr ':' '\n' | while IFS= read -r d; do [ -n "$d" ] && [ ! -x "$d/ak" ] && printf '%s:' "$d"; done)"
OUT="$(PATH="$NOAK_PATH" HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR="$MSD" "$CHECK" preflight "$SPJ" 2>&1)"; RC=$?; out1="$OUT"; rc1=$RC
OUT="$(PATH="$NOAK_PATH" HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR="$MSD" "$CHECK" preflight "$SPJ" --secrets 'X_A' 2>&1)"; RC=$?
if [ "$rc1" -eq 0 ] && printf '%s' "$out1" | grep -qF "  ak: missing" && printf '%s' "$out1" | grep -qF "WARN: secrets not ready here (ak missing" \
  && [ "$RC" -eq 1 ] && has "FAIL: secrets: ak is not on PATH"; then ok "$name"
else fail "$name" "no flag: rc=$rc1 $out1 /// --secrets: rc=$RC $OUT"; fi

# grant-script: a file of grant commands for the operator, never run, never a value.
total=$((total + 1)); name="grant-script writes one --repo grant per ref, mode 700, ignored by git, and nothing else"
new_repo grants; listed X_A X_B
run "$CHECK" grant-script "$D" --ttl 7d X_A X_B; GS="$D/grant-secrets.sh"
mode="$(stat -f '%Lp' "$GS" 2>/dev/null || stat -c '%a' "$GS" 2>/dev/null)"
body="$(grep -v '^#' "$GS" 2>/dev/null)"
want="$(printf 'set -euo pipefail\ncd %q\nak secrets grant X_A --agent claude --repo --ttl 7d\nak secrets grant X_B --agent claude --repo --ttl 7d' "$R")"
if [ "$RC" -eq 0 ] && has "with 2 grant(s) for 7d; not run" && [ "$mode" = 700 ] && [ "$body" = "$want" ] \
  && head -n 1 "$GS" | grep -qx '#!/usr/bin/env bash' && bash -n "$GS" \
  && [ -z "$(g status --porcelain --untracked-files=all -- plans | grep grant-secrets)" ]; then ok "$name"
else fail "$name" "rc=$RC mode=$mode $OUT /// $(cat "$GS" 2>/dev/null)"; fi

total=$((total + 1)); name="grant-script refuses a bad ref, a bad ttl, no ref, and a folder without setup"
rm -f "$GS"; bad=""
for args in "--ttl 7d x_a" "--ttl 7d X-A" "--ttl 7days X_A" "--ttl 0d X_A" "--ttl d X_A" "--ttl 7d" "X_A"; do
  # shellcheck disable=SC2086
  "$CHECK" grant-script "$D" $args > /dev/null 2>&1; rc=$?
  [ "$rc" -eq 2 ] || bad="$bad [$args: rc=$rc]"
done
mkdir -p "$ROOT/nosetup"; "$CHECK" grant-script "$ROOT/nosetup" --ttl 7d X_A > /dev/null 2>&1; rc=$?
run "$CHECK" grant-script "$D" --ttl 7d X_A X_C
if [ -z "$bad" ] && [ ! -e "$GS" ] && [ "$rc" -eq 2 ] && [ ! -e "$ROOT/nosetup/grant-secrets.sh" ] \
  && [ "$RC" -eq 2 ] && has "not stored yet: X_C"; then ok "$name (and a ref that is not stored)"
else fail "$name" "$bad nosetup rc=$rc /// unstored: rc=$RC $OUT"; fi

# secrets-marker: a worktree gets the main checkout's AK marker, once.
total=$((total + 1)); name="secrets-marker copies the AK marker into a worktree once, and refuses without one"
new_repo marker; WT="$ROOT/marker-wt"; g worktree add -q "$WT" -b wt 2>/dev/null
run "$CHECK" secrets-marker "$WT"; out1="$OUT"; rc1=$RC; [ -e "$WT/.agentkit" ] && rc1=9
mkdir -p "$R/.agentkit"; printf '{"version":1,"project_id":"marker","files":[]}\n' > "$R/.agentkit/ownership.json"
run "$CHECK" secrets-marker "$WT"; out2="$OUT"; rc2=$RC
run "$CHECK" secrets-marker "$WT"; out3="$OUT"; rc3=$RC
run "$CHECK" secrets-marker "$R"
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -qF "not an AK project" \
  && [ "$rc2" -eq 0 ] && cmp -s "$R/.agentkit/ownership.json" "$WT/.agentkit/ownership.json" \
  && printf '%s' "$out2" | grep -qF "added /.agentkit/ to" && [ -z "$(git -C "$WT" status --porcelain)" ] \
  && [ "$rc3" -eq 0 ] && printf '%s' "$out3" | grep -qF "already exists" \
  && [ "$RC" -eq 0 ] && has "is the main checkout; nothing to copy" && g worktree remove "$WT" 2>/dev/null; then ok "$name (and the worktree still removes)"
else fail "$name" "no marker: rc=$rc1 $out1 /// copy: rc=$rc2 $out2 /// again: rc=$rc3 $out3 /// main: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight never prints a value hint, and setup refuses a secret reference in the test command"
listed X_A X_B; pfs --secrets 'X_A X_B'; out1="$OUT"
new_repo refuse; run "$CHECK" setup "$D" --repo "$R" --main main --test 'API_TOKEN=${secret:X_A} sh test.sh'
if ! printf '%s' "$out1" | grep -q 'abcd' && [ "$RC" -eq 2 ] && has "must not hold a secret reference" \
  && grep -q '^test=sh test.sh$' "$D/.check/conf"; then ok "$name"
else fail "$name" "preflight: $out1 /// setup: rc=$RC $OUT"; fi

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
