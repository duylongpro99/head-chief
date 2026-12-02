#!/usr/bin/env bash
# Tests for heavy-run.sh. Each case has its own lock folder under a temp root. No model.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
HR="$HERE/../heavy-run.sh"
ROOT="$(mktemp -d "${TMPDIR:-/tmp}/heavy-run-test.XXXXXX")"
ROOT="$(cd "$ROOT" && pwd -P)"
export HEAVY_RUN_POLL_SECONDS=1

# Stop whatever a case left running: every process started here has $ROOT in its command line.
cleanup() { pkill -f "$ROOT" 2>/dev/null; rm -rf "$ROOT"; }
trap cleanup EXIT

pass=0; total=0
ok() { pass=$((pass + 1)); echo "ok   - $1"; }
fail() { echo "FAIL - $1"; [ -z "${2:-}" ] || printf '%s\n' "$2" | sed 's/^/       /'; }
# new_lock <name>: a fresh lock path for one case.
new_lock() { export HEAVY_RUN_LOCK="$ROOT/$1/heavy-run.lock"; LOG="$ROOT/$1/log"; mkdir -p "$ROOT/$1"; }
# hold_lock <pid>: write a lock as if <pid> held it.
hold_lock() { mkdir -p "$HEAVY_RUN_LOCK"; printf 'pid=%s\nsince=2026-01-01 00:00:00\ncwd=/somewhere\ncmd=pnpm test\n' "$1" > "$HEAVY_RUN_LOCK/owner"; }
# wait_for <seconds> <command...>: poll until the command succeeds.
not_alive() { ! kill -0 "$1" 2>/dev/null; }
wait_for() { local n=$(( $1 * 10 )); shift; while [ "$n" -gt 0 ]; do "$@" > /dev/null 2>&1 && return 0; sleep 0.1; n=$((n - 1)); done; return 1; }

name="two heavy-run calls started together do not overlap"
total=$((total + 1)); new_lock overlap
for i in 1 2 3; do
  "$HR" -c "echo start >> '$LOG'; sleep 1; echo end >> '$LOG'" 2> "$ROOT/overlap/err$i" & pids="${pids:-} $!"
done
# shellcheck disable=SC2086
wait $pids
if [ "$(tr '\n' ' ' < "$LOG")" = "start end start end start end " ] && grep -q 'heavy-run: waiting for PID [0-9]* (.*), running since ' "$ROOT"/overlap/err*; then ok "$name"
else fail "$name" "$(cat "$LOG" "$ROOT"/overlap/err*)"; fi

name="heavy-run exits with the command's exit code and leaves no lock"
total=$((total + 1)); new_lock rc
"$HR" -- sh -c 'exit 7' > /dev/null 2>&1; rc1=$?
out="$(X=1 "$HR" -c 'Y=2 sh -c "echo \$X\$Y" | tr 12 ab')"; rc2=$?
if [ "$rc1" -eq 7 ] && [ "$rc2" -eq 0 ] && [ "$out" = "ab" ] && [ ! -e "$HEAVY_RUN_LOCK" ]; then ok "$name"
else fail "$name" "rc1=$rc1 rc2=$rc2 out=$out lock: $(ls "$HEAVY_RUN_LOCK" 2>&1)"; fi

name="heavy-run takes over a lock whose owner PID is gone"
total=$((total + 1)); new_lock stale
sh -c 'exit 0' & dead=$!; wait "$dead"
hold_lock "$dead"
out="$("$HR" --timeout 5 -- echo ran 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$out" = "ran" ] && [ ! -e "$HEAVY_RUN_LOCK" ]; then ok "$name"
else fail "$name" "rc=$rc out=$out"; fi

