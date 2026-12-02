#!/usr/bin/env bash
# heavy-run.sh — run one heavy command at a time on this machine, without calling any model.
#
#   heavy-run.sh [--timeout <seconds>] -- <command> [args...]
#   heavy-run.sh [--timeout <seconds>] -c '<shell command line>'
#   heavy-run.sh --holder
#
# A heavy command is a full test suite, a full build or an end-to-end run: something that
# starts many processes. Every session of every supervisor on the machine runs such a command
# through this script, so two of them never overlap. Use -c for a command line with an
# environment prefix, a pipe or `&&`.
#
# The lock is a folder: ${HEAVY_RUN_LOCK:-${XDG_STATE_HOME:-$HOME/.local/state}/roadmap-supervisor/heavy-run.lock}.
# Its file `owner` names the holder: PID, start time, working directory and command, and
# when each process started, so a PID that was reused after a crash or a reboot is not
# mistaken for the holder.
# - Lock free: take it, run the command, release it, exit with the command's exit code.
# - Lock held by a live process: print who holds it to stderr (once, then once a minute) and
#   try again every ${HEAVY_RUN_POLL_SECONDS:-5} seconds.
# - Lock held by a process that is gone: take it over.
# - Still held after --timeout seconds (default ${HEAVY_RUN_TIMEOUT_SECONDS:-1800}): exit 75
#   without running the command. Report that; do not run the command without the lock.
# - The lock folder cannot be created (a session that may not write there): exit 73 at once,
#   without running the command.
# - A command started by heavy-run.sh that calls heavy-run.sh again runs at once: it is
#   already inside the lock.
# HUP, INT or TERM stops the command and every process it started, releases the lock and
# exits 129, 130 or 143. A wrapper killed with KILL leaves its command running; the lock then
# stays held until that command ends.
# --holder prints the current holder as one line, or nothing when the lock is free.
# Limit: a process that stalls for longer than a few seconds exactly between creating the lock
# folder and writing `owner`, or for over a minute inside a takeover, can lose the lock to a
# waiter. That needs a machine that is already thrashing.
set -uo pipefail

usage() { awk 'NR == 1 { next } !/^#/ { exit } { sub(/^# ?/, ""); print }' "$0"; }

LOCK="${HEAVY_RUN_LOCK:-${XDG_STATE_HOME:-$HOME/.local/state}/roadmap-supervisor/heavy-run.lock}"
POLL="${HEAVY_RUN_POLL_SECONDS:-5}"
TIMEOUT="${HEAVY_RUN_TIMEOUT_SECONDS:-1800}"
GRACE=10   # seconds a lock folder may exist without an owner file before it counts as abandoned

field() { sed -n "s/^$1=//p" "$LOCK/owner" 2>/dev/null | head -n 1; }
holder() { echo "PID $(field pid) ($(field cwd): $(field cmd)), running since $(field since)"; }

mode=""; line=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --timeout) TIMEOUT="${2:-}"; shift 2 || { usage >&2; exit 2; } ;;
    --holder) [ -f "$LOCK/owner" ] && holder; exit 0 ;;
    -c) mode=line; line="${2:-}"; shift; shift || true; break ;;
    --) mode=argv; shift; break ;;
    -h|--help) usage; exit 0 ;;
    *) echo "heavy-run: unknown argument $1 (put the command after -- or pass it with -c)" >&2; exit 2 ;;
  esac
done
case "$TIMEOUT" in *[!0-9]*|"") POLL="" ;; esac
case "$POLL" in *[!0-9]*|"") echo "heavy-run: --timeout and HEAVY_RUN_POLL_SECONDS must be whole seconds" >&2; exit 2 ;; esac
[ "$POLL" -ge 1 ] || POLL=1
if [ "$mode" = line ]; then
  [ -n "$line" ] && [ "$#" -eq 0 ] || { usage >&2; exit 2; }
  set -- bash -c "$line"; shown="$line"
elif [ "$mode" = argv ] && [ "$#" -gt 0 ]; then shown="$*"
else usage >&2; exit 2; fi
shown="$(printf '%s' "$shown" | tr '\n' ' ')"

run() { # run the command in the background so a signal is handled while it runs
  "$@" <&0 &
  child=$!
  printf 'child=%s\nchildstart=%s\n' "$child" "$(started "$child")" >> "$LOCK/owner"
  wait "$child"; rc=$?
  child=""
  return "$rc"
}

