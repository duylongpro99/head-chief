#!/usr/bin/env bash
# heavy-run.sh — run one heavy command at a time on this machine, without calling any model.
#
#   heavy-run.sh [--timeout <seconds>] [--max-run <seconds>] [--max-load <n>] -- <command> [args...]
#   heavy-run.sh [--timeout <seconds>] [--max-run <seconds>] [--max-load <n>] -c '<shell command line>'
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
# - Lock held by a live process: wait in a queue, first come first served, and look again
#   every ${HEAVY_RUN_POLL_SECONDS:-5} seconds. Who holds the lock and the place in the queue go
#   to stderr when the wait starts, when either changes, and every 10 minutes otherwise.
#   A ticket in heavy-run.queue/ (next to the lock) keeps the place; the ticket of a process
#   that is gone is dropped.
# - Lock held by a process that is gone: take it over.
# - Not started after --timeout seconds (default ${HEAVY_RUN_TIMEOUT_SECONDS:-1800}): exit 75
#   without running the command. Report that; do not run the command without the lock.
# - --max-load <n>: when first in the queue and the lock is free, wait until the 1-minute load
#   is below <n> before taking the lock. This counts towards --timeout, and runs behind it that
#   accept the load go first meanwhile, so on a machine that stays busy it can end in 75. Never write such a wait
#   inside the command: it would hold the lock while nothing runs.
# - --max-run <seconds> (default ${HEAVY_RUN_MAX_SECONDS:-3600}, 0 for no limit): a command that
#   runs longer is stopped with every process it started (TERM, then KILL 10 seconds later),
#   the lock is released, and the exit code is 124 after a line "heavy-run: stopped after
#   <n>s (--max-run)". The clock starts with the command, never while it waits, and does not
#   count time the machine was asleep.
# - The lock folder cannot be created (a session that may not write there): exit 73 at once,
#   without running the command.
# - A command started by heavy-run.sh that calls heavy-run.sh again runs at once: it is
#   already inside the lock.
# HUP, INT or TERM stops the command and every process it started, releases the lock and
# exits 129, 130 or 143. A wrapper killed with KILL leaves its command running; the lock then
# stays held until that command ends.
# --holder prints the current holder as one line, with how long it has held the lock and how
#   many wait, or nothing when the lock is free.
# Each finished run adds one line to runs.tsv next to the lock (the last 1000 are kept): start
#   (epoch), seconds, exit code, folder, git tree, SHA-256 of the command. The tree is "-"
#   unless the command ran at the top of a checkout that was clean before and after it, so a
#   line with a tree says "this command gave this result on exactly this content". The command
#   itself is never written.
# Limit: a process that stalls for longer than a few seconds exactly between creating the lock
# folder and writing `owner`, or for over a minute inside a takeover, can lose the lock to a
# waiter. That needs a machine that is already thrashing.
set -uo pipefail

usage() { awk 'NR == 1 { next } !/^#/ { exit } { sub(/^# ?/, ""); print }' "$0"; }

LOCK="${HEAVY_RUN_LOCK:-${XDG_STATE_HOME:-$HOME/.local/state}/roadmap-supervisor/heavy-run.lock}"
POLL="${HEAVY_RUN_POLL_SECONDS:-5}"
TIMEOUT="${HEAVY_RUN_TIMEOUT_SECONDS:-1800}"
MAXRUN="${HEAVY_RUN_MAX_SECONDS:-3600}"
MAXLOAD=""
SAY_EVERY=600   # seconds between two waiting lines when nothing changed
KILL_AFTER=10   # seconds between TERM and KILL for a command past --max-run
case "$LOCK" in *.lock) QUEUE="${LOCK%.lock}.queue" ;; *) QUEUE="$LOCK.queue" ;; esac
RUNS="$(dirname "$LOCK")/runs.tsv"
GRACE=10   # seconds a lock folder may exist without an owner file before it counts as abandoned