name="heavy-run gives up with exit 75 after the timeout and does not run the command"
total=$((total + 1)); new_lock timeout
hold_lock "$$"
out="$("$HR" --timeout 2 -c "echo ran >> '$LOG'" 2>&1)"; rc=$?
if [ "$rc" -eq 75 ] && [ ! -e "$LOG" ] && printf '%s' "$out" | grep -q "heavy-run: gave up after 2s; PID $$ still holds the lock" \
  && [ "$(sed -n 's/^pid=//p' "$HEAVY_RUN_LOCK/owner")" = "$$" ]; then ok "$name"
else fail "$name" "rc=$rc out=$out"; fi

name="heavy-run removes the lock when it is interrupted"
total=$((total + 1)); new_lock signal
"$HR" -c "echo \$\$ > '$LOG'; exec sleep 300 # $ROOT" & hr=$!
wait_for 5 test -s "$LOG"; inner="$(cat "$LOG" 2>/dev/null)"
kill -TERM "$hr"; wait "$hr"; rc=$?
if [ "$rc" -eq 143 ] && [ ! -e "$HEAVY_RUN_LOCK" ] && [ -n "$inner" ] && ! kill -0 "$inner" 2>/dev/null; then ok "$name"
else fail "$name" "rc=$rc inner=$inner lock: $(ls "$HEAVY_RUN_LOCK" 2>&1)"; fi

name="an interrupted heavy-run stops every process its command started"
total=$((total + 1)); new_lock tree
"$HR" -c "sleep 301 && echo done # $ROOT" & hr=$!
wait_for 10 pgrep -f "^sleep 301" ; inner="$(pgrep -f '^sleep 301' | head -n 1)"
kill -HUP "$hr"; wait "$hr"; rc=$?
if [ "$rc" -eq 129 ] && [ -n "$inner" ] && ! kill -0 "$inner" 2>/dev/null && [ ! -e "$HEAVY_RUN_LOCK" ]; then ok "$name"
else fail "$name" "rc=$rc inner=$inner lock: $(ls "$HEAVY_RUN_LOCK" 2>&1)"; fi

name="a lock whose wrapper was killed stays held while its command runs"
total=$((total + 1)); new_lock killed
"$HR" -- sleep 302 & hr=$!
wait_for 10 grep -q '^child=' "$HEAVY_RUN_LOCK/owner"; inner="$(sed -n 's/^child=//p' "$HEAVY_RUN_LOCK/owner")"
kill -KILL "$hr"; wait "$hr" 2>/dev/null
out="$("$HR" --timeout 2 -c "echo ran >> '$LOG'" 2>&1)"; rc1=$?
kill "$inner" 2>/dev/null; wait_for 5 not_alive "$inner"
out2="$("$HR" --timeout 5 -- echo ran 2>&1)"; rc2=$?
if [ -n "$inner" ] && [ "$rc1" -eq 75 ] && [ ! -e "$LOG" ] && [ "$rc2" -eq 0 ] && [ "$out2" = "ran" ]; then ok "$name"
else fail "$name" "inner=$inner rc1=$rc1 out=$out rc2=$rc2 out2=$out2"; fi

name="heavy-run exits 73 at once when the lock folder cannot be created"
total=$((total + 1)); new_lock readonly; mkdir -p "$ROOT/readonly/ro"; chmod 555 "$ROOT/readonly/ro"
out="$(HEAVY_RUN_LOCK="$ROOT/readonly/ro/heavy-run.lock" "$HR" --timeout 30 -c "echo ran >> '$LOG'" 2>&1)"; rc1=$?
out2="$(HEAVY_RUN_LOCK="$ROOT/readonly/ro/deeper/heavy-run.lock" "$HR" --timeout 30 -- echo ran 2>&1)"; rc2=$?
chmod 755 "$ROOT/readonly/ro"
if [ "$rc1" -eq 73 ] && [ "$rc2" -eq 73 ] && [ ! -e "$LOG" ] && printf '%s' "$out" | grep -q "heavy-run: cannot create the lock"; then ok "$name"
else fail "$name" "rc1=$rc1 out=$out rc2=$rc2 out2=$out2"; fi

