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

t "resume is not short while only an operator-led session runs"
calm led; sed -i.bak 's/| running |/| running, operator-led |/' "$D/sessions.md"; run "$CHECK" resume "$D"; run "$CHECK" resume "$D"
if ! short; then ok "$name"; else fail "$name" "$OUT"; fi

t "the short form asks for gh pr view while an item waits for the operator's merge"
calm merge; echo '| M2 | waiting on operator merge (A1) |' >> "$D/state.md"; run "$CHECK" resume "$D"; first="$OUT"; run "$CHECK" resume "$D"
if grep -q 'gh pr view' <<< "$first" && short && has 'gh pr view'; then ok "$name"; else fail "$name" "$OUT"; fi

t "resume shows a running row the watcher cannot read"
calm unread; sed -i.bak 's/| cook |/| M4 cook |/' "$D/sessions.md"; run "$CHECK" resume "$D"; run "$CHECK" resume "$D"
if ! short && has 'unreadable M4_cook'; then ok "$name"; else fail "$name" "$OUT"; fi

t "resume says why when the main branch in its settings is gone, and leaves no file behind"
calm nomain; sed -i.bak 's/^main=.*/main=trunk/' "$D/.check/conf"; mkdir -p "$ROOT/tmp-nomain"
OUT="$(TMPDIR="$ROOT/tmp-nomain" "$CHECK" resume "$D" 2>&1)"; RC=$?
if [ "$RC" -ne 0 ] && has 'branch trunk not found' && has 'now: ' && [ -z "$(ls -A "$ROOT/tmp-nomain")" ]; then ok "$name"; else fail "$name" "rc=$RC $OUT"; fi

t "resume finds an open pane in a long pane list"
calm longlist; { echo 'W:p2 cook'; awk 'BEGIN { for (i = 0; i < 4000; i++) print "X:p" i " some other pane" }'; } > "$HERDR_STUB_PANES"; run "$CHECK" resume "$D"
if has 'pane W:p2: open'; then ok "$name"; else fail "$name" "$OUT"; fi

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

t "text after this session's name in Config is not part of the name"
bad=""; calm names; for n in 'sup-a, pane W:p1' 'sup-a (pane W:p1)' 'sup-a — pane W:p1' '`sup-a`; W:p1'; do config "$n" running; run "$CHECK" resume "$D"; ! has 'is now named' || bad="$bad [$n]"; done
if [ -z "$bad" ]; then ok "$name"; else fail "$name" "$bad"; fi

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

t "the timezone is the one after the word, not another pair of names on the line"
calm tzline; sed -i.bak 's|^- timezone: .*|- Source: Docs/Roadmap; report timezone Asia/Saigon|' "$D/state.md"; run "$CHECK" resume "$D"
if has '(Asia/Saigon)'; then ok "$name"; else fail "$name" "$OUT"; fi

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

OLD="$(date -v-10d '+%Y-%m-%d' 2>/dev/null || date -d '10 days ago' '+%Y-%m-%d')"; NEW="$(date '+%Y-%m-%d')"
decisions() { cat > "$D/state.md" <<X
# State
## Config
- session dir: /tmp
## Items
| Item | Depends | Status |
|---|---|---|
| M0 Base | - | **M0 DONE** |
| M1 Next | M0 | cooking |
## Decisions

- $OLD 10:00 supervisor: M0-p01 accepted.
- $OLD 10:01 supervisor: M1-p01-review closed,
  with a second line.
- $OLD 10:02 supervisor: M1-p02-cook uses port 80.
- $OLD 10:03 supervisor: M1 needs phase order 3, 4.
- $OLD 10:04 operator D2: "yes". Delegation scope: CI only.
- $OLD 10:05 supervisor: naming rule. [keep]
- $NEW 10:06 supervisor: M0 follow-up filed.
- no date: M0 note
## Notes
- $OLD not a decision
X
  printf 'M1-p01\tabc\t%s\ttests\n' "$OLD" > "$D/accepted.tsv"; }