field() { sed -n "s/^$1=//p" "$LOCK/owner" 2>/dev/null | head -n 1; }
holder() { echo "PID $(field pid) ($(field cwd): $(field cmd)), running since $(field since)"; }
# Seconds since the lock was taken; an owner file of an older version has only the local time.
held_seconds() {
  local e s
  e="$(field epoch)"
  if [ -z "$e" ]; then
    s="$(field since)"
    e="$(date -j -f '%Y-%m-%d %H:%M:%S' "$s" +%s 2>/dev/null || date -d "$s" +%s 2>/dev/null)"
  fi
  case "$e" in ""|*[!0-9]*) echo "?" ;; *) echo $(( $(date +%s) - e )) ;; esac
}
# The time zone and locale are fixed: a holder and a waiter with different settings must read
# the same string for the same process.
started() { LC_ALL=C TZ=UTC ps -o lstart= -p "$1" 2>/dev/null | sed 's/^ *//; s/ *$//'; return 0; }
# alive <pid> <start time recorded in owner>: the process exists and is the one recorded.
# Where ps may not run (some sandboxes), only the existence of the PID can be checked.
alive() {
  local now
  now="$(started "$1")"
  if [ -z "$now" ] && [ -z "${PS_WORKS:=$(started "$$")}" ]; then
    now="$(LC_ALL=C kill -0 "$1" 2>&1)" && return 0
    case "$now" in *ermitted*) return 0 ;; *) return 1 ;; esac
  fi
  [ -n "$now" ] && { [ -z "$2" ] || [ "$now" = "$2" ]; }
}
# A waiter held back by its own --max-load writes that limit next to its ticket, so that those
# behind it may pass while the load is that high. The load decides, not the file alone: when it
# falls, the waiter is first again at once, also before it has looked itself.
aside() { local m; m="$(cat "$QUEUE/.load-$1" 2>/dev/null)"; [ -n "$m" ] && over "$m"; }
# my_place <tickets>: how many tickets up to and including ours are not standing aside.
my_place() {
  local t n=1
  for t in $1; do
    [ "$t" != "$ticket" ] || { echo "$n"; return; }
    aside "$t" || n=$((n + 1))
  done
}
# live_tickets: the tickets of processes that still wait, in order of arrival; others are removed.
live_tickets() {
  local t
  for t in "$QUEUE"/[0-9]*; do
    [ -f "$t" ] || continue
    if alive "${t##*-}" "$(cat "$t" 2>/dev/null)"; then echo "${t##*/}"; else rm -f "$t" "$QUEUE/.load-${t##*/}"; fi
  done
}

mode=""; line=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --timeout) TIMEOUT="${2:-}"; shift 2 || { usage >&2; exit 2; } ;;
    --max-run) MAXRUN="${2:-}"; shift 2 || { usage >&2; exit 2; } ;;
    --max-load) MAXLOAD="${2:-}"; [ -n "$MAXLOAD" ] || { usage >&2; exit 2; }; shift 2 ;;
    --holder)
      [ ! -f "$LOCK/owner" ] || echo "$(holder); held $(held_seconds)s, $(live_tickets | grep -c .) waiting"
      exit 0 ;;
    -c) mode=line; line="${2:-}"; shift; shift || true; break ;;
    --) mode=argv; shift; break ;;
    -h|--help) usage; exit 0 ;;
    *) echo "heavy-run: unknown argument $1 (put the command after -- or pass it with -c)" >&2; exit 2 ;;
  esac
