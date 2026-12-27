#!/usr/bin/env bash
# Tests for what supervisor-check.sh resume says after a wake-up: the short form, sleep, the
# worker watcher, the session name and permission mode, the heavy-run lock, the time and the
# overnight mode (helpers in lib-supervisor-check.sh). No model, no real Herdr.
# shellcheck source=SCRIPTDIR/lib-supervisor-check.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib-supervisor-check.sh"

t() { name="$1"; total=$((total + 1)); }
utc() { date -u -r "$1" '+%Y-%m-%dT%H:%M:%S.000Z' 2>/dev/null || date -u -d "@$1" '+%Y-%m-%dT%H:%M:%S.000Z'; }
agent() { printf '{"result":{"agents":[{"pane_id":"W:p2","agent":"claude","agent_status":"%s","agent_session":{"value":"sid-cook"}}]}}' "$1" > "$HERDR_STUB_AGENTS"; }
# transcript <session id> <mode> [error kind]
transcript() {
  mkdir -p "$WORKER_WATCH_CLAUDE_DIR/projects/-p"
  { printf '{"type":"permission-mode","permissionMode":"%s"}\n' "$2"
    if [ -n "${3:-}" ]; then printf '{"type":"assistant","timestamp":"%s","isApiErrorMessage":true,"error":"%s","message":{"content":[]}}\n' "$(utc "$(date +%s)")" "$3"
    else printf '{"type":"assistant","timestamp":"%s","message":{"content":[]}}\n' "$(utc "$(date +%s)")"; fi
  } > "$WORKER_WATCH_CLAUDE_DIR/projects/-p/$1.jsonl"
}
config() { printf '# State\n## Config\n- this session: %s\n- timezone: Asia/Saigon\n- session dir: /tmp/project\n- scripts: /skill/scripts/heavy-run.sh\n- loop: %s\n## Items\n' "$1" "$2" > "$D/state.md"; }
# calm <name>: a run with one working worker, both watchers on, nothing to do.
calm() {
  new_repo "$1"; config sup-a running
  printf '| name | pane | status |\n|---|---|---|\n| cook | W:p2 | running |\n' > "$D/sessions.md"
  echo 'W:p2 cook' > "$HERDR_STUB_PANES"; agent working
  rm -rf "$WORKER_WATCH_CLAUDE_DIR"; mkdir -p "$WORKER_WATCH_CLAUDE_DIR/sessions"
  printf '{"pid":1,"sessionId":"sid-sup","name":"sup-a"}' > "$WORKER_WATCH_CLAUDE_DIR/sessions/1.json"
  transcript sid-sup bypassPermissions; transcript sid-cook bypassPermissions
  "$PW" init "$D" --session "$1" > /dev/null 2>&1
  # Stand-ins for both watchers: only their PID files and process names are looked at.
  mkdir -p "$D/.pending-state" "$D/.worker-watch"
  bash -c "exec -a 'pending-watch.sh watch $ROOT' sleep 300" & echo "$!" > "$D/.pending-state/pid"
  bash -c "exec -a 'worker-watch.sh watch $ROOT' sleep 300" & echo "$!" > "$D/.worker-watch/pid"; disown -a; sleep 0.2
}
short() { printf '%s\n' "$OUT" | head -n 1 | grep -q '^NO CHANGE'; }

t "resume is at most 6 lines when nothing changed, and --full always prints everything"
calm short; run "$CHECK" resume "$D"; first="$OUT"; run "$CHECK" resume "$D"; second="$OUT"; run "$CHECK" resume "$D" --full
if ! printf '%s' "$first" | grep -q 'NO CHANGE' && printf '%s' "$first" | grep -q 'Rules that were broken' \
  && printf '%s\n' "$second" | head -n 1 | grep -q '^NO CHANGE since the last resume (20' && [ "$(printf '%s\n' "$second" | grep -c .)" -le 6 ] \
  && printf '%s' "$second" | grep -q 'load: 1.50' && printf '%s' "$second" | grep -q '1 session(s) running; worker watcher: on' \
  && printf '%s' "$second" | grep -q '3600 s' && has "Rules that were broken" && ! has "NO CHANGE"; then ok "$name"
