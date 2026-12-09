#!/usr/bin/env bash
# envoy-session.sh — open, prompt, wait for and close one envoy worker session (a non-Claude
# agent pane) through the envoy-peer skill's scripts. The only entry point the supervisor uses.
#
#   envoy-session.sh kinds
#   envoy-session.sh start <name> --kind K [--model M] [--timeout-min N]
#   envoy-session.sh start --run <run>
#   envoy-session.sh send <run> "<one line>"
#   envoy-session.sh wait <run>
#   envoy-session.sh stop <run>
#
# Run start from the session directory: the envoy opens there, in a new Herdr tab, and its
# run folder is <git toplevel>/.envoy/runs/<id>/ (self-ignored).
# kinds: prints `probe.sh list` (kind, selectable or why not, binary path; tab-separated).
# start: creates the run and prints `run=<run folder>` first, before any step that can fail,
#   then opens the pane, labels it <name> (also when a later step fails), sends a READY test
#   prompt and prints `pane=<pane id>`. Takes up to about 7 minutes: give the Bash tool
#   `timeout: 600000`. Exits with the envoy-peer code of the step that failed: 4 the agent is
#   at a sign-in, trust or approval screen; 6 the test prompt was not taken; 7 READY was not
#   written; 3 READY not done within 4 minutes; 10 the pane is gone; 11 the agent was not
#   ready in 90 s. `start --run <run>` resumes from opening the pane (after the operator
#   finished signing in, or to wait again for READY); it is safe to run again.
# send: sends one line when the agent is idle or done. Exit 0 and `sent` once the line went
#   out: then start `wait` in the background, always; it reports how the turn ended, also when
#   it already ended. Any other exit means the line was NOT sent: 3 the agent stayed busy;
#   8 it still works on the previous line; 4 it sits at a sign-in, trust or approval screen;
#   6 it did not take the line; 5 it stayed busy past the time limit; 10 the pane is gone.
#   Each line gets the full --timeout-min of start (480 by default) from the moment it is
#   sent: time spent waiting for the operator between lines does not count. A sent line also
#   touches <run>/line-sent, which tells resume that the brief went out.
# wait: waits, as long as it takes, until the turn of the last line sent ends. Run it in the
#   background right after a send that exited 0. Never sends anything. Exit codes:
#     0 turn ended and <run>/result.md was rewritten with one valid `Status:` line (printed)
#     4 the agent is at a sign-in, trust or approval screen (needs the operator)
#     5 the turn ran past its time limit
#     7 turn ended but result.md is missing, stale or has no valid `Status:` line
#     10 the pane or agent is gone
#     any other code: an answer prompt-wait.sh did not expect (Herdr restarted, say)
#   send and wait never print the envoy's pane text (they pass --no-read).
# stop: closes the run's pane (`cleanup.sh --run`); prints what it reports, its exit code.
#
# envoy-peer is searched in $ENVOY_PEER_DIR, next to this skill's real folder,
# ./.claude/skills, ~/.claude/skills and ~/.agents/skills. Exit 1 when it is not installed,
# 2 on a usage error.
set -uo pipefail

PROG=envoy-session
usage() { awk 'NR == 1 { next } !/^#/ { exit } { sub(/^# ?/, ""); print }' "$0"; }
die() { echo "$PROG: $*" >&2; exit 1; }
usage_die() { echo "$PROG: $*" >&2; echo "run without arguments for usage" >&2; exit 2; }

STATUS_RE='^Status: (DONE|DONE_WITH_CONCERNS|BLOCKED|NEEDS_CONTEXT)$'
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

find_envoy_peer() {
  local d
  for d in "${ENVOY_PEER_DIR:-}" "$HERE/../../envoy-peer" "$PWD/.claude/skills/envoy-peer" \
    "$HOME/.claude/skills/envoy-peer" "$HOME/.agents/skills/envoy-peer"; do
    [ -n "$d" ] && [ -x "$d/scripts/prompt-wait.sh" ] && { (cd "$d/scripts" && pwd -P); return 0; }
  done
  return 1
}

EP=""
need_ep() {
  EP="$(find_envoy_peer)" \
    || die "envoy-peer skill not installed (searched \$ENVOY_PEER_DIR, next to this skill, ./.claude/skills, ~/.claude/skills, ~/.agents/skills)"
}