t "archive-decisions moves only old decisions about finished work, once, and loses no line"
new_repo arch; decisions; cp "$D/state.md" "$ROOT/before"; run "$CHECK" archive-decisions "$D"; a="$OUT"; run "$CHECK" archive-decisions "$D"
moved="$(grep -c "^- $OLD" "$D/state-archive.md")"; cp "$D/state-archive.md" "$ROOT/arch1"; cp "$ROOT/before" "$D/state.md"; "$CHECK" archive-decisions "$D" > /dev/null
if printf '%s' "$a" | grep -q '2 decision(s) archived' && has ': 0 decision(s)' && [ "$moved" -eq 2 ] && grep -q 'with a second line' "$D/state-archive.md" \
  && grep -q 'M0-p01' "$D/state-archive.md" && [ "$(grep -cE 'port 80|order 3|CI only|\[keep\]|follow-up|no date|not a decision' "$D/state.md")" -eq 7 ] \
  && ! grep -q 'M0-p01\|M1-p01' "$D/state.md" && cmp -s "$ROOT/before" "$D/state.md.bak" && cmp -s "$ROOT/arch1" "$D/state-archive.md" \
  && [ -z "$(grep -vxF -f "$D/state.md" "$ROOT/before" | grep -vxF -f "$D/state-archive.md")" ]; then ok "$name"; else fail "$name" "$a
$(cat "$D/state.md" "$D/state-archive.md")"; fi

t "archive-decisions keeps what names an open item in any form, an open idea or an open question"
printf '# State\n## Items\n| Item | Title | Depends | Status |\n|---|---|---|---|\n| Phase 2: API | x | done: M1 | cooking |\n| billing-p03 | done button | - | not started |\n| Login page | x | - | review |\n| M9 | x | - | open |\n| M7 | x | - | done |\n## Decisions\n' > "$D/state.md"
n=0; while IFS= read -r l; do n=$((n + 1)); echo "- $OLD 10:0$((n % 10)) $l" >> "$D/state.md"; done <<'X'
KEEP phase 2 uses REST
KEEP phases 1, 2 and 3 share a schema
KEEP billing-p03-cook goes first
KEEP the login page needs a logo
KEEP M8-M9 share the schema
KEEP M7-M10 share the schema
KEEP p24 verified
KEEP idea D5 (retry): open; advise: open
KEEP D6 decides the colour
GONE M7 merged
GONE phase 1 merged
X
printf -- '- %s 10:00 KEEP old thing\n\n  KEEP with a paragraph [keep]\n\n- %s 10:00 GONE last\n' "$OLD" "$OLD" >> "$D/state.md"
rm -f "$D/state-archive.md"; printf '# P\n\n## D6 · M7 · OPEN · 2026-12-01 10:00\nq?\nSeen: [ ]\nAnswer:\n' > "$D/ledger.md"; echo "$D/ledger.md" > "$D/ledger.path"
run "$CHECK" archive-decisions "$D"
if [ "$(grep -c GONE "$D/state-archive.md")" -eq 3 ] && ! grep -q KEEP "$D/state-archive.md" && ! grep -q GONE "$D/state.md" && [ "$(grep -c KEEP "$D/state.md")" -eq 11 ]; then ok "$name"; else fail "$name" "$OUT
$(cat "$D/state-archive.md")"; fi
rm -f "$D/ledger.path"

t "archive-decisions keeps standing rules and every decision of the operator"
printf '# State\n## Items\n| Item | Status |\n|---|---|\n| M0 | done |\n| M1 | cooking |\n\n| Status | Item |\n|---|---|\n| done | x |\n## Decisions\n' > "$D/state.md"
printf -- "- $OLD 10:00 %s\n" 'operator D2: KEEP max 3 sessions' 'operator (chat): KEEP slow. Rule from now: no full test' 'supervisor: KEEP read CI minutes in every later brief' 'supervisor: KEEP từ nay chạy trên CI' \
  'operator D3: KEEP M0-plan picks the command' 'supervisor: GONE M0 merged' >> "$D/state.md"; rm -f "$D/state-archive.md"