else fail "$name" "$first
== $second
== $OUT"; fi

t "resume prints everything again when main, the ledger, a pane or the load level changed"
bad=""
changed() { run "$CHECK" resume "$D"; ! short || bad="$bad $1"; run "$CHECK" resume "$D"; short || bad="$bad after-$1"; }
echo z > "$R/src/n.py"; g add src; g commit -q -m "feat: n"; changed main
printf 'M1\nWhich one?\n- A\nBlocks: M1\n' > "$ROOT/q.txt"; "$PW" add "$D" --file "$ROOT/q.txt" > /dev/null 2>&1; changed ledger
printf '{"result":{"agents":[{"pane_id":"W:p2","agent_status":"working","agent_session":{"value":"sid-cook"}},{"pane_id":"W:p9"}]}}' > "$HERDR_STUB_AGENTS"
run "$CHECK" resume "$D"; short || bad="$bad other-pane"
export SUPERVISOR_CHECK_LOADAVG=60; run "$CHECK" resume "$D"; ! short || bad="$bad high"; run "$CHECK" resume "$D"; ! short || bad="$bad high-again"
export SUPERVISOR_CHECK_LOADAVG=1.50; changed calm-again
if [ -z "$bad" ] && has 'D1'; then ok "$name"; else fail "$name" "wrong:$bad
$OUT"; fi

t "resume is not short while no session runs and the loop is not paused"
sed -i.bak 's/| running |/| stopped |/' "$D/sessions.md"; run "$CHECK" resume "$D"; run "$CHECK" resume "$D"; short; a=$?
config sup-a paused; run "$CHECK" resume "$D"; run "$CHECK" resume "$D"
if [ "$a" -ne 0 ] && short && has 'schedule no wake-up'; then ok "$name"; else fail "$name" "a=$a $OUT"; fi

t "resume asks for the worker watcher when a session runs without one, and prints its events"
calm watcher; kill "$(cat "$D/.worker-watch/pid")"; rm -rf "$D/.worker-watch"; agent blocked; run "$CHECK" resume "$D"; run "$CHECK" resume "$D"
if has 'worker watcher: off' && has 'worker-watch: blocked cook W:p2' && has "worker-watch.sh watch $D" && ! short; then ok "$name"; else fail "$name" "$OUT"; fi

t "resume reports a sleep once and names the session it cut"
calm slept; run "$CHECK" resume "$D"; agent idle; transcript sid-cook bypassPermissions server_error
now="$(date +%s)"; OUT="$(SUPERVISOR_CHECK_WAKETIME=$((now + 5)) SUPERVISOR_CHECK_SLEEPTIME=$((now - 3595)) "$CHECK" resume "$D" 2>&1)"; a="$OUT"
echo $((now + 10)) > "$D/.check/last-resume"
OUT="$(SUPERVISOR_CHECK_WAKETIME=$((now + 5)) SUPERVISOR_CHECK_SLEEPTIME=$((now - 3595)) "$CHECK" resume "$D" 2>&1)"
if printf '%s' "$a" | grep -q 'machine: slept since the last resume.*after 60 min' && printf '%s' "$a" | grep -q 'cut the turn of: cook (W:p2)' && ! has 'machine: slept'; then ok "$name"; else fail "$name" "$a
== $OUT"; fi

t "resume says when this session's name is not the one in Config"
calm named; config 'old-name (since the reboot; before that sup-a)' running; run "$CHECK" resume "$D"
if has 'this session: sup-a (Config says old-name)' && has 'write the new name into Config'; then ok "$name"; else fail "$name" "$OUT"; fi

t "resume warns when this session and a worker run in different permission modes"
calm modes; transcript sid-sup auto; run "$CHECK" resume "$D"
if has 'WARN: this session runs in permission mode auto, but cook (bypassPermissions)' && has 'not SendMessage'; then ok "$name"; else fail "$name" "$OUT"; fi