# Already inside the lock (a wrapped command that wraps its own test run): do not wait for
# ourselves. Only while the wrapper that started us still holds it; a process that outlived
# its heavy run takes its turn like anyone else.
if [ -n "${HEAVY_RUN_HELD:-}" ] && [ "$HEAVY_RUN_HELD" = "$LOCK:$(field pid)" ]; then
  exec "$@"
fi

held=0; child=""
# The time zone and locale are fixed: a holder and a waiter with different settings must read
# the same string for the same process.
started() { LC_ALL=C TZ=UTC ps -o lstart= -p "$1" 2>/dev/null | sed 's/^ *//; s/ *$//'; }
# alive <pid> <start time recorded in owner>: the process exists and is the one recorded.
alive() {
  local now
  now="$(started "$1")"
  [ -n "$now" ] && { [ -z "$2" ] || [ "$now" = "$2" ]; }
}
# kill_tree <pid>: TERM the process and everything it started (a `-c` line with `&&`, a test
# runner's workers), so nothing heavy keeps running after the lock is released.
kill_tree() {
  local p
  for p in $(pgrep -P "$1" 2>/dev/null); do kill_tree "$p"; done
  kill -TERM "$1" 2>/dev/null
}
release() { [ "$held" -eq 1 ] && [ "$(field pid)" = "$$" ] && rm -rf "$LOCK"; held=0; }
on_signal() {
  [ -z "$child" ] || { kill_tree "$child"; wait "$child" 2>/dev/null; }
  release; exit "$1"
}
trap release EXIT
trap 'on_signal 129' HUP
trap 'on_signal 130' INT
trap 'on_signal 143' TERM

cannot() {
  echo "heavy-run: cannot create the lock $LOCK (is its folder writable from this session?). Report this; do not run the command without the lock." >&2
  exit 73
}
# take_over <pid>: remove a lock whose holder is gone. Only the waiter holding the takeover
# folder removes it, after reading the owner again, so a lock taken a moment ago is never removed.
take_over() {
  local m="$LOCK.takeover" now
  [ -z "$(find "$m" -maxdepth 0 -mmin +1 2>/dev/null)" ] || rmdir "$m" 2>/dev/null
  mkdir "$m" 2>/dev/null || return 1
  now="$(field pid)"
  if [ "$now" = "$1" ] && { [ -z "$now" ] || ! holder_alive; }; then rm -rf "$LOCK"; fi
  rmdir "$m" 2>/dev/null
  [ ! -e "$LOCK" ]
}
# The lock is live while its wrapper or the command it started is running: a wrapper that
# was killed outright leaves its command behind.
holder_alive() {
  local p c
  p="$(field pid)"; c="$(field child)"
  { [ -n "$p" ] && alive "$p" "$(field pidstart)"; } || { [ -n "$c" ] && alive "$c" "$(field childstart)"; }
}

mkdir -p "$(dirname "$LOCK")" 2>/dev/null || cannot
waited=0; said=-60; orphan=0
while :; do
  if mkdir "$LOCK" 2>/dev/null; then
    printf 'pid=%s\npidstart=%s\nsince=%s\ncwd=%s\ncmd=%s\n' "$$" "$(started "$$")" "$(date '+%Y-%m-%d %H:%M:%S')" "$PWD" "$shown" > "$LOCK/owner" 2>/dev/null
    # Another waiter may have removed the folder before the owner file was written: try again.
    if [ "$(field pid)" = "$$" ]; then held=1; break; fi
    continue
  fi
  [ -d "$LOCK" ] || [ -w "$(dirname "$LOCK")" ] || cannot
  pid="$(field pid)"
  if [ -n "$pid" ]; then orphan=0; else orphan=$((orphan + POLL)); fi
  if { [ -n "$pid" ] && ! holder_alive; } || [ "$orphan" -gt "$GRACE" ]; then
    if take_over "$pid"; then orphan=0; continue; fi
  fi
  if [ "$waited" -ge "$TIMEOUT" ]; then
    echo "heavy-run: gave up after ${waited}s; PID ${pid:-?} still holds the lock $LOCK. Report this; do not run the command without the lock." >&2
    exit 75
  fi
  if [ -n "$pid" ] && [ $((waited - said)) -ge 60 ]; then
    echo "heavy-run: waiting for $(holder)" >&2; said="$waited"
  fi
  sleep "$POLL"; waited=$((waited + POLL))
done

export HEAVY_RUN_HELD="$LOCK:$$"
run "$@"; rc=$?
release
exit "$rc"
