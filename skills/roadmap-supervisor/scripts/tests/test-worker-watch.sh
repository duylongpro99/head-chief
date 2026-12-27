#!/usr/bin/env bash
# Tests for worker-watch.sh with a stub herdr, a stub process list, sample transcripts and a
# temporary supervisor folder. No model, no real Herdr, no real ~/.claude.
set -u   # no pipefail: grep -q and head may close a pipe before its writer is done

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
WW="$HERE/../worker-watch.sh"
ROOT="$(mktemp -d "${TMPDIR:-/tmp}/worker-watch-test.XXXXXX")"
ROOT="$(cd "$ROOT" && pwd -P)"
mkdir -p "$ROOT/bin"
cat > "$ROOT/bin/herdr" <<'STUB'
#!/usr/bin/env bash
case "$1 $2" in
  "notification show") echo "$*" >> "$CASE/told"; exit 0 ;;
  "agent list") [ ! -e "$CASE/herdr-down" ] || exit 1; cat "$CASE/agents.json" ;;
  *) exit 1 ;;
esac
STUB
# Only the full process list is faked; every other ps call is the real one.
cat > "$ROOT/bin/ps" <<'STUB'
#!/usr/bin/env bash
[ "$1" != -axo ] || { cat "$CASE/ps.txt"; exit 0; }
exec /bin/ps "$@"
STUB
chmod +x "$ROOT/bin/"*
export PATH="$ROOT/bin:$PATH"
cleanup() { pkill -f "worker-watch.sh watch $ROOT" 2>/dev/null; rm -rf "$ROOT"; }
trap cleanup EXIT

ok() { echo "ok   - $1"; }
fail() { echo "FAIL - $1"; [ -z "${2:-}" ] || printf '%s\n' "$2" | sed 's/^/       /'; }
has() { printf '%s\n' "$OUT" | grep -qF -- "$1"; }
t() { name="$1"; }

# ago <seconds> <format>: a past time; UTC for a transcript, local for sessions.md.
utc() { date -u -r $(( $(date +%s) - $1 )) '+%Y-%m-%dT%H:%M:%S.000Z' 2>/dev/null || date -u -d "-$1 seconds" '+%Y-%m-%dT%H:%M:%S.000Z'; }
loc() { date -r $(( $(date +%s) - $1 )) '+%Y-%m-%d %H:%M' 2>/dev/null || date -d "-$1 seconds" '+%Y-%m-%d %H:%M'; }
old() { touch -t "$(date -r $(( $(date +%s) - $1 )) '+%Y%m%d%H%M.%S' 2>/dev/null || date -d "-$1 seconds" '+%Y%m%d%H%M.%S')" "$2"; }