# run_dir <dir>: absolute path of an existing run folder.
run_dir() {
  [ -n "${1:-}" ] || usage_die "a run folder is required"
  [ -f "$1/run.json" ] || die "no run.json in $1"
  (cd "$1" && pwd -P)
}

cmd_kinds() {
  need_ep
  "$EP/probe.sh" list
}

# The READY test prompt. Resent after a block; when a sent one is still running, only waited for.
smoke() {
  local run="$1" out rc
  out="$("$EP/prompt-wait.sh" --run "$run" --role envoy --no-read --expect "$run/smoke.txt" \
    --match '^READY$' --wait-ms 240000 --text "Write the single word READY to $run/smoke.txt and reply only with that path." 2>&1)"
  rc=$?
  if [ "$rc" -eq 8 ]; then
    out="$("$EP/prompt-wait.sh" --run "$run" --role envoy --no-read --expect "$run/smoke.txt" --match '^READY$' --wait-ms 240000 2>&1)"
    rc=$?
  fi
  [ "$rc" -eq 0 ] || { printf '%s\n' "$out"; return "$rc"; }
  return 0
}

cmd_start() {
  local name="" kind="" model="" timeout=480 run="" out rc pane
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --kind) [ "$#" -ge 2 ] || usage_die "--kind needs a value"; kind="$2"; shift 2 ;;
      --model) [ "$#" -ge 2 ] || usage_die "--model needs a value"; model="$2"; shift 2 ;;
      --timeout-min) [ "$#" -ge 2 ] || usage_die "--timeout-min needs minutes"; timeout="$2"; shift 2 ;;
      --run) [ "$#" -ge 2 ] || usage_die "--run needs a folder"; run="$2"; shift 2 ;;
      -*) usage_die "unknown flag: $1" ;;
      *) [ -z "$name" ] || usage_die "only one session name is allowed"; name="$1"; shift ;;
    esac
  done
  need_ep
  if [ -n "$run" ]; then
    [ -z "$name$kind$model" ] || usage_die "start --run takes no name, --kind or --model"
    run="$(run_dir "$run")" || exit $?
    name="$(cat "$run/session-name" 2>/dev/null)"
  else
    [ -n "$name" ] || usage_die "start needs a session name"
    [ -n "$kind" ] || usage_die "start needs --kind"
    case "$timeout" in ''|*[!0-9]*) usage_die "--timeout-min must be minutes" ;; esac
    local args=("$name" --kind "$kind" --placement tab --max-rounds 1 --timeout-min "$timeout" --cwd "$PWD")
    [ -z "$model" ] || args+=(--model "$model")
    run="$("$EP/new-run.sh" "${args[@]}")" || exit $?
    run="$(printf '%s\n' "$run" | tail -1)"
    printf '%s\n' "$name" > "$run/session-name"
    printf '%s\n' "$timeout" > "$run/turn-limit-min"
  fi
  echo "run=$run"
  out="$("$EP/start.sh" --run "$run" --role envoy 2>&1)"; rc=$?
  # Label the pane <name> even when it stopped at a sign-in screen: the operator looks for that label.
  pane="$(jq -r '.envoy.pane // empty' "$run/run.json" 2>/dev/null)"
  [ "$rc" -ne 0 ] || [ -n "$pane" ] || pane="$(printf '%s\n' "$out" | tail -1)"
  if [ -n "$name" ] && [ -n "$pane" ]; then
    if herdr pane rename "$pane" "$name" >/dev/null 2>&1; then
      [ "$rc" -eq 0 ] || out="$out
relabelled: pane $pane is now labelled $name"
    else
      echo "$PROG: warning: could not label pane $pane $name" >&2
    fi
  fi
  [ "$rc" -eq 0 ] || { printf '%s\n' "$out"; exit "$rc"; }
  smoke "$run" || exit $?
  echo "pane=$pane"
}

prompted_at() { jq -r '.envoy.prompted_at // empty' "$1/run.json" 2>/dev/null; }