name="a lock whose recorded PID now belongs to another process is taken over"
total=$((total + 1)); new_lock reused
mkdir -p "$HEAVY_RUN_LOCK"; printf 'pid=%s\npidstart=Thu Jan  1 00:00:00 1970\nsince=2026-01-01 00:00:00\ncwd=/somewhere\ncmd=pnpm test\n' "$$" > "$HEAVY_RUN_LOCK/owner"
out="$("$HR" --timeout 5 -- echo ran 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$out" = "ran" ]; then ok "$name"
else fail "$name" "rc=$rc out=$out"; fi

name="a lock folder that never got an owner file is taken over, also past a stale takeover folder"
total=$((total + 1)); new_lock orphan
mkdir -p "$HEAVY_RUN_LOCK" "$HEAVY_RUN_LOCK.takeover"; touch -t 202601010000 "$HEAVY_RUN_LOCK.takeover"
out="$("$HR" --timeout 30 -- echo ran 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$out" = "ran" ] && [ ! -e "$HEAVY_RUN_LOCK.takeover" ]; then ok "$name"
else fail "$name" "rc=$rc out=$out"; fi

name="a process that outlived its heavy run does not skip another holder's lock"
total=$((total + 1)); new_lock outlived
hold_lock "$$"
out="$(HEAVY_RUN_HELD="$HEAVY_RUN_LOCK:99999999" "$HR" --timeout 2 -c "echo ran >> '$LOG'" 2>&1)"; rc=$?
out2="$("$HR" --timeout '' -- echo ran 2>&1)"; rc2=$?
if [ "$rc" -eq 75 ] && [ ! -e "$LOG" ] && printf '%s' "$out" | grep -qF "still holds the lock $HEAVY_RUN_LOCK." && [ "$rc2" -eq 2 ]; then ok "$name"
else fail "$name" "rc=$rc out=$out rc2=$rc2 out2=$out2"; fi

name="a waiter with another time zone and locale does not take over a live lock"
total=$((total + 1)); new_lock tz
TZ=Asia/Tokyo "$HR" -c "sleep 3; echo end >> '$LOG'" & hr=$!
wait_for 10 grep -q '^child=' "$HEAVY_RUN_LOCK/owner"
TZ=America/New_York LC_ALL=de_DE.UTF-8 "$HR" --timeout 30 -c "echo second >> '$LOG'" 2> /dev/null; rc=$?
wait "$hr"
if [ "$rc" -eq 0 ] && [ "$(tr '\n' ' ' < "$LOG")" = "end second " ]; then ok "$name"
else fail "$name" "rc=$rc log=$(cat "$LOG" 2>&1)"; fi

name="a heavy-run inside a heavy-run runs at once instead of waiting for itself"
total=$((total + 1)); new_lock nested
out="$("$HR" --timeout 3 -c "'$HR' --timeout 3 -- echo inner" 2>&1)"; rc=$?
if [ "$rc" -eq 0 ] && [ "$out" = "inner" ] && [ ! -e "$HEAVY_RUN_LOCK" ]; then ok "$name"
else fail "$name" "rc=$rc out=$out"; fi

name="heavy-run --holder names the holder, and prints nothing when the lock is free"
total=$((total + 1)); new_lock holder
free="$("$HR" --holder)"; hold_lock "$$"; out="$("$HR" --holder)"
if [ -z "$free" ] && [ "$out" = "PID $$ (/somewhere: pnpm test), running since 2026-01-01 00:00:00" ]; then ok "$name"
else fail "$name" "free=$free out=$out"; fi

name="heavy-run with no command prints the usage and exits 2"
total=$((total + 1)); new_lock usage
out="$("$HR" 2>&1)"; rc=$?
if [ "$rc" -eq 2 ] && printf '%s' "$out" | grep -q 'heavy-run.sh \[--timeout <seconds>\] -- <command>'; then ok "$name"
else fail "$name" "rc=$rc out=$out"; fi

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