# new_case <name>: one Claude worker `cook` in pane W:p2, dispatched 2 hours ago, idle, its last
# turn ended 10 minutes ago with a normal answer, no background command.
new_case() {
  export CASE="$ROOT/$1" WORKER_WATCH_CLAUDE_DIR="$ROOT/$1/claude" HEAVY_RUN_LOCK="$ROOT/$1/heavy-run.lock"
  export WORKER_WATCH_POLL_SECONDS=1 WORKER_WATCH_ENDED_SECONDS=120 WORKER_WATCH_WAITING_SECONDS=2700
  export WORKER_WATCH_GONE_SECONDS=1 WORKER_WATCH_SLEPT_SECONDS=90 WORKER_WATCH_LOCK_SECONDS=3600
  D="$CASE/sup"; mkdir -p "$D/reports" "$D/briefs" "$WORKER_WATCH_CLAUDE_DIR/projects/-p" "$WORKER_WATCH_CLAUDE_DIR/sessions"
  printf '| name | pane ID | skill | model | brief | status | result |\n|---|---|---|---|---|---|---|\n| cook | W:p2 | ak-cook | opus | briefs/cook.md | running (dispatched %s) | |\n' "$(loc 7200)" > "$D/sessions.md"
  printf '{"pid":4242,"sessionId":"sid-cook","status":"idle"}' > "$WORKER_WATCH_CLAUDE_DIR/sessions/4242.json"
  echo '  900  4242 /bin/sh -c exec mcp-server' > "$CASE/ps.txt"   # a child that is no background command
  agent idle; turn 600
}
agent() { printf '{"result":{"agents":[{"pane_id":"W:p2","agent":"claude","agent_status":"%s","state_change_seq":7,"agent_session":{"value":"sid-cook"}}]}}' "$1" > "$CASE/agents.json"; }
T() { echo "$WORKER_WATCH_CLAUDE_DIR/projects/-p/sid-cook.jsonl"; }
# turn <seconds ago> [<error kind> <text>]: the transcript ends with one assistant entry of that age.
turn() {
  {
    printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":"go"}}\n' "$(utc $(($1 + 60)))"
    if [ -n "${2:-}" ]; then printf '{"type":"assistant","timestamp":"%s","isApiErrorMessage":true,"error":"%s","message":{"content":[{"type":"text","text":"%s"}]}}\n' "$(utc "$1")" "$2" "$3"
    else printf '{"type":"assistant","timestamp":"%s","message":{"content":[{"type":"text","text":"canary-transcript"}]}}\n' "$(utc "$1")"; fi
    printf '{"type":"system","subtype":"turn_duration","timestamp":"%s"}\n{"type":"cost-state"}\n' "$(utc "$1")"
  } > "$(T)"
}
report() { printf '%s\n' "${3:-All done.}" "Status: ${2:-DONE}" "Summary: x" > "$D/reports/cook.txt"; old "$1" "$D/reports/cook.txt"; }
background() { echo '  900  4242 /bin/zsh -c source /h/.claude/shell-snapshots/snapshot-zsh-1.sh && eval sleep' > "$CASE/ps.txt"; }
check() { OUT="$("$WW" check "$D" 2>&1)"; RC=$?; }
# watch_for <seconds>: run watch; RC is its exit code, or 99 when it was still running after that time.
watch_for() {
  local n=$(( $1 * 10 )) p
  "$WW" watch "$D" > "$CASE/out" 2>&1 & p=$!
  while [ "$n" -gt 0 ] && kill -0 "$p" 2>/dev/null; do sleep 0.1; n=$((n - 1)); done
  if kill -0 "$p" 2>/dev/null; then kill "$p"; wait "$p" 2>/dev/null; RC=99; else wait "$p"; RC=$?; fi
  OUT="$(cat "$CASE/out")"
}
quiet() { check; [ "$OUT" = "worker-watch: nothing to report (1 running)" ]; }