# extend_limit <run>: envoy-peer counts the time limit from the first prompt (the READY test);
# move it so the next line gets the whole per-turn limit, whatever happened before.
extend_limit() {
  local run="$1" per tm
  per="$(cat "$run/turn-limit-min" 2>/dev/null)"
  case "$per" in ''|*[!0-9]*) per=480 ;; esac
  tm="$(jq -r --argjson per "$per" '(.dispatched_at // empty) | sub("\\.[0-9]+"; "") | fromdateiso8601
      | ((now - .) / 60 | ceil) + $per' "$run/run.json" 2>/dev/null)"
  [ -n "$tm" ] || return 0
  "$EP/run-state.sh" --run "$run" set timeout_minutes "$tm" > /dev/null \
    || echo "$PROG: warning: could not extend the time limit of $run" >&2
}

cmd_send() {
  [ "$#" -eq 2 ] || usage_die "send needs a run folder and one line"
  local run line out rc before
  line="$2"
  [ -n "$line" ] || usage_die "send needs a non-empty line"
  case "$line" in *$'\n'*|*$'\r'*) usage_die "send takes one line: put the content in a file and send its path" ;; esac
  need_ep
  run="$(run_dir "$1")" || exit $?
  before="$(prompted_at "$run")"
  extend_limit "$run"
  out="$("$EP/prompt-wait.sh" --run "$run" --role envoy --no-read --text "$line" --wait-ms 15000 \
    --expect "$run/result.md" --match "$STATUS_RE" 2>&1)"
  rc=$?
  # prompt-wait.sh records prompted_at right before it sends, so a new value means the line went
  # out. Whatever the turn did next (still working, ended, blocked, timed out, gone), the
  # waiter reports it. Only 6 (typed but never started) counts as not sent.
  if [ "$(prompted_at "$run")" != "$before" ]; then
    case "$rc" in 0|3|4|5|7|10) touch "$run/line-sent"; echo "sent"; exit 0 ;; esac
  fi
  printf '%s\n' "$out"
  exit "$rc"
}

# check_result <run> <prompted_at>: print the one valid Status line of result.md written since then.
check_result() {
  local f="$1/result.md" sent m n
  [ -f "$f" ] || { echo "missing: $f"; return 7; }
  sent="$(jq -rn --arg t "$2" '$t | sub("\\.[0-9]+"; "") | fromdateiso8601' 2>/dev/null)"
  m="$(stat -f %m "$f" 2>/dev/null || stat -c %Y "$f" 2>/dev/null)"
  [ -n "$sent" ] && [ -n "$m" ] && [ "$m" -ge "$sent" ] || { echo "stale: $f"; return 7; }
  n="$(grep -Ec -- "$STATUS_RE" "$f")"
  [ "$n" = 1 ] || { echo "no-match: $f"; return 7; }
  grep -E -- "$STATUS_RE" "$f"
}

cmd_wait() {
  [ "$#" -eq 1 ] || usage_die "wait needs a run folder"
  local run out rc
  need_ep
  run="$(run_dir "$1")" || exit $?
  # The turn may have ended already (within send's 15 s, or seen by an earlier waiter):
  # then check result.md against the time the line was sent, as prompt-wait.sh does.
  local p s
  p="$(prompted_at "$run")"
  s="$(jq -r '.envoy.settled_at // empty' "$run/run.json" 2>/dev/null)"
  if [ -n "$p" ] && [ -n "$s" ]; then
    check_result "$run" "$p"
    exit $?
  fi
  while :; do
    out="$("$EP/prompt-wait.sh" --run "$run" --role envoy --no-read --expect "$run/result.md" --match "$STATUS_RE" 2>&1)"
    rc=$?
    [ "$rc" -eq 3 ] || break
  done
  printf '%s\n' "$out"
  exit "$rc"
}

cmd_stop() {
  [ "$#" -eq 1 ] || usage_die "stop needs a run folder"
  local run
  need_ep
  run="$(run_dir "$1")" || exit $?
  "$EP/cleanup.sh" --run "$run"
}

sub="${1:-}"; shift || true
case "$sub" in
  kinds) cmd_kinds "$@" ;;
  start) cmd_start "$@" ;;
  send) cmd_send "$@" ;;
  wait) cmd_wait "$@" ;;
  stop) cmd_stop "$@" ;;
  ""|-h|--help) usage ;;
  *) usage_die "unknown command: $sub" ;;
esac