done
case "$TIMEOUT" in *[!0-9]*|"") POLL="" ;; esac
case "$POLL" in *[!0-9]*|"") echo "heavy-run: --timeout and HEAVY_RUN_POLL_SECONDS must be whole seconds" >&2; exit 2 ;; esac
[ "$POLL" -ge 1 ] || POLL=1
case "$MAXRUN" in *[!0-9]*|"") echo "heavy-run: --max-run must be whole seconds (0 for no limit)" >&2; exit 2 ;; esac
MAXRUN=$((10#$MAXRUN))   # "08" is eight, not a broken octal number
case "$MAXLOAD" in *[!0-9.]*|*.*.*|.) echo "heavy-run: --max-load must be a number" >&2; exit 2 ;; esac
if [ "$mode" = line ]; then
  [ -n "$line" ] && [ "$#" -eq 0 ] || { usage >&2; exit 2; }
  set -- bash -c "$line"; shown="$line"; hashed="$line"
elif [ "$mode" = argv ] && [ "$#" -gt 0 ]; then
  # Quoted for the hash, so `-- echo "a b"` and `-- echo a b` differ, and `-- pnpm test` is `-c 'pnpm test'`.
  shown="$*"; hashed="$(printf '%q ' "$@")"; hashed="${hashed% }"
else usage >&2; exit 2; fi
shown="$(printf '%s' "$shown" | tr '\n' ' ')"

run() { # run the command in the background so a signal is handled while it runs
  "$@" <&0 &
  child=$!
  printf 'child=%s\nchildstart=%s\n' "$child" "$(started "$child")" >> "$LOCK/owner"
  if [ "$MAXRUN" -gt 0 ]; then watch_limit "$child" "$(started "$child")" < /dev/null > /dev/null 2>&1 & limiter=$!; fi
  wait "$child"; rc=$?
  if [ -n "$limiter" ]; then
    # Past the limit: the lock stays held until the last process of the command is gone.
    if [ -e "$LOCK/expired" ]; then
      wait "$limiter" 2>/dev/null; rc=124
      echo "heavy-run: stopped after ${MAXRUN}s (--max-run)" >&2
    else kill "$limiter" 2>/dev/null; wait "$limiter" 2>/dev/null; fi
  fi
  child=""; limiter=""
  return "$rc"
}
# watch_limit <pid> <its start time>: stop that process and all it started once it ran MAXRUN
# seconds. It counts its own sleeps, which stand still while the machine sleeps.
watch_limit() {
  local ran=0 step pids p n=0
  while [ "$ran" -lt "$MAXRUN" ]; do
    step=$((MAXRUN - ran)); [ "$step" -le 5 ] || step=5
    sleep "$step"; ran=$((ran + step))
    alive "$1" "$2" || return 0
  done
  : > "$LOCK/expired"
  # The list is taken before TERM: a child that ignores it loses its parent and would not be found again.
  pids="$(tree "$1")"
  # shellcheck disable=SC2086
  kill -TERM $pids 2>/dev/null
  while [ "$n" -lt "$KILL_AFTER" ]; do
    p=""; for p in $pids; do kill -0 "$p" 2>/dev/null && break; p=""; done
    [ -n "$p" ] || return 0
    sleep 1; n=$((n + 1))
  done
  # shellcheck disable=SC2086
  kill -KILL $pids 2>/dev/null
}
# tree <pid>: the process and everything it started, children first.
tree() { local p; for p in $(pgrep -P "$1" 2>/dev/null); do tree "$p"; done; echo "$1"; }

# Already inside the lock (a wrapped command that wraps its own test run): do not wait for
# ourselves. Only while the wrapper that started us still holds it; a process that outlived
# its heavy run takes its turn like anyone else.
if [ -n "${HEAVY_RUN_HELD:-}" ] && [ "$HEAVY_RUN_HELD" = "$LOCK:$(field pid)" ]; then
  exec "$@"
fi

held=0; child=""; limiter=""; ticket=""
# kill_tree <pid>: TERM the process and everything it started (a `-c` line with `&&`, a test
# runner's workers), so nothing heavy keeps running after the lock is released.
kill_tree() {
  # shellcheck disable=SC2046
  kill -TERM $(tree "$1") 2>/dev/null
}
leave_queue() { [ -z "$ticket" ] || rm -f "$QUEUE/$ticket" "$QUEUE/.load-$ticket"; ticket=""; }
release() { leave_queue; [ "$held" -eq 1 ] && [ "$(field pid)" = "$$" ] && rm -rf "$LOCK"; held=0; }
on_signal() {
  [ -z "$limiter" ] || kill "$limiter" 2>/dev/null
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

load_now() {
  local l
  if [ -n "${HEAVY_RUN_LOADAVG_FILE:-}" ]; then l="$(cat "$HEAVY_RUN_LOADAVG_FILE" 2>/dev/null)"   # tests
  else l="$(sysctl -n vm.loadavg 2>/dev/null | awk '{ print $2 }')"; [ -n "$l" ] || l="$(awk '{ print $1 }' /proc/loadavg 2>/dev/null)"; fi
  case "$l" in *[!0-9.]*) ;; *) echo "$l" ;; esac
}
# load_high: --max-load was given and the load is not below it. A load that cannot be read never blocks.
load_high() { [ -n "$MAXLOAD" ] && over "$MAXLOAD"; }
over() { local l; l="$(load_now)"; [ -n "$l" ] && awk -v l="$l" -v m="$1" 'BEGIN { exit !(l >= m) }'; }
# The arrival time in microseconds; whole seconds where perl is missing.
arrival() { perl -MTime::HiRes=time -e 'printf "%018d", time() * 1000000' 2>/dev/null || printf '%018d' "$(date +%s)000000"; }
# clean_tree: the git tree of this folder, or "-" unless it is the top of a clean checkout. A
# run in a subfolder may test only that part, so it never counts for the whole tree.
clean_tree() {
  local st
  if [ "$(git rev-parse --show-toplevel 2>/dev/null)" = "$(pwd -P)" ] \
    && st="$(git --no-optional-locks status --porcelain 2>/dev/null)" && [ -z "$st" ]; then
    git rev-parse -q --verify 'HEAD^{tree}' 2>/dev/null || echo -
  else echo -; fi
}
# log_run <start> <exit code> <tree before>: written while the lock is held, so lines never mix.
log_run() {
  local after hash new="$RUNS.$$"
  after="$(clean_tree)"; [ "$after" = "$3" ] || after="-"
  hash="$(printf '%s' "$hashed" | { shasum -a 256 2>/dev/null || sha256sum; } | awk '{ print $1 }')"
  { tail -n 999 "$RUNS" 2>/dev/null
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$(( $(date +%s) - $1 ))" "$2" "$(printf '%s' "$PWD" | tr '\t\n' '  ')" "$after" "$hash"
  } > "$new" 2>/dev/null && mv -f "$new" "$RUNS" 2>/dev/null || rm -f "$new"
}

