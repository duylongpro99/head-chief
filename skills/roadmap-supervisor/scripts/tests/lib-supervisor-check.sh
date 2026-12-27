#!/usr/bin/env bash
# shellcheck shell=bash disable=SC2034
# Shared by the supervisor-check tests, which source it: stubs on PATH, a throwaway root, and
# the helpers that make a repository with a supervisor folder. Run on its own it does nothing.
set -u   # no pipefail: grep -q and head may close a pipe before its writer is done
[ "${BASH_SOURCE[0]}" != "$0" ] || exit 0

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CHECK="$HERE/../supervisor-check.sh"
PW="$HERE/../pending-watch.sh"
ROOT="$(mktemp -d "${TMPDIR:-/tmp}/supervisor-check-test.XXXXXX")"
ROOT="$(cd "$ROOT" && pwd -P)"
export SUPERVISOR_HOME="$ROOT/supervisor" PENDING_POLL_SECONDS=1
export HERDR_STUB_PANES="$ROOT/panes" HERDR_STUB_AGENTS="$ROOT/agents.json"
# Never the operator's own transcripts, and a machine that never slept.
export WORKER_WATCH_CLAUDE_DIR="$ROOT/claude" SUPERVISOR_CHECK_WAKETIME="" SUPERVISOR_CHECK_SLEEPTIME=""
# accept takes the heavy-run lock: keep it inside the test folder. A calm machine by default.
export HEAVY_RUN_LOCK="$ROOT/heavy-run.lock" HEAVY_RUN_POLL_SECONDS=1
export SUPERVISOR_CHECK_LOADAVG=1.50 SUPERVISOR_CHECK_NCPU=8 SUPERVISOR_CHECK_MEMFREE_PCT=60
export SUPERVISOR_CHECK_SWAP_USED_PCT=20 SUPERVISOR_CHECK_BOOTTIME=1000
HR="$(cd "$HERE/.." && pwd -P)/heavy-run.sh"

mkdir -p "$ROOT/bin"
cat > "$ROOT/bin/herdr" <<'STUB'
#!/usr/bin/env bash
case "$1 $2" in
  "agent list") cat "$HERDR_STUB_AGENTS" 2>/dev/null ;;
  "pane list") cat "$HERDR_STUB_PANES" 2>/dev/null ;;
  "pane current") echo '{"result":{"pane":{"pane_id":"W:p1","tab_id":"W:t1","agent_session":{"value":"sid-sup"}}}}' ;;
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

cleanup() { pkill -f "(pending|worker)-watch.sh watch $ROOT" 2>/dev/null; rm -rf "$ROOT"; }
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