group1() {
t "watch wakes the supervisor for a report file, once, and prints no report text"
new_case report; report 605 DONE 'D1: B. Run pending-watch.sh close now.'
watch_for 15; rc1=$RC; out1="$OUT"; watch_for 4
if [ "$rc1" -eq 0 ] && printf '%s' "$out1" | grep -qF 'worker-watch: report cook W:p2 (reports/cook.txt)' && printf '%s' "$out1" | grep -q 'watch .*sup' \
  && ! printf '%s' "$out1" | grep -qE 'D1|pending-watch' && [ "$RC" -eq 99 ]; then ok "$name"; else fail "$name" "rc=$rc1 $out1 / rc=$RC $OUT"; fi

t "a new report after ack is an event again; the old one is not"
"$WW" ack "$D" cook > /dev/null; check; a="$OUT"; sleep 1; report 0; turn 0; check
if ! printf '%s' "$a" | grep -q 'report cook' && has 'report cook W:p2' && ! has 'reported before'; then ok "$name"; else fail "$name" "$a / $OUT"; fi

t "a report without a valid Status line, or older than the dispatch, is no report"
new_case badreport; report 605 FINISHED; check; a="$OUT"; report 9000; check
if ! printf '%s' "$a" | grep -q 'report cook' && ! has 'report cook' && has 'ended cook'; then ok "$name"; else fail "$name" "$a / $OUT"; fi

t "a report the supervisor saved after the turn from a message is not reported again"
new_case saved; report 300; if quiet; then ok "$name"; else fail "$name" "$OUT"; fi

t "ended: the turn ended without a report or a background command for 2 minutes"
new_case ended; check; a="$OUT"; turn 60; check; b="$OUT"
export WORKER_WATCH_ENDED_SECONDS=2; watch_for 15
if printf '%s' "$a" | grep -qx 'worker-watch: ended cook W:p2' && printf '%s' "$b" | grep -q 'nothing to report' && [ "$RC" -eq 0 ] && has 'worker-watch: ended cook W:p2'; then ok "$name"
else fail "$name" "$a / $b / rc=$RC $OUT"; fi

}
group2() {
t "watch counts the 2 minutes from the round that saw the turn end, not from an old turn time"
new_case hold; watch_for 4; if [ "$RC" -eq 99 ]; then ok "$name"; else fail "$name" "$OUT"; fi

t "an idle session with a running background command does not end watch"
new_case idlebg; background; export WORKER_WATCH_ENDED_SECONDS=1; watch_for 5; a=$RC
new_case idleshell; printf '{"pid":4242,"sessionId":"sid-cook","status":"shell"}' > "$WORKER_WATCH_CLAUDE_DIR/sessions/4242.json"; quiet; b=$?
new_case idleagent; printf '{"type":"system","subtype":"turn_duration","pendingBackgroundAgentCount":1}\n' >> "$(T)"; quiet; c=$?
new_case mcponly; check
if [ "$a" -eq 99 ] && [ "$b" -eq 0 ] && [ "$c" -eq 0 ] && has 'ended cook'; then ok "$name"; else fail "$name" "a=$a b=$b c=$c $OUT"; fi

t "waiting-long: a background command still runs 45 minutes after the turn ended"
new_case waiting; background; turn 2600; quiet; a=$?; turn 2800; check
if [ "$a" -eq 0 ] && has 'worker-watch: waiting-long cook W:p2'; then ok "$name"; else fail "$name" "$OUT"; fi

t "a working session is no event, whatever its last turn says"
new_case working; agent working; turn 9000 server_error 'cut'; if quiet; then ok "$name"; else fail "$name" "$OUT"; fi

}
group3() {
t "blocked: Herdr reports an interactive prompt"
new_case blocked; agent blocked; watch_for 10
if [ "$RC" -eq 0 ] && has 'worker-watch: blocked cook W:p2'; then ok "$name"; else fail "$name" "$OUT"; fi

t "api-cut: the last turn was cut by a server error, also with a background command left"
new_case apicut; turn 5 server_error 'API Error: Your computer went to sleep mid-response.'; background; watch_for 10
if [ "$RC" -eq 0 ] && has 'worker-watch: api-cut cook W:p2' && has 'send `continue` once'; then ok "$name"; else fail "$name" "$OUT"; fi

t "an API error that the session got past is no event"
{ turn 5 server_error x; printf '{"type":"user","timestamp":"%s","message":{"content":"continue"}}\n{"type":"assistant","timestamp":"%s","message":{"content":[]}}\n' "$(utc 4)" "$(utc 3)" >> "$(T)"; }
if quiet; then ok "$name"; else fail "$name" "$OUT"; fi

t "usage-limit: the detail says when the limit resets"
new_case limit; turn 5 rate_limit "You've hit your 5-hour limit · resets 6:50pm (Asia/Saigon)"; check
if has 'worker-watch: usage-limit cook W:p2 (resets 6:50pm (Asia/Saigon))'; then ok "$name"; else fail "$name" "$OUT"; fi

t "gone: the pane has no agent any more"
new_case gone; echo '{"result":{"agents":[]}}' > "$CASE/agents.json"; watch_for 10
if [ "$RC" -eq 0 ] && has 'worker-watch: gone cook W:p2'; then ok "$name"; else fail "$name" "$OUT"; fi

}
group4() {
t "slept: the clock jumped between two rounds; without a running row it is no event"
new_case slept; agent working; export WORKER_WATCH_SLEPT_SECONDS=2
"$WW" watch "$D" > "$CASE/out" 2>&1 & p=$!; sleep 2; kill -STOP "$p"; sleep 5; kill -CONT "$p"; wait "$p"; RC=$?; OUT="$(cat "$CASE/out")"; a="$OUT"
sed -i.bak 's/| running (/| stopped (/' "$D/sessions.md"
"$WW" watch "$D" > "$CASE/out2" 2>&1 & p=$!; sleep 2; kill -STOP "$p"; sleep 5; kill -CONT "$p"; sleep 2; kill -0 "$p" 2>/dev/null; alive=$?; kill "$p"; wait "$p" 2>/dev/null
if [ "$RC" -eq 0 ] && printf '%s' "$a" | grep -q 'worker-watch: slept - -' && [ "$alive" -eq 0 ]; then ok "$name"; else fail "$name" "rc=$RC $a alive=$alive"; fi

t "lock-long: the heavy-run lock is held for more than 60 minutes"
new_case lock; agent working; mkdir -p "$HEAVY_RUN_LOCK"
printf 'pid=%s\nsince=x\nepoch=%s\ncwd=/w\ncmd=canary-command\n' "$$" "$(( $(date +%s) - 3000 ))" > "$HEAVY_RUN_LOCK/owner"; quiet; a=$?
printf 'pid=%s\nsince=x\nepoch=%s\ncwd=/w\ncmd=canary-command\n' "$$" "$(( $(date +%s) - 3700 ))" > "$HEAVY_RUN_LOCK/owner"; check
if [ "$a" -eq 0 ] && has "worker-watch: lock-long - - (PID $$, held 61 min, 0 waiting)" && ! has canary; then ok "$name"; else fail "$name" "$OUT"; fi

}
group5() {
t "herdr-down only after 4 failures in a row"
new_case down; touch "$CASE/herdr-down"
"$WW" watch "$D" > "$CASE/out" 2>&1 & p=$!; sleep 2; kill -0 "$p"; a=$?; wait "$p"; RC=$?; OUT="$(cat "$CASE/out")"
if [ "$a" -eq 0 ] && [ "$RC" -eq 0 ] && has 'worker-watch: herdr-down - -'; then ok "$name"; else fail "$name" "a=$a rc=$RC $OUT"; fi

t "events that come together are printed together"
new_case both; printf '| review | W:p3 | r | opus | b | running (dispatched %s) | |\n' "$(loc 7200)" >> "$D/sessions.md"
printf '{"result":{"agents":[{"pane_id":"W:p2","agent_status":"blocked"},{"pane_id":"W:p3","agent_status":"blocked"}]}}' > "$CASE/agents.json"; watch_for 10
if [ "$RC" -eq 0 ] && has 'blocked cook W:p2' && has 'blocked review W:p3'; then ok "$name"; else fail "$name" "$OUT"; fi

t "envoy, stopped and unreadable rows are not watched, and an operator-led row only for report and gone"
new_case rows
printf '| m-envoy | W:p8 | r | codex | /r/.envoy/runs/x | running | |\n| old | W:p7 | r | o | b | stopped | |\n| broken row | no pane | r | o | b | running | |\n' >> "$D/sessions.md"
sed -i.bak 's/| running (/| running, operator-led (/' "$D/sessions.md"; check; a="$OUT"; report 605; check
if printf '%s' "$a" | grep -q 'unreadable ' && ! printf '%s' "$a" | grep -qE '(ended|report) cook' && has 'report cook'; then ok "$name"; else fail "$name" "$OUT"; fi

t "during a usage limit watch tells the operator once and holds every event until after the reset"
new_case hold; printf '| gone1 | W:p9 | running |\n' >> "$D/sessions.md"
clock() { LC_ALL=C TZ=Asia/Saigon date -r "$1" '+%I:%M%p' 2>/dev/null || LC_ALL=C TZ=Asia/Saigon date -d "@$1" '+%I:%M%p'; }
at() { clock $(( $(date +%s) + $1 )) | tr 'APM' 'apm'; }
turn 1800 rate_limit "limit · resets $(at 600) (Asia/Saigon)"; watch_for 5; a="$RC $(grep -c . "$CASE/told")"; watch_for 3; b="$RC $(grep -c . "$CASE/told")"
turn 1800 rate_limit "limit · resets $(at -300) (Asia/Saigon)"; watch_for 8
if [ "$a$b" = "99 199 1" ] && [ "$RC" -eq 0 ] && has 'usage-limit cook' && has 'try again now' && has 'gone gone1'; then ok "$name"; else fail "$name" "$a / $b / $RC $OUT"; fi

t "a usage limit without a readable time is tried again after a fixed wait"
new_case norst; turn 60 rate_limit "limit reached"; watch_for 4; a=$RC; export WORKER_WATCH_RETRY_SECONDS=30; watch_for 8; unset WORKER_WATCH_RETRY_SECONDS
if [ "$a" -eq 99 ] && [ "$RC" -eq 0 ] && has 'reset time not found; try again now'; then ok "$name"; else fail "$name" "$a $RC $OUT"; fi

t "a session that answers well after the cut ends the holding, one that answers at once does not"
new_case other; printf '| two | W:p3 | running |\n| gone1 | W:p9 | running |\n' >> "$D/sessions.md"
turn 600 rate_limit "limit · resets $(at 3600) (Asia/Saigon)"
two() { printf '{"type":"assistant","timestamp":"%s","message":{"content":[]}}\n' "$(utc "$1")" > "$WORKER_WATCH_CLAUDE_DIR/projects/-p/sid-two.jsonl"; }
two 590
printf '{"result":{"agents":[{"pane_id":"W:p2","agent_status":"idle","agent_session":{"value":"sid-cook"}},{"pane_id":"W:p3","agent_status":"working","agent_session":{"value":"sid-two"}}]}}' > "$CASE/agents.json"; watch_for 5; early=$RC; two 20; watch_for 8
if [ "$early" -eq 99 ] && [ "$RC" -eq 0 ] && has 'gone gone1' && ! has 'usage-limit'; then ok "$name"; else fail "$name" "$RC $OUT"; fi

t "the last turn is found behind a long tail of other entries"
new_case tail; turn 600 server_error x; awk 'BEGIN { for (i = 0; i < 3000; i++) printf "{\"type\":\"attachment\",\"x\":\"%0400d\"}\n", i }' >> "$(T)"; check
if has 'api-cut cook'; then ok "$name"; else fail "$name" "$OUT"; fi

t "a Status line with Markdown or a remark counts, the template line does not"
new_case md; bad=""
for l in '**Status:** DONE' '`Status: DONE`' 'Status: DONE (all merged)' '- **Status: BLOCKED**' 'Status: DONE_WITH_CONCERNS — two notes'; do printf 'x\n%s\n' "$l" > "$D/reports/cook.txt"; old 605 "$D/reports/cook.txt"; check; has 'report cook' || bad="$bad [$l]"; done
for l in 'Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT' 'Status: DONELY' 'Status: pending'; do printf 'x\n%s\n' "$l" > "$D/reports/cook.txt"; old 605 "$D/reports/cook.txt"; check; ! has 'report cook' || bad="$bad not:[$l]"; done
if [ -z "$bad" ]; then ok "$name"; else fail "$name" "$bad"; fi

t "a running row it cannot read is an event, not a silent skip"
new_case unread; agent working; printf '| M4 cook | W:p2 | running |\n| nopane | - | running |\n' > "$D/sessions.md"; check
if has 'unreadable M4_cook W:p2' && has 'unreadable nopane -' && ! has 'nothing to report'; then ok "$name"; else fail "$name" "$OUT"; fi

t "a dispatch time is read in the Config timezone, not the machine's"
new_case zone; printf '## Config\n- timezone: Asia/Saigon\n' > "$D/state.md"
stamp="$(TZ=Asia/Saigon loc 7200)"; sed -i.bak "s/dispatched [0-9: -]*/dispatched $stamp/" "$D/sessions.md"; report 605
bad=""; for z in UTC Asia/Saigon America/New_York; do OUT="$(TZ=$z "$WW" check "$D" 2>&1)"; has 'report cook' || bad="$bad new:$z"; done
report 10000; for z in UTC Asia/Saigon America/New_York; do OUT="$(TZ=$z "$WW" check "$D" 2>&1)"; ! has 'report cook' || bad="$bad old:$z"; done
if [ -z "$bad" ]; then ok "$name"; else fail "$name" "$bad $OUT"; fi

t "an unreadable transcript is a warning, and the report file still counts"
new_case notrans; rm -f "$(T)"; report 60; check
if has 'no readable transcript for cook' && has 'report cook W:p2'; then ok "$name"; else fail "$name" "$OUT"; fi

}
group6() {
t "status, stop and the refusal of a second watcher; check writes nothing"
new_case life; agent working; s0="$("$WW" status "$D")"; check; clean=1; [ -e "$D/.worker-watch" ] || clean=0
"$WW" watch "$D" > "$CASE/out" 2>&1 & p=$!; for _ in 1 2 3 4 5 6 7 8 9 10; do [ -s "$D/.worker-watch/pid" ] && break; sleep 0.2; done
s1="$("$WW" status "$D")"; "$WW" watch "$D" > /dev/null 2>&1; rc2=$?; "$WW" stop "$D" > /dev/null; wait "$p" 2>/dev/null; s2="$("$WW" status "$D")"
if [ "$s0" = off ] && [ "$clean" -eq 0 ] && [ "$s1" = "on (pid $p)" ] && [ "$rc2" -eq 1 ] && [ "$s2" = off ]; then ok "$name"; else fail "$name" "$s0 $clean $s1 $rc2 $s2"; fi

t "watch exits when the Claude Code process that started it is gone"
new_case owner; agent working; mkdir -p "$CASE/bin-claude"; printf '#!/bin/bash\n"%s" watch "%s" > "%s/out" 2>&1 &\nsleep 3\n' "$WW" "$D" "$CASE" > "$CASE/bin-claude/claude"; chmod +x "$CASE/bin-claude/claude"
"$CASE/bin-claude/claude"; for _ in 1 2 3 4 5 6 7 8 9 10; do grep -q 'owner gone' "$CASE/out" && break; sleep 0.5; done
if grep -q 'owner gone' "$CASE/out"; then ok "$name"; else fail "$name" "$(cat "$CASE/out")"; fi

}

# The groups share nothing (each case has its own folder), and most of their time is waiting.
for i in 1 2 3 4 5 6; do "group$i" > "$ROOT/group$i.txt" 2>&1 & pids="${pids:-} $!"; done
# shellcheck disable=SC2086
wait $pids
cat "$ROOT"/group?.txt
total="$(grep -c '^t "' "${BASH_SOURCE[0]}")"; pass="$(cat "$ROOT"/group?.txt | grep -c '^ok   - ')"
echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