t "resume warns while the heavy-run lock is held for more than 60 minutes"
calm locked; mkdir -p "$HEAVY_RUN_LOCK"
printf 'pid=%s\nsince=x\nepoch=%s\ncwd=/w\ncmd=pnpm test\n' "$$" "$(( $(date +%s) - 3700 ))" > "$HEAVY_RUN_LOCK/owner"
run "$CHECK" resume "$D"; run "$CHECK" resume "$D"; rm -rf "$HEAVY_RUN_LOCK"
if has 'WARN: the heavy-run lock has been held for 61 minutes: PID' && has '/w: pnpm test' && has '0 waiting' && ! short; then ok "$name"; else fail "$name" "$OUT"; fi

t "resume reads Loop: Paused in any case, and prints the time in the Config timezone"
calm loopcase; printf '# State\n## Config\n- session dir: /x\n- heavy-run.sh\n- Timezone: Asia/Tokyo\n- Loop: Paused 2026-12-01\n' > "$D/state.md"; run "$CHECK" resume "$D"
if has 'loop: paused' && has 'The loop is paused' && has "now: $(TZ=Asia/Tokyo date '+%Y-%m-%d %H:')" && has '(Asia/Tokyo)'; then ok "$name"; else fail "$name" "$OUT"; fi

t "resume works on a run folder from before the worker watcher"
new_repo oldrun; config sup-a running; printf '| cook | W:p2 | running |\n' > "$D/sessions.md"; agent working; run "$CHECK" resume "$D"
if [ "$RC" -eq 0 ] && has 'worker-watch.sh watch' && [ ! -e "$D/.worker-watch" ]; then ok "$name"; else fail "$name" "$OUT"; fi

t "preflight fails outside a git repository, and only warns when the repository is one level down"
OUT="$(HERDR_ENV=1 "$CHECK" preflight "$SUPERVISOR_HOME/.." 2>&1)"; mkdir -p "$ROOT/plain" "$ROOT/holder"; git init -q "$ROOT/holder/app"
OUT="$(HERDR_ENV=1 "$CHECK" preflight "$ROOT/plain" 2>&1)"; a="$OUT"; OUT="$(HERDR_ENV=1 "$CHECK" preflight "$ROOT/holder" 2>&1)"
if printf '%s' "$a" | grep -q 'FAIL: .*/plain is not a git repository' && printf '%s' "$a" | grep -q 'PREFLIGHT FAIL' \
  && has 'is not a git repository; give setup --repo the one the work is in: app' && has 'worker-watch.sh=' && has 'overnight.sh=' && has 'Power: '; then ok "$name"; else fail "$name" "$a
== $OUT"; fi

t "resume shows the overnight mode and warns on battery; setup, preflight and resume never keep the machine awake"
calm night; printf '#!/usr/bin/env bash\necho "$*" >> "%s/caffeinate.log"\nsleep 60\n' "$ROOT" > "$ROOT/bin/caffeinate"
printf '#!/usr/bin/env bash\necho "Now drawing from '"'"'Battery Power'"'"'"\n' > "$ROOT/bin/pmset"; chmod +x "$ROOT/bin/caffeinate" "$ROOT/bin/pmset"
run "$CHECK" resume "$D"; a="$OUT"; HERDR_ENV=1 "$CHECK" preflight "$R" > /dev/null 2>&1; "$CHECK" setup "$D" --repo "$R" --main main > /dev/null
none=1; [ -e "$ROOT/caffeinate.log" ] || none=0
if [ "$(uname -s)" = Darwin ]; then
  "$HERE/../overnight.sh" on "$D" --until "$(date -r $(( $(date +%s) + 3600 )) '+%H:%M')" > /dev/null; run "$CHECK" resume "$D"; "$HERE/../overnight.sh" off "$D" > /dev/null
else OUT="overnight: until x WARN: overnight mode is on but the machine runs on battery"; fi
if [ "$none" -eq 0 ] && ! printf '%s' "$a" | grep -q 'overnight:' && has 'overnight: until ' && has 'WARN: overnight mode is on but the machine runs on battery'; then ok "$name"; else fail "$name" "none=$none $OUT"; fi

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