{ mkdir -p "$(dirname "$LOCK")" && mkdir -p "$QUEUE"; } 2>/dev/null || cannot
# The ticket appears with its content already in it: an empty one would look abandoned.
ticket="$(arrival)-$$"
write_ticket() { { mkdir -p "$QUEUE" && started "$$" > "$QUEUE/.$ticket" && mv "$QUEUE/.$ticket" "$QUEUE/$ticket"; } 2>/dev/null; }
write_ticket || { ticket=""; cannot; }

waited=0; said=0; last=""; orphan=0
while :; do
  tickets="$(live_tickets)"
  place="$(my_place "$tickets")"
  # Someone emptied the queue folder: take the same place again.
  if [ -z "$place" ]; then write_ticket || { ticket=""; cannot; }; place=1; tickets="$ticket"; fi
  count="$(printf '%s\n' "$tickets" | grep -c .)"
  pid=""; why=""; high=0
  if load_high; then high=1; echo "$MAXLOAD" > "$QUEUE/.load-$ticket"; elif [ -n "$MAXLOAD" ]; then rm -f "$QUEUE/.load-$ticket"; fi
  if [ "$place" -eq 1 ] && [ ! -e "$LOCK" ] && [ "$high" -eq 1 ]; then
    why="load"
  elif [ "$place" -eq 1 ] && [ "$high" -eq 0 ] && mkdir "$LOCK" 2>/dev/null; then
    printf 'pid=%s\npidstart=%s\nsince=%s\nepoch=%s\ncwd=%s\ncmd=%s\n' "$$" "$(started "$$")" "$(date '+%Y-%m-%d %H:%M:%S')" "$(date +%s)" "$PWD" "$shown" > "$LOCK/owner" 2>/dev/null
    # Another waiter may have removed the folder before the owner file was written: try again.
    if [ "$(field pid)" = "$$" ]; then held=1; leave_queue; break; fi
    continue
  else
    [ -d "$LOCK" ] || [ -w "$(dirname "$LOCK")" ] || cannot
    pid="$(field pid)"
    if [ -n "$pid" ] || [ ! -e "$LOCK" ]; then orphan=0; else orphan=$((orphan + POLL)); fi
    if { [ -n "$pid" ] && ! holder_alive; } || [ "$orphan" -gt "$GRACE" ]; then
      if take_over "$pid"; then orphan=0; continue; fi
    fi
  fi
  if [ "$waited" -ge "$TIMEOUT" ]; then
    if [ -n "$pid" ]; then state="PID $pid still holds the lock $LOCK"; else state="the lock $LOCK is free, but others come first"; fi
    if [ "$why" = load ]; then echo "heavy-run: gave up after ${waited}s; the 1-minute load is $(load_now), not below $MAXLOAD (--max-load). Report this; do not run the command without the lock." >&2
    else echo "heavy-run: gave up after ${waited}s; $state. This run was at place $place of $count in the queue. Report this; do not run the command without the lock." >&2; fi
    exit 75
  fi
  if [ "$why" = load ] || [ -n "$pid" ]; then
    if [ "$why:$pid:$place" != "$last" ] || [ $((waited - said)) -ge "$SAY_EVERY" ]; then
      if [ "$why" = load ]; then echo "heavy-run: waiting for the 1-minute load ($(load_now)) to fall below $MAXLOAD; the lock is free" >&2
      else echo "heavy-run: waiting for $(holder); place $place of $count in the queue" >&2; fi
      last="$why:$pid:$place"; said="$waited"
    fi
  fi
  sleep "$POLL"; waited=$((waited + POLL))
done

export HEAVY_RUN_HELD="$LOCK:$$"
tree_before="$(clean_tree)"; begun="$(date +%s)"
run "$@"; rc=$?
log_run "$begun" "$rc" "$tree_before"
release
exit "$rc"