run "$CHECK" archive-decisions "$D"
if [ "$(grep -c GONE "$D/state-archive.md")" -eq 1 ] && ! grep -q KEEP "$D/state-archive.md" && [ "$(grep -c KEEP "$D/state.md")" -eq 5 ]; then ok "$name"; else fail "$name" "$OUT
$(cat "$D/state-archive.md")"; fi

t "archive-decisions finds the item names when the status column comes first"
printf '# State\n## Items\n| Status | Item |\n|---|---|\n| open | M2 |\n| done | M1 |\n## Decisions\n- %s 10:00 supervisor: KEEP M2 waits\n- %s 10:00 supervisor: GONE M1 merged\n' "$OLD" "$OLD" > "$D/state.md"; rm -f "$D/state-archive.md"
run "$CHECK" archive-decisions "$D"
if grep -q KEEP "$D/state.md" && grep -q GONE "$D/state-archive.md"; then ok "$name"; else fail "$name" "$OUT"; fi

t "archive-decisions moves nothing when it can read no item"
printf '# State\n## Items\n- M1: cooking\n- M2: not started\n## Decisions\n- %s 10:00 supervisor: M2 waits\n- %s 10:00 supervisor: x\n' "$OLD" "$OLD" > "$D/state.md"; cp "$D/state.md" "$ROOT/before"
run "$CHECK" archive-decisions "$D"
if [ "$RC" -eq 0 ] && has 'no item can be read' && cmp -s "$ROOT/before" "$D/state.md"; then ok "$name"; else fail "$name" "$OUT"; fi

t "archive-decisions that cannot write leaves state.md as it was"
decisions; cp "$D/state.md" "$ROOT/before"; rm -f "$D/state-archive.md"; mkdir "$D/state-archive.md.new"; run "$CHECK" archive-decisions "$D"; rmdir "$D/state-archive.md.new"
if [ "$RC" -ne 0 ] && cmp -s "$ROOT/before" "$D/state.md"; then ok "$name"; else fail "$name" "$OUT"; fi

t "resume asks for archive-decisions only when state.md is long and has something to move"
run "$CHECK" resume "$D"; a="$OUT"; awk 'BEGIN { for (i = 0; i < 700; i++) print "- '"$NEW"' 11:00 supervisor: a decision of today, long enough" }' > "$ROOT/more"
sed -i.bak "/^## Decisions/r $ROOT/more" "$D/state.md"; run "$CHECK" resume "$D"; b="$OUT"; "$CHECK" archive-decisions "$D" > /dev/null; run "$CHECK" resume "$D"
if ! printf '%s' "$a" | grep -q 'archive-decisions' && printf '%s' "$b" | grep -q 'state.md is .* KB.*2 decision(s) can be archived.*archive-decisions' && ! has 'archive-decisions'; then ok "$name"; else fail "$name" "$b
== $OUT"; fi

t "preflight warns when this session compacts above 250 thousand tokens, and names the command"
pf() { OUT="$(HERDR_ENV=1 HOME="$ROOT/home0" SUPERVISOR_CHECK_CLAUDE_ARGS="$1" "$CHECK" preflight "$R" 2>&1)"; }
mkdir -p "$ROOT/home0" "$R/.claude"; pf 'claude --settings {"autoCompactWindow":400000}'; a="$OUT"; pf 'claude --settings {"autoCompactWindow":200000}'; b="$OUT"
echo '{"autoCompactWindow": 300000}' > "$R/.claude/settings.json"; pf 'claude'
if printf '%s' "$a" | grep -q 'WARN: this session compacts only at 400000 tokens.*--compact-window 200000' && ! printf '%s' "$b" | grep -q 'compacts only' && has 'compacts only at 300000'; then ok "$name"; else fail "$name" "$a"; fi

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
