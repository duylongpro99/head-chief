#!/usr/bin/env bash
# overnight.sh — keep this Mac awake until a set time, only when the operator asked for it.
#
#   overnight.sh on     <dir> --until HH:MM   # the next HH:MM, at most 16 hours away
#   overnight.sh off    <dir>
#   overnight.sh status <dir>                 # "on until <date> HH:MM (<n> min left)" or "off"
#
# on: prints the power source and the lid state, then starts `caffeinate -i -s` with a time
#   limit, so it always ends by itself. Run again while it is on, it only moves the end time:
#   there is never a second process. On battery it warns: closing the lid still puts the
#   machine to sleep, and nothing here can prevent that (`-s` works only on mains power).
# off: stops only the process this script started, after checking that it is caffeinate.
# Nothing else in this skill keeps the machine awake: without `on` there is no caffeinate.
# State: <dir>/.overnight/ (pid, until). macOS only; elsewhere it says so and exits 1.
set -uo pipefail

die() { echo "overnight: $*" >&2; exit 1; }
usage() { awk 'NR == 1 { next } !/^#/ { exit } { sub(/^# ?/, ""); print }' "$0"; }

[ "$#" -ge 1 ] || { usage >&2; exit 2; }
cmd="$1"; shift
case "$cmd" in -h|--help|help) usage; exit 0 ;; on|off|status) ;; *) usage >&2; exit 2 ;; esac
[ "$#" -ge 1 ] && [ -d "$1" ] || die "$cmd needs the supervisor folder"
DIR="$(cd "$1" && pwd -P)"; shift
STATE="$DIR/.overnight"
MAX_HOURS=16

# running: the recorded process is still the caffeinate started here. Its arguments are compared
# too, so a PID that was reused, even by another caffeinate, is never touched.
running() {
  local pid
  pid="$(cat "$STATE/pid" 2>/dev/null)"
  [ -n "$pid" ] && ps -p "$pid" -o command= 2>/dev/null | sed 's/ *$//' | grep -q "caffeinate $(cat "$STATE/args" 2>/dev/null)\$"
}
stop_it() { if running; then kill "$(cat "$STATE/pid")" 2>/dev/null; fi; rm -f "$STATE/pid" "$STATE/until" "$STATE/args"; }

cmd_status() {
  if ! running; then echo "off"; return 0; fi
  local end; end="$(cat "$STATE/until")"
  echo "on until $(date -r "$end" '+%Y-%m-%d %H:%M') ($(( (end - $(date +%s)) / 60 )) min left)"
}

cmd_on() {
  local until="" now end secs power lid
  [ "$#" -eq 2 ] && [ "$1" = --until ] && until="$2"
  [[ "$until" =~ ^([01][0-9]|2[0-3]):[0-5][0-9]$ ]] || die "usage: on <dir> --until HH:MM (24-hour clock)"
  [ "$(uname -s)" = Darwin ] && command -v caffeinate > /dev/null 2>&1 || die "keeping the machine awake is only supported on macOS"
  now="$(date +%s)"
  end="$(date -j -f '%Y-%m-%d %H:%M:%S' "$(date '+%Y-%m-%d') $until:00" +%s)" || die "cannot read the time $until"
  # Already past today: tomorrow. By calendar day, so a clock change does not shift it.
  [ "$end" -gt "$now" ] || end="$(date -j -v+1d -f '%Y-%m-%d %H:%M:%S' "$(date '+%Y-%m-%d') $until:00" +%s)"
  secs=$((end - now))
  [ "$secs" -le $((MAX_HOURS * 3600)) ] || die "$until is more than $MAX_HOURS hours away; ask the operator for an earlier time"

  power="$(pmset -g ps 2>/dev/null | sed -n "s/^Now drawing from '\(.*\)'.*/\1/p")"
  lid="$(ioreg -r -k AppleClamshellState -d 1 2>/dev/null | sed -n 's/.*"AppleClamshellState" = \(.*\)$/\1/p' | head -n 1)"
  case "$lid" in Yes) lid=closed ;; No) lid=open ;; *) lid=unknown ;; esac
  echo "power: ${power:-unknown}; lid: $lid"
  case "$power" in
    *Battery*) echo "WARN: on battery, closing the lid puts the machine to sleep and this mode cannot prevent it. Plug it in and leave the lid open." ;;
  esac

  mkdir -p "$STATE" || die "cannot write $STATE"
  stop_it
  nohup caffeinate -i -s -t "$secs" < /dev/null > /dev/null 2>&1 &
  echo "$!" > "$STATE/pid"; echo "$end" > "$STATE/until"; echo "-i -s -t $secs" > "$STATE/args"
  # The new process shows this script's name until it has become caffeinate.
  for _ in 1 2 3 4 5 6 7 8 9 10; do sleep 0.2; ! running || break; done
  running || { stop_it; die "caffeinate did not start"; }
  cmd_status
}

case "$cmd" in
  on) cmd_on "$@" ;;
  off) if running; then stop_it; echo "off"; else stop_it; echo "off (it was not on)"; fi ;;
  status) cmd_status ;;
esac
