#!/usr/bin/env bash
# supervisor-check.sh — the mechanical checks of a roadmap supervisor, without calling any model.
#
#   supervisor-check.sh preflight <project path> [--test '<command>'] [--secrets '<REF>...']
#   supervisor-check.sh setup  <dir> --repo <path> --main <branch> [--test '<command>']
#   supervisor-check.sh grant-script <dir> --ttl <ttl> <REF>...
#   supervisor-check.sh secrets-marker <worktree path>
#   supervisor-check.sh resume <dir> [--full]
#   supervisor-check.sh baseline <dir> --add '<path>' --reason '<why>'
#   supervisor-check.sh adopt  <dir> <sha> --by supervisor|operator --reason '<why>' [--secret-ok <file>:<line>]...
#   supervisor-check.sh accept <dir> <item> <sha> [--merge] [--also <sha>]... [--running <sha>]...
#                              [--brief <file>] [--scope <path-or-glob>]... [--allow-dirty <path-or-glob>]...
#                              [--report <file>] [--no-tests] [--fresh-tests] [--secret-ok <file>:<line>]...
#   supervisor-check.sh confirm <dir> <item>
#   supervisor-check.sh accepted <dir>
#   supervisor-check.sh archive-decisions <dir> [--dry-run]
#   supervisor-check.sh reopen <dir>
#
# preflight: run first at Start, before the supervisor folder exists. Checks HERDR_ENV=1,
#   resolves the eight script paths (this skill's pending-watch.sh, worker-watch.sh,
#   supervisor-check.sh, heavy-run.sh, envoy-session.sh and overnight.sh, and the managed-session skill's create-session.sh and stop-session.sh,
#   searched in $MANAGED_SESSION_DIR, <project>/.claude/skills, ~/.claude/skills,
#   ~/.agents/skills) and checks each role skill of references/role-skill-map.md in
#   <project>/.claude/skills or ~/.claude/skills. Prints the paths to record in Config, the
#   absolute session directory (the folder create-session.sh must run from: a new session
#   takes the current directory and sees only the skills installed there), the machine
#   (cores, memory) with the parallel cap to recommend for it, the envoy kinds a worker tier
#   may use (`Envoy kinds:`, from `envoy-session.sh kinds`; "none" when the envoy-peer skill
#   is missing or no kind is selectable, never a failure), and each missing role skill.
#   When the sandbox is on in the project's .claude/settings.json, .claude/settings.local.json
#   or ~/.claude/settings.json, it fails when a sandbox.filesystem.denyRead entry (or a
#   permissions.deny Read(...) rule) covers this skill's scripts folder or the program of --test
#   and no narrower allowRead entry reopens it: worker sessions could not run heavy-run.sh or
#   the tests (exit 126). The narrower path wins; a deny wins a tie. It warns when no PreToolUse
#   hook in the project settings runs test-run-guard.py (see references/test-run-guard.md).
#   It prints a "Secrets:" block: the ak binary, whether the project wires the secrets-inject
#   hook (.claude/hooks/secrets-inject.cjs named in .claude/settings.json or settings.local.json),
#   whether it is an AK project (.agentkit/ownership.json: without it ak looks secrets up in the
#   shared default slot, which a --repo grant does not cover), and the claude pin of `ak secrets
#   trust claude` (ok, unpinned, or stale: no pinned binary is the claude on PATH, by path and
#   hash), and whether AGENTKIT_SECRETS_INJECT_AUTO_ALLOW=1 (without it each command that uses a
#   secret waits at a permission prompt; a WARN with --secrets). Without --secrets a problem there is a WARN. With --secrets '<REF> <REF>' each one is a
#   FAIL, and so is each ref missing from `ak secrets list`; grants are not checked (only a real
#   run can tell). Refs are upper case: [A-Z][A-Z0-9_]*.
#   It warns when this Claude session compacts only above 250 thousand tokens of context (from
#   the command line of the claude process above it, then the settings files): a supervisor
#   re-reads its whole context on every wake-up. The warning gives the command that opens a
#   session with a smaller window; a running session cannot change its own.
#   It prints the power source (`Power:`). A project folder that is not a git repository fails,
#   because setup would stop there; a folder that only holds repositories one level down is a
#   warning that names them.
#   Exits 1 only when the project folder, its repository, Herdr or a script is missing, the
#   sandbox blocks one, or --secrets finds a problem; a missing role skill or guard hook is a warning.
# grant-script: run after setup. Writes <dir>/grant-secrets.sh (mode 700, no value in it) for the
#   operator to run in a terminal of their own: a cd to the repository, then one
#   `ak secrets grant <REF> --agent claude --repo --ttl <ttl>` per ref. <ttl> is a number and
#   h, d or w (12h, 7d, 2w). It refuses a ref `ak secrets list` does not have yet. It never runs
#   the file: only the operator grants. Run it again with the full list whenever Config Secrets changes.
# secrets-marker: run in a new git worktree that will use secrets. Copies .agentkit/ownership.json
#   from the main checkout when the worktree has none, so ak looks its secrets up in the
#   repository's slot. When git would show .agentkit/ there, it adds /.agentkit/ to the repository's
#   local info/exclude, so `git worktree remove` still works. That exclude file is shared by every
#   worktree of the repository, the main checkout included, so .agentkit/ leaves git status there
#   too. Never commit that file.
# setup: run once at Start. Writes <dir>/.check/conf (repository, main branch, test command),
#   and, only when they do not exist yet, <dir>/.check/status-baseline (`git status
#   --porcelain` of the main checkout: what was modified or untracked before supervision) and
#   <dir>/.check/verified-head (the main head). Run it again to change the test command.
#   It also writes <dir>/.gitignore when missing, so this machine's run state (.check/,
#   .pending-state/, .worker-watch/, .overnight/, ledger.path, accepted.tsv, permission-suggestions.json, grant-secrets.sh, and the raw
#   questions/, ideas/, actions/, reports/ files) stays out of git while the Markdown
#   records (state.md, sessions.md, briefs/, follow-ups.md, pending decisions) can be committed.
# resume: run first on every wake-up, compaction or restart. Prints the main head and the
#   commits not checked yet, the machine's load (marked HIGH when the 1-minute load is above
#   six times the cores, free memory is below 10 percent, or swap is more than 80 percent
#   used while free memory is below 25 percent), a restart of the machine since the last resume, the loop state, TBD values and a
#   missing session dir or heavy-run.sh path in state.md Config, the sessions.md rows
#   still running and whether their panes exist (an envoy row, one naming a .envoy/runs/
#   folder, gets a DO line when no `envoy-session.sh wait <run>` process runs and its turn is
#   outstanding, ended without its report copied to reports/, never got its brief, or its pane
#   is blocked), the ledger state, the open items, the
#   watcher state and the accepted items. Then "DO now" with the commands that must follow,
#   and the rules in resume-rules.txt. It also prints the current time in the timezone of
#   Config, whether the machine slept since the last resume (once, with the sessions whose turn
#   was cut), the events `worker-watch.sh check` sees now, a worker watcher that is off, a
#   session name that no longer matches Config, a permission mode that differs between this
#   session and a worker, and a heavy-run lock held for more than 60 minutes. A state.md above
#   30 KB with old decisions in it gets a DO line for archive-decisions.
#   When a session runs (or the loop is paused), nothing needs doing and the main head,
#   sessions.md, the ledger, the actions, the accepted items, the panes, the load level and the
#   warnings are the same as at the last resume, it prints at most 6 lines that start with
#   "NO CHANGE" instead. --full always prints everything: use it after a compaction or a restart.
#   It changes nothing but its own notes in <dir>/.check/ (boot-time, last-resume, fingerprint).
# baseline: adds what git status shows now for <path> to the baseline, with the time and reason in
#   <dir>/.check/baseline-log: for a file that is not this supervision's and will stay.
# adopt: accounts for a commit on main that no worker made, so accept stops asking about it.
#   --by supervisor takes only a commit that changes nothing but the supervisor folder, text or
#   pictures in docs/ and plans/, or a Markdown file at the top (never CLAUDE.md or AGENTS.md).
#   --by operator needs an answered D<n>, or `operator said: "<their words>"`, in the reason. The added lines are
#   scanned for secrets as in accept. Logged in <dir>/.check/adopted.tsv.
# accept, then confirm: the only way an item becomes done. <sha> is the commit the report cites. Checks:
#   - <sha> is on the main branch; with --merge it is also a --no-ff merge (two parents);
#   - every first-parent commit on main after the verified head is <sha>, an --also commit of
#     the same session, an adopted commit, or a --running commit of a session that has not reported yet;
#   - every file changed by <sha> and the --also commits is inside the scope and outside <dir>.
#     The scope is every --scope, and with --brief (a file in <dir>) the paths its "Write scope:"
#     names in its first sentence; a path after "Do not touch:" is a FAIL unless a longer entry
#     allows it, and one named in any other way is a FAIL until --scope repeats it. Words that are not paths are left out;
#   - the main checkout has no modified path beyond the baseline, <dir> and the --allow-dirty
#     paths (report paths, the write scope of a session still running on main). An untracked
#     path is a FAIL only in the scope or where this session committed; elsewhere it is a WARN;
#   - the test command from setup exits 0 (skipped with --no-tests, or when none was set). When
#     the last run of the same command through heavy-run.sh on exactly main's content passed in
#     the last 24 hours, that result counts ("tests reused") unless --fresh-tests is given.
#     It prints `TESTS: <passed>/<total> (baseline <n>)` from the output of jest, vitest, pytest,
#     cargo or `go test -v`, with a WARN when fewer pass than at the last confirmed item, or
#     "count not recognised"; skipped tests are in neither number.
#     It runs through heavy-run.sh, so it waits while a session's heavy run holds the lock,
#     for at most 5 minutes; then it fails with "heavy-run lock not free": run accept again;
#   - every `path:line` cited in --report exists on main. Those lines are printed as
#     EVIDENCE for you to compare with the report's claim. `path:line@<sha>` is read at that
#     commit instead, when it belongs to this session (a line a later commit moved);
#   - secret-scan.sh finds no likely secret in --report or in the lines this session's
#     commits added. A hit names the file, line and kind, never the value; --secret-ok skips
#     one hit you have judged a false positive.
#   All pass: prints "RESULT: CHECKS PASS", keeps the result as pending, exits 0. The item
#   is not recorded yet. Any fail: prints each FAIL, keeps nothing, exits 1.
# confirm: run it after you compared the EVIDENCE lines with the report and did the checks
#   the script cannot do. Appends the item to <dir>/accepted.tsv and moves the verified head
#   (to main, or to the commit before the earliest --running commit; the commits of this
#   session are remembered so a later accept does not ask about them again). It refuses when accept
#   did not pass for the item, or when main moved since then (run accept again).
# accepted: prints <dir>/accepted.tsv (item, commit, time, tests|reused|no-tests).
# archive-decisions: moves the entries of "## Decisions" in state.md that are more than 3 days old
#   to <dir>/state-archive.md, unchanged and in order. It keeps an entry without a date, one that
#   names a delegation or its scope, a rule or a decision of the operator, one marked [keep], an idea or a D<n> or A<n> still open, and
#   one that names an item not done yet: the item's own ID or label (M1, billing-p03, Phase 2),
#   or a part of it (M1-p04) that accepted.tsv does not have. The old
#   state.md stays as state.md.bak. An entry already in the archive is not added again. --dry-run
#   only counts.
# reopen: for new items in a supervision that was finished (its ledger was closed). Keeps
#   accepted.tsv, prints the commits that reached main since the end, takes the main head as the
#   verified head and today's git status as the baseline (the old one stays as
#   status-baseline.bak), and prints the next commands. It refuses while the supervision still
#   runs: the ledger is not closed, a watcher is on, or sessions.md has a running row.
set -uo pipefail

die() { echo "supervisor-check: $*" >&2; exit 2; }
usage() { awk 'NR == 1 { next } !/^#/ { exit } { sub(/^# ?/, ""); print }' "$0"; }

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SELF="$HERE/$(basename "${BASH_SOURCE[0]}")"
PW="$HERE/pending-watch.sh"
SCAN="$HERE/secret-scan.sh"
HR="$HERE/heavy-run.sh"
ES="$HERE/envoy-session.sh"
WW="$HERE/worker-watch.sh"
OV="$HERE/overnight.sh"

# The machine is overloaded when the 1-minute load is above this many times the core count,
# or when less than this percentage of memory is free. One full test run limited to one
# package at a time reaches about 5 times the cores on a 10-core machine; two runs at once reached 7.6.
HIGH_LOAD_PER_CORE=6
LOW_MEMFREE_PCT=10
# Swap this full while memory is this tight is about to run out: in one run a jest run without
# a worker limit filled the swap in under a minute and the machine had to be restarted. Swap
# alone does not count: macOS grows the swap total only as it needs it, so a calm machine
# that swapped once shows it more than 80 percent used for days.
HIGH_SWAP_USED_PCT=80
SWAP_LOW_MEMFREE_PCT=25
# A heavy-run lock held longer than this is worth a look.
LOCK_LONG_SECONDS=3600
# How long accept waits for the heavy-run lock before it fails: it must fit in one tool call.
LOCK_WAIT_SECONDS="${SUPERVISOR_CHECK_LOCK_WAIT_SECONDS:-300}"
# A passed test run older than this is not used again, even on the same content.
REUSE_SECONDS=86400
# A supervisor whose context may grow past this is worth a warning, and so is a longer state.md.
MAX_COMPACT_WINDOW=250000
MAX_STATE_BYTES=30720

[ "$#" -ge 2 ] || { usage; exit 2; }
cmd="$1"; DIR="$2"; shift 2
if [ ! -d "$DIR" ]; then
  [ "$cmd" = preflight ] || die "no such folder: $DIR"
  echo "FAIL: no such project folder: $DIR"; echo "RESULT: PREFLIGHT FAIL; tell the operator and stop"; exit 1
fi
DIR="$(cd "$DIR" && pwd -P)"
CHECK="$DIR/.check"

q() { printf '%q' "$1"; }

load_conf() {
  [ -f "$CHECK/conf" ] || die "no $CHECK/conf; run: $(q "$SELF") setup $(q "$DIR") --repo <path> --main <branch> [--test '<command>']"
  REPO="$(sed -n 's/^repo=//p' "$CHECK/conf")"
  MAIN="$(sed -n 's/^main=//p' "$CHECK/conf")"
  TESTCMD="$(sed -n 's/^test=//p' "$CHECK/conf")"
  git -C "$REPO" rev-parse --verify -q "$MAIN^{commit}" > /dev/null || die "branch $MAIN not found in $REPO"
  # <dir> relative to the repository, when it lies inside it.
  REL=""
  case "$DIR/" in "$REPO"/*) REL="${DIR#"$REPO"/}" ;; esac
}

# compact_window <project>: the auto-compact window of the claude process this runs under, else of
# the settings files, else nothing (Claude Code's own default applies).
compact_window() {
  local pid="$PPID" args="" f v
  [ -z "${SUPERVISOR_CHECK_CLAUDE_ARGS+x}" ] || { args="$SUPERVISOR_CHECK_CLAUDE_ARGS"; pid=1; }
  while [ -n "$pid" ] && [ "$pid" -gt 1 ] 2>/dev/null; do
    args="$(ps -p "$pid" -o command= 2>/dev/null)"
    case "$args" in claude|claude\ *|*/claude|*/claude\ *) break ;; esac
    args=""; pid="$(ps -p "$pid" -o ppid= 2>/dev/null | tr -d ' ')"
  done
  v="$(printf '%s' "$args" | sed -n 's/.*"autoCompactWindow"[ ]*:[ ]*\([0-9][0-9]*\).*/\1/p')"
  for f in "$1/.claude/settings.local.json" "$1/.claude/settings.json" "$HOME/.claude/settings.json"; do
    [ -z "$v" ] && [ -f "$f" ] || continue
    v="$(tr -d '\n' < "$f" | sed -n 's/.*"autoCompactWindow"[ ]*:[ ]*\([0-9][0-9]*\).*/\1/p')"
  done
  printf '%s' "$v"
}

# matches <path> <pattern>...: the path equals a pattern, lies under it, or matches it as a glob.
matches() {
  local f="$1" p; shift
  for p in "$@"; do
    p="${p%/}"; case "$p" in ?*/\*\*) p="${p%/\*\*}" ;; ?*/\*) p="${p%/\*}" ;; esac
    [ -n "$p" ] || continue
    # shellcheck disable=SC2053
    if [ "$f" = "$p" ] || [[ "$f" == "$p"/* ]] || [[ "$f" == $p ]]; then return 0; fi
  done
  return 1
}

# skill_dir <project> <name>: the first folder holding the installed skill <name>, if any.
skill_dir() {
  local d
  for d in "$1/.claude/skills/$2" "$HOME/.claude/skills/$2" "$HOME/.agents/skills/$2"; do
    [ -f "$d/SKILL.md" ] && { echo "$d"; return 0; }
  done
  return 1
}

# Machine facts. Each prints nothing when it cannot be read; the SUPERVISOR_CHECK_* variables
# replace the real value in tests (set to empty: unreadable).
num() { case "$1" in ""|*[!0-9.]*|*.*.*|.) return 1 ;; *) echo "$1" ;; esac; }
ncpu() { num "${SUPERVISOR_CHECK_NCPU-$(sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null)}"; }
mem_gb() {
  local b
  if [ -n "${SUPERVISOR_CHECK_MEM_GB+x}" ]; then num "$SUPERVISOR_CHECK_MEM_GB"; return; fi
  if b="$(sysctl -n hw.memsize 2>/dev/null)" && [ -n "$b" ]; then echo $((b / 1073741824))
  elif b="$(awk '/^MemTotal:/ { print $2 }' /proc/meminfo 2>/dev/null)" && [ -n "$b" ]; then echo $(((b + 524288) / 1048576)); fi
}
loadavg() {
  if [ -n "${SUPERVISOR_CHECK_LOADAVG+x}" ]; then num "$SUPERVISOR_CHECK_LOADAVG"; return; fi
  num "$({ sysctl -n vm.loadavg 2>/dev/null | awk '{ print $2 }'; } || true)" && return
  num "$(awk '{ print $1 }' /proc/loadavg 2>/dev/null)"
}
memfree_pct() {
  if [ -n "${SUPERVISOR_CHECK_MEMFREE_PCT+x}" ]; then num "$SUPERVISOR_CHECK_MEMFREE_PCT"; return; fi
  num "$(memory_pressure 2>/dev/null | tail -n 1 | grep -oE '[0-9]+%' | tr -d '%')" && return
  num "$(awk '/^MemTotal:/ { t = $2 } /^MemAvailable:/ { a = $2 } END { if (t > 0) printf "%d", a * 100 / t }' /proc/meminfo 2>/dev/null)"
}
# Percentage of swap in use; nothing when there is no swap.
swap_used_pct() {
  if [ -n "${SUPERVISOR_CHECK_SWAP_USED_PCT+x}" ]; then num "$SUPERVISOR_CHECK_SWAP_USED_PCT"; return; fi
  num "$(sysctl -n vm.swapusage 2>/dev/null | awk '{ for (i = 1; i < NF; i++) { if ($i == "total") t = $(i + 2); if ($i == "used") u = $(i + 2) }
    } END { t += 0; u += 0; if (t > 0) printf "%d", u * 100 / t }')" && return
  num "$(awk '/^SwapTotal:/ { t = $2 } /^SwapFree:/ { f = $2 } END { if (t > 0) printf "%d", (t - f) * 100 / t }' /proc/meminfo 2>/dev/null)"
}
# Boot time in seconds since the epoch.
boot_time() {
  if [ -n "${SUPERVISOR_CHECK_BOOTTIME+x}" ]; then num "$SUPERVISOR_CHECK_BOOTTIME"; return; fi
  num "$(sysctl -n kern.boottime 2>/dev/null | sed -n 's/^{ *sec = \([0-9]*\),.*/\1/p')" && return
  num "$(awk '/^btime / { print $2 }' /proc/stat 2>/dev/null)"
}

# Epoch seconds of the last wake-up and the sleep before it; nothing where the system has none.
wake_time() {
  if [ -n "${SUPERVISOR_CHECK_WAKETIME+x}" ]; then num "$SUPERVISOR_CHECK_WAKETIME"; return; fi
  num "$(sysctl -n kern.waketime 2>/dev/null | sed -n 's/^{ *sec = \([0-9]*\),.*/\1/p')"
}
sleep_time() {
  if [ -n "${SUPERVISOR_CHECK_SLEEPTIME+x}" ]; then num "$SUPERVISOR_CHECK_SLEEPTIME"; return; fi
  num "$(sysctl -n kern.sleeptime 2>/dev/null | sed -n 's/^{ *sec = \([0-9]*\),.*/\1/p')"
}
# "AC Power" or "Battery Power"; nothing when it cannot be read.
power_source() { pmset -g ps 2>/dev/null | sed -n "s/^Now drawing from '\(.*\)'.*/\1/p"; }
# at <epoch> [timezone]: local date and time.
at() (
  [ -z "${2:-}" ] || export TZ="$2"
  date -r "$1" '+%Y-%m-%d %H:%M' 2>/dev/null || date -d "@$1" '+%Y-%m-%d %H:%M'
)

# session_facts: what Herdr and Claude Code know about this session and the running Claude rows
# of sessions.md, tab-separated: "self <name> <mode>" and "worker <name> <pane status> <mode>".
# "-" stands for a value that cannot be read. Exit 1 when Herdr cannot be read. No transcript text.
session_facts() {
  python3 -I - "$DIR/sessions.md" <<'PY'
import glob, json, os, re, subprocess, sys
claude = os.environ.get("WORKER_WATCH_CLAUDE_DIR") or os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude")
def herdr(*a):
    try: r = subprocess.run(("herdr",) + a, capture_output=True, text=True, errors="replace", timeout=20)
    except (OSError, subprocess.SubprocessError): return {}
    try: v = json.loads(r.stdout)["result"]
    except (ValueError, KeyError, TypeError): return {}
    return v if isinstance(v, dict) else {}
def sid_of(a): return str((a.get("agent_session") or {}).get("value") or "")
def mode_of(sid):
    files = glob.glob(os.path.join(claude, "projects", "*", sid + ".jsonl")) if re.fullmatch(r"[A-Za-z0-9-]+", sid) else []
    if not files: return "-"
    try:
        with open(max(files, key=os.path.getmtime), "rb") as f:
            size = f.seek(0, 2); f.seek(max(0, size - 200000)); tail = f.read().decode(errors="replace").splitlines()
    except OSError: return "-"
    for l in reversed(tail):
        if '"permissionMode"' not in l: continue
        try: e = json.loads(l)
        except ValueError: continue
        if isinstance(e, dict) and re.fullmatch(r"[A-Za-z]+", str(e.get("permissionMode") or "")): return e["permissionMode"]
    return "-"
me = herdr("pane", "current").get("pane") or {}
name = "-"
for p in glob.glob(os.path.join(claude, "sessions", "*.json")) if sid_of(me) else []:
    try:
        with open(p) as f: s = json.load(f)
    except (OSError, ValueError): continue
    if isinstance(s, dict) and s.get("sessionId") == sid_of(me) and s.get("name"): name = re.sub(r"\s+", " ", str(s["name"]))
print("self\t%s\t%s" % (name, mode_of(sid_of(me))))
agents = herdr("agent", "list").get("agents")
if agents is None: sys.exit(1)
agents = {a.get("pane_id"): a for a in agents}
try:
    with open(sys.argv[1], errors="replace") as f: lines = f.read().splitlines()
except OSError: lines = []
for l in lines:
    cells = [c.strip().strip("`*") for c in l.split("|")]
    if not any(c.startswith("running") for c in cells) or ".envoy/runs/" in l: continue
    pane = re.search(r"\b[A-Za-z0-9]+:p[A-Za-z0-9]+\b", l)
    a = agents.get(pane.group(0)) if pane else None
    print("worker\t%s\t%s\t%s" % (next((c for c in cells if c), "-"), a.get("agent_status", "-") if a else "no agent", mode_of(sid_of(a)) if a else "-"))
PY
}

# sandbox_check <project> <program path>...: prints a FAIL per folder or program worker
# sessions cannot read under the project's sandbox settings, and a WARN when the test-run
# guard hook is not installed. Exits with the number of FAILs. JSON parsing only.
sandbox_check() {
  python3 -I - "$HERE" "${SUPERVISOR_CHECK_HOME:-$HOME}" "$@" <<'PY'
import fnmatch, json, os, re, sys
# A bug or odd settings exit 3: preflight prints "sandbox check skipped", never a bare FAIL.
sys.excepthook = lambda *_: os._exit(3)
skill, home, proj, progs = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
def load(path):
    try:
        with open(path) as f:
            d = json.load(f)
        return d if isinstance(d, dict) else {}
    except Exception:
        return {}
files = [(os.path.join(home, ".claude", "settings.json"), os.path.join(home, ".claude")),
         (os.path.join(proj, ".claude", "settings.json"), proj),
         (os.path.join(proj, ".claude", "settings.local.json"), proj)]
# The project folder is the sessions' working folder: counted as readable.
enabled, fs_off, deny, allow = False, False, [], [os.path.realpath(proj)]
for path, base in files:  # later files take precedence for the flags; lists add up
    d = load(path)
    sb = d.get("sandbox") if isinstance(d.get("sandbox"), dict) else {}
    if isinstance(sb.get("enabled"), bool):
        enabled = sb["enabled"]
    fsys = sb.get("filesystem") if isinstance(sb.get("filesystem"), dict) else {}
    if isinstance(fsys.get("disabled"), bool):
        fs_off = fsys["disabled"]
    def paths(v):
        return [e for e in v if isinstance(e, str) and e] if isinstance(v, list) else []
    def expand(e):
        if e == "~" or e.startswith("~/"):
            return home + e[1:]
        if e.startswith("//"):
            return e[1:]
        return e if e.startswith("/") else os.path.normpath(os.path.join(base, e))
    deny += [(e, expand(e), path) for e in paths(fsys.get("denyRead"))]
    allow += [expand(e) for e in paths(fsys.get("allowRead"))]
    # Read(...) deny rules merge into the sandbox. Their paths: //abs, ~/home, /relative to
    # the settings file's base, anything else relative to the project.
    perms = d.get("permissions") if isinstance(d.get("permissions"), dict) else {}
    for rule in paths(perms.get("deny")):
        m = re.match(r"^Read\((.+)\)$", rule)
        if m:
            r = m.group(1)
            full = r[1:] if r.startswith("//") else home + r[1:] if r.startswith("~/") else \
                os.path.normpath(os.path.join(base if r.startswith("/") else proj, r.lstrip("/")))
            deny.append((rule, full, path))
def covers(pattern, target):
    pattern = pattern.rstrip("/") or "/"
    if any(c in pattern for c in "*?["):
        return fnmatch.fnmatch(target, pattern) or fnmatch.fnmatch(target, pattern + "/*")
    return target == pattern or target.startswith(pattern if pattern == "/" else pattern + "/")
fails = 0
def depth(pattern):
    return len([p for p in pattern.split("/") if p and not any(c in p for c in "*?[")])
def blocked(target):
    # The narrower path wins; a deny wins a tie.
    hits = [d for d in deny if covers(d[1], target)]
    if not hits:
        return None
    hit = max(hits, key=lambda d: depth(d[1]))
    opens = [a for a in allow if covers(a, target)]
    return None if opens and max(depth(a) for a in opens) > depth(hit[1]) else hit
if enabled and not fs_off:
    for label, target in [("this skill's scripts " + skill, skill)] + [("the test command's program " + p, p) for p in progs]:
        hit = blocked(os.path.realpath(target)) or blocked(target)
        if hit:
            fails += 1
            # A program needs its whole installation (bin/ and lib/), not only its own folder.
            folder = target if target == skill else os.path.dirname(target)
            if os.path.basename(folder) == "bin":
                folder = os.path.dirname(folder)
            print(f"FAIL: worker sessions cannot read {label} under the project sandbox (denyRead {hit[0]} in {hit[2]}); "
                  f"heavy-run.sh or the tests would exit 126. Fix (operator): add {folder} to sandbox.filesystem.allowRead "
                  f"in {proj}/.claude/settings.local.json (permissions.additionalDirectories does not reopen it)"
                  + (f", or copy the skill into {proj}/.claude/skills/" if target == skill else ""))
guard = False
for path, _ in files[1:]:
    hooks = load(path).get("hooks")
    groups = hooks.get("PreToolUse") if isinstance(hooks, dict) else None
    for g in groups if isinstance(groups, list) else []:
        for h in (g.get("hooks") if isinstance(g, dict) and isinstance(g.get("hooks"), list) else []):
            if isinstance(h, dict) and "test-run-guard.py" in str(h.get("command", "")):
                guard = True
if not guard:
    print(f"WARN: test-run guard hook not installed in {proj}/.claude/settings.local.json; see references/test-run-guard.md")
sys.exit(min(fails, 1))
PY
}

# A secret ref as this skill names them: <PROJECT>_<KEY>, upper case.
valid_ref() { [[ "$1" =~ ^[A-Z][A-Z0-9_]*$ ]]; }

# secrets_check <project> <strict 0|1> <ref>...: prints the "Secrets:" block. Each problem is a
# FAIL with its fix when strict, else one WARN in all. Exits 1 on a FAIL. Never reads a value:
# only `ak secrets trust claude` and `ak secrets list`, which print metadata.
secrets_check() {
  python3 -I - "$@" <<'PY'
import hashlib, json, os, shutil, subprocess, sys
sys.excepthook = lambda *_: (sys.stdout.flush(), os._exit(3))
proj, strict, refs = sys.argv[1], sys.argv[2] == "1", sys.argv[3:]
problems = []  # (short name, FAIL text with its fix)
print("Secrets:")
ak = shutil.which("ak")
print(f"  ak: {ak or 'missing'}")
if not ak:
    problems.append(("ak missing", "ak is not on PATH, so nothing resolves secret references. Fix (operator): install AgentKit"))

def read(path):
    try:
        with open(path, errors="replace") as f:
            return f.read()
    except OSError:
        return ""
hook_file = os.path.isfile(os.path.join(proj, ".claude", "hooks", "secrets-inject.cjs"))
home = os.environ.get("SUPERVISOR_CHECK_HOME") or os.path.expanduser("~")
wired = any("secrets-inject.cjs" in read(p) for p in (os.path.join(proj, ".claude", "settings.json"),
            os.path.join(proj, ".claude", "settings.local.json"), os.path.join(home, ".claude", "settings.json")))
if hook_file and wired:
    print("  hook: ok")
else:
    why = "not wired in .claude/settings.json, settings.local.json or ~/.claude/settings.json" if hook_file else "no .claude/hooks/secrets-inject.cjs"
    print(f"  hook: missing ({why})")
    problems.append(("hook missing", f"the secrets-inject hook is not ready in {proj} ({why}), so secret references in "
                     "Bash commands are not replaced. Fix (operator): run `ak init` or `ak update` in the project, "
                     "or wire .claude/hooks/secrets-inject.cjs for Bash in .claude/settings.json"))

if os.path.isfile(os.path.join(proj, ".agentkit", "ownership.json")):
    print("  ak project: ok")
else:
    print("  ak project: missing (no .agentkit/ownership.json)")
    problems.append(("not an AK project", f"{proj} has no .agentkit/ownership.json, so ak looks its secrets up in the "
                     "shared default slot and a --repo grant does not cover it. Fix: in a worktree, run "
                     "supervisor-check.sh secrets-marker <worktree>; in a main checkout, run `ak init` (operator)"))

def ak_data(*args):
    r = subprocess.run([ak, *args, "--json"], capture_output=True, text=True, timeout=60)
    return json.loads(r.stdout).get("data") if r.returncode == 0 else None
def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return "sha256:" + h.hexdigest()

repin = ("Fix (operator, in a terminal of their own): ak secrets trust claude --refresh, then run "
         "<dir>/grant-secrets.sh again (grants follow the pinned binary)")
if ak:
    try:
        t = ak_data("secrets", "trust", "claude")
    except Exception:
        t = None
    claude = shutil.which("claude")
    if not isinstance(t, dict):
        pin = "unknown (ak secrets trust claude failed)"
    elif not t.get("pinned"):
        pin = "unpinned"
    elif not claude:
        pin = "unknown (claude is not on PATH)"
    else:
        real = os.path.realpath(claude)
        bins = [b for b in (t.get("binaries") or [t]) if isinstance(b, dict) and b.get("path")]
        same = [b for b in bins if os.path.realpath(b["path"]) == real]
        if not same:
            pin = f"stale (pinned {', '.join(b['path'] for b in bins) or 'nothing'}; claude on PATH is {real})"
        elif all(str(b.get("fingerprint", "")).startswith("sha256:") for b in same) and sha256(real) not in [b["fingerprint"] for b in same]:
            pin = f"stale ({real} changed since it was pinned)"
        else:
            pin = "ok"
    print(f"  claude pin: {pin}")
    if pin == "unpinned":
        problems.append(("claude unpinned", f"claude is not pinned, so ak refuses every grant and lookup for it. {repin}"))
    elif pin != "ok":
        problems.append(("claude pin " + pin.split(" ")[0], f"claude pin is {pin}: Claude Code was updated or moved, and "
                         f"grants made for the old binary no longer apply. {repin}"))

if refs:
    try:
        stored = {e.get("ref") for e in (ak_data("secrets", "list") or []) if isinstance(e, dict)} if ak else None
    except Exception:
        stored = None
    if not ak:
        print("  refs: unknown (no ak)")
    elif stored is None:
        print("  refs: unknown (ak secrets list failed)")
        problems.append(("refs unknown", "could not read `ak secrets list`, so the refs are unchecked. Fix: run ak secrets list and read its error"))
    else:
        print("  refs: " + ", ".join(f"{r} {'ok' if r in stored else 'MISSING'}" for r in refs))
        for r in refs:
            if r not in stored:
                problems.append((f"{r} missing", f"ref {r} is not stored. Fix: `ak secrets set {r}` (operator), "
                                 "or import the project's .env as step 7 of references/start.md says"))
else:
    print("  refs: none named (pass --secrets '<REF>...' to check them and fail on any problem)")

# The hook asks for a permission prompt on every command it put a value in, even under
# --dangerously-skip-permissions, unless the operator opted in from their own environment.
auto = os.environ.get("AGENTKIT_SECRETS_INJECT_AUTO_ALLOW") == "1"
print(f"  auto-allow: {'on' if auto else 'off'} (AGENTKIT_SECRETS_INJECT_AUTO_ALLOW in this environment)")
if strict:
    for _, text in problems:
        print(f"FAIL: secrets: {text}")
    if not auto:
        print("WARN: secrets: AGENTKIT_SECRETS_INJECT_AUTO_ALLOW is not 1 here, so each command that uses a secret "
              "waits at a permission prompt in its pane, even under --dangerously-skip-permissions. For unattended "
              "workers the operator adds `export AGENTKIT_SECRETS_INJECT_AUTO_ALLOW=1` to the shell profile Herdr "
              "sessions start from; only panes started after that get it (restarting Herdr closes every running pane)")
elif problems:
    print(f"WARN: secrets not ready here ({', '.join(p[0] for p in problems)}); this matters only when workers need "
          "secrets: see the Secrets section of references/operator-gate.md")
sys.exit(1 if strict and problems else 0)
PY
}

cmd_preflight() {
  local proj="$DIR" fails=0 ms="" d s name map="$HERE/../references/role-skill-map.md" cores gb cap test="" prog progs=()
  local strict=0 refs=() r
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --test) [ "$#" -ge 2 ] || die "preflight: --test needs a value"; test="$2"; shift 2 ;;
      --secrets)
        [ "$#" -ge 2 ] || die "preflight: --secrets needs a value"
        set -f; for r in $2; do refs+=("$r"); done; set +f
        [ "${#refs[@]}" -ge 1 ] || die "preflight: --secrets needs at least one ref"
        for r in "${refs[@]}"; do valid_ref "$r" || die "preflight: bad ref name '$r': use upper case letters, digits and _ (<PROJECT>_<KEY>)"; done
        strict=1; shift 2 ;;
      *) die "preflight: unknown argument $1" ;;
    esac
  done
  [ "${HERDR_ENV:-}" = 1 ] || { echo "FAIL: HERDR_ENV is not 1; this skill needs a session inside Herdr"; fails=1; }
  for d in "${MANAGED_SESSION_DIR:-}" "$proj/.claude/skills/managed-session" \
           "$HOME/.claude/skills/managed-session" "$HOME/.agents/skills/managed-session"; do
    [ -n "$d" ] && [ -x "$d/scripts/create-session.sh" ] && [ -x "$d/scripts/stop-session.sh" ] \
      && { ms="$(cd "$d" && pwd -P)"; break; }
  done
  echo "Script paths (record them in Config):"
  for s in "$PW" "$WW" "$SELF" "$HR" "$ES" "$OV" ${ms:+"$ms/scripts/create-session.sh" "$ms/scripts/stop-session.sh"}; do
    if [ -x "$s" ]; then echo "  $(basename "$s")=$s"; else echo "FAIL: not executable: $s"; fails=1; fi
  done
  echo "Session directory: $proj  (run create-session.sh from here)"
  if ! git -C "$proj" rev-parse --show-toplevel > /dev/null 2>&1; then
    # setup needs a repository; the session directory may be the folder above it.
    local inner="" g
    for g in "$proj"/*/.git; do [ ! -e "$g" ] || { g="${g%/.git}"; inner="$inner ${g##*/}"; }; done
    if [ -n "$inner" ]; then echo "WARN: $proj is not a git repository; give setup --repo the one the work is in:$inner"
    else echo "FAIL: $proj is not a git repository, so setup would stop there. Fix (operator): name the repository's folder, or run git init"; fails=1; fi
  fi
  local power; power="$(power_source)"
  case "$power" in
    "") echo "Power: unknown" ;;
    *Battery*) echo "Power: $power (the machine sleeps when it is idle or the lid closes, and every session stops with it)" ;;
    *) echo "Power: $power" ;;
  esac
  local window; window="$(compact_window "$proj")"
  if [ -n "$window" ] && [ "$window" -gt "$MAX_COMPACT_WINDOW" ]; then
    echo "WARN: this session compacts only at $window tokens, and a supervisor reads its whole context again on every wake-up. Better: supervise from a new session, opened with (cd $(q "$proj") && ${ms:-<managed-session>}/scripts/create-session.sh --p-name $(basename "$proj")-supervisor --s-name $(basename "$proj")-supervisor --compact-window 200000)"
  fi
  # Envoy kinds are optional: without envoy-peer or a selectable kind every tier stays Claude.
  local kinds=""
  [ -x "$ES" ] && kinds="$(cd "$proj" 2>/dev/null && "$ES" kinds 2>/dev/null | awk -F'\t' '$2 == "selectable" { printf "%s%s", sep, $1; sep = " " }')"
  echo "Envoy kinds: ${kinds:-none (every worker tier must be a Claude model)}"
  # One worker session with its tools takes about 8 GB; more than 3 at once is hard to supervise.
  if cores="$(ncpu)" && gb="$(mem_gb)"; then
    cap=$((${gb%.*} / 8)); [ "$cap" -ge 1 ] || cap=1; [ "$cap" -le 3 ] || cap=3
    echo "Machine: $cores cores, $gb GB memory; recommended parallel cap: $cap"
  else
    echo "Machine: unknown; recommended parallel cap: 2"
  fi
  [ -n "$ms" ] || { echo "FAIL: managed-session skill not installed (no executable scripts/create-session.sh and stop-session.sh under \$MANAGED_SESSION_DIR, $proj/.claude/skills, ~/.claude/skills or ~/.agents/skills)"; fails=1; }
  # The program of the test command, past VAR=value prefixes, as worker sessions would run it.
  if [ -n "$test" ]; then
    # Skip `cd <dir> &&`, VAR=value, env, nice, nohup and `timeout <n>`; never expand a glob.
    local skip="" w
    set -f
    prog=""
    for w in $test; do
      if [ -n "$skip" ]; then skip=""; continue; fi
      case "$w" in
        cd|timeout|gtimeout) skip=1 ;;
        "&&"|";"|env|nice|nohup|*=*|-*) ;;
        *) prog="$w"; break ;;
      esac
    done
    set +f
    if [ -n "$prog" ] && prog="$(command -v "$prog" 2>/dev/null)" && case "$prog" in /*) true ;; *) false ;; esac; then
      progs+=("$prog")
    else
      echo "WARN: could not resolve the test command's program; check it can run under the project sandbox by hand"
    fi
  fi
  sandbox_check "$proj" ${progs[@]+"${progs[@]}"}
  case "$?" in
    0) ;;
    1) fails=1 ;;
    *) echo "WARN: sandbox check skipped: python3 failed or is missing; check the project's sandbox settings by hand" ;;
  esac
  secrets_check "$proj" "$strict" ${refs[@]+"${refs[@]}"}
  case "$?" in
    0) ;;
    1) fails=1 ;;
    *) if [ "$strict" -eq 1 ]; then echo "FAIL: secrets check failed: python3 failed or is missing"; fails=1
       else echo "WARN: secrets check skipped: python3 failed or is missing"; fi ;;
  esac
  echo "Role skills:"
  for name in $(grep -oE '`/[A-Za-z0-9_-]+`' "$map" | tr -d '`/' | awk '!seen[$0]++'); do
    if d="$(skill_dir "$proj" "$name")"; then echo "  ok $name ($d)"
    else echo "  MISSING $name: dispatch that role with the brief alone and record it in Decisions"; fi
  done
  if [ "$fails" -eq 0 ]; then echo "RESULT: PREFLIGHT PASS"; else echo "RESULT: PREFLIGHT FAIL; tell the operator and stop"; fi
  return "$fails"
}

# The machine-local run state is ignored; the Markdown records stay committable.
write_run_gitignore() {
  cat > "$DIR/.gitignore" <<'EOF'
# Written by roadmap-supervisor setup: this machine's run state, never committed.
# The Markdown records (state.md, sessions.md, briefs/, follow-ups.md, pending decisions) stay.
.check/
.pending-state/
.worker-watch/
.overnight/
ledger.path
accepted.tsv
permission-suggestions.json
grant-secrets.sh
questions/
ideas/
actions/
reports/
EOF
}

cmd_setup() {
  local repo="" main="" test="" have_test=0
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --repo) [ "$#" -ge 2 ] || die "setup: --repo needs a value"; repo="$2"; shift 2 ;;
      --main) [ "$#" -ge 2 ] || die "setup: --main needs a value"; main="$2"; shift 2 ;;
      --test) [ "$#" -ge 2 ] || die "setup: --test needs a value"; test="$2"; have_test=1; shift 2 ;;
      *) die "setup: unknown argument $1" ;;
    esac
  done
  [ -n "$repo" ] && [ -n "$main" ] || die "usage: setup <dir> --repo <path> --main <branch> [--test '<command>']"
  repo="$(cd "$repo" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null)" || die "setup: not a git repository: $repo"
  repo="$(cd "$repo" && pwd -P)"
  git -C "$repo" rev-parse --verify -q "$main^{commit}" > /dev/null || die "setup: branch $main not found in $repo"
  case "$test" in *$'\n'*) die "setup: the test command must be one line" ;; esac
  # A reference here would be saved in conf and printed by resume; the secret env goes before
  # the wrapper (`<VAR>=<reference> supervisor-check.sh accept ...`), never into the command.
  case "$test" in *'{secret:'*) die "setup: the test command must not hold a secret reference; put the secret env before the command that runs it (Config \"Test env\", references/operator-gate.md \"Secrets\")" ;; esac
  mkdir -p "$CHECK"
  [ -f "$DIR/.gitignore" ] || write_run_gitignore
  if [ "$have_test" -eq 0 ] && [ -f "$CHECK/conf" ]; then test="$(sed -n 's/^test=//p' "$CHECK/conf")"; fi
  printf 'repo=%s\nmain=%s\ntest=%s\n' "$repo" "$main" "$test" > "$CHECK/conf"
  [ -f "$CHECK/status-baseline" ] || git -C "$repo" status --porcelain > "$CHECK/status-baseline"
  [ -f "$CHECK/verified-head" ] || git -C "$repo" rev-parse "$main" > "$CHECK/verified-head"
  echo "supervisor-check: setup done"
  echo "  repository: $repo"
  echo "  main: $main at $(git -C "$repo" rev-parse --short "$(cat "$CHECK/verified-head")") (verified head)"
  echo "  test command: ${test:-none; accept will skip the tests until you run setup again with --test}"
  echo "  baseline: $(grep -c . "$CHECK/status-baseline" || true) path(s) already modified or untracked"
}

cmd_resume() {
  local full=0 body rc=0 fp="" last="" pr=""
  case "${1:-}" in "") ;; --full) full=1 ;; *) die "resume: unknown argument $1" ;; esac
  body="$(mktemp "${TMPDIR:-/tmp}/supervisor-resume.XXXXXX")" || die "resume: no temporary file"
  # A die inside resume_body ends the script: what it printed so far must still come out. The
  # trap then still has resume_body's output, the file itself, so it writes to a copy of stdout.
  exec 3>&1; RS_BODY="$body"; trap 'cat "$RS_BODY" >&3; rm -f "$RS_BODY"' EXIT
  # Not a subshell: resume_body leaves what the short form needs in the RS_* variables.
  RS_NOW="$(date +%s)" RS_URGENT=0 RS_RUNNING=0 RS_PAUSED=0 RS_FACTS="" RS_LOAD="" RS_CLOCK="" RS_WATCHER="" RS_MERGE=0
  resume_body > "$body" 2>&1 || rc=$?
  if [ -d "$CHECK" ]; then
    fp="$({ printf '%s\n' "$RS_FACTS"; for f in "$DIR/sessions.md" "$DIR/operator-actions.md" "$DIR/accepted.tsv" "$(cat "$DIR/ledger.path" 2>/dev/null)"; do
      echo "== $f"; [ -z "$f" ] || cat "$f" 2>/dev/null; done; } | shasum -a 256 | awk '{ print $1 }')"
    last="$(cat "$CHECK/fingerprint" 2>/dev/null)"
    printf '%s\n' "$fp" > "$CHECK/fingerprint"
  fi
  # Work that waits for nobody (no session runs, the loop is not paused) must not be hidden.
  if [ "$full" -eq 0 ] && [ "$rc" -eq 0 ] && [ "$RS_URGENT" -eq 0 ] && [ -n "$fp" ] && [ "$fp" = "$last" ] \
    && { [ "$RS_RUNNING" -gt 0 ] || [ "$RS_PAUSED" -eq 1 ]; }; then
    echo "NO CHANGE since the last resume${RS_LAST:+ ($RS_LAST)}"
    echo "$RS_LOAD"
    echo "$RS_RUNNING session(s) running; worker watcher: $RS_WATCHER"
    echo "$RS_CLOCK"
    [ "$RS_MERGE" -eq 0 ] || pr=" An item waits for the operator to merge its pull request: look with gh pr view (\"A pull request the operator merges\")."
    if [ "$RS_PAUSED" -eq 1 ]; then echo "Next: handle the message or watcher exit that woke you, if any.$pr Otherwise the loop is paused: schedule no wake-up and end the turn."
    else echo "Next: handle the message or watcher exit that woke you, if any.$pr Otherwise read no pane, send nothing, schedule the next wake-up in 3600 s (about $(at $((RS_NOW + 3600)) "$RS_TZ" | cut -d' ' -f2)) with noop: true, and end the turn."; fi
    "$PW" line "$DIR" 2>/dev/null | head -n 1
  else
    cat "$body"
  fi
  trap - EXIT; exec 3>&-
  rm -f "$body"
  return "$rc"
}

# resume_body: the full output. add_do is work that something new made necessary; add_step is
# the part of the list that is the same on every wake-up. fact adds to the fingerprint.
resume_body() {
  local n=0 do_lines=() line pane panes="" head verified count load cores free swap boot high=0 config="" facts=""
  add_step() { n=$((n + 1)); do_lines+=("  $n. $1"); }
  add_do() { RS_URGENT=1; add_step "$1"; }
  fact() { RS_FACTS="$RS_FACTS$1"$'\n'; }

  echo "supervisor-check: resume $DIR"
  # The timezone is written in Config ("timezone: Asia/Saigon"); without one, the machine's.
  [ ! -f "$DIR/state.md" ] || config="$(awk '/^## / { on = ($0 ~ /^## Config/) } on' "$DIR/state.md")"
  RS_TZ="$(printf '%s\n' "$config" | grep -i 'timezone' | sed 's/.*[Tt][Ii][Mm][Ee][Zz][Oo][Nn][Ee]//' | grep -oE '[A-Z][A-Za-z_]+/[A-Z][A-Za-z_/+-]+' | head -n 1)"
  [ -z "$RS_TZ" ] || [ ! -d /usr/share/zoneinfo ] || [ -e "/usr/share/zoneinfo/$RS_TZ" ] || RS_TZ=""
  RS_CLOCK="now: $(at "$RS_NOW" "$RS_TZ")${RS_TZ:+ ($RS_TZ)}; copy this time into state.md and sessions.md, never guess one"
  echo "$RS_CLOCK"
  if [ -f "$CHECK/conf" ]; then
    load_conf
    head="$(git -C "$REPO" rev-parse "$MAIN")"
    verified="$(cat "$CHECK/verified-head" 2>/dev/null || echo "$head")"
    count="$(git -C "$REPO" rev-list --first-parent --count "$verified..$head" 2>/dev/null || echo '?')"
    echo "main: $MAIN at $(git -C "$REPO" rev-parse --short "$head"), verified up to $(git -C "$REPO" rev-parse --short "$verified" 2>/dev/null || echo '?'), $count commit(s) not checked yet"
    fact "main $head $verified"
    [ "$count" = 0 ] || git -C "$REPO" log --first-parent --format='  %h %s' "$verified..$head" 2>/dev/null | head -n 20
    echo "test command: ${TESTCMD:-none, so accept skips the tests. Once state.md has one, run setup again with --test}"
  else
    echo "main: unknown (no $CHECK/conf)"
    add_do "Run: $(q "$SELF") setup $(q "$DIR") --repo <path> --main <branch> [--test '<command>']"
  fi

  # A value that cannot be read prints as "?" and never counts as high.
  load="$(loadavg)" || load=""; cores="$(ncpu)" || cores=""; free="$(memfree_pct)" || free=""; swap="$(swap_used_pct)" || swap=""
  if [ -n "$load" ] && [ -n "$cores" ] && awk -v l="$load" -v c="$cores" -v k="$HIGH_LOAD_PER_CORE" 'BEGIN { exit !(l > c * k) }'; then high=1; fi
  if [ -n "$free" ] && awk -v f="$free" -v m="$LOW_MEMFREE_PCT" 'BEGIN { exit !(f < m) }'; then high=1; fi
  if [ -n "$swap" ] && [ -n "$free" ] && awk -v s="$swap" -v m="$HIGH_SWAP_USED_PCT" -v f="$free" -v l="$SWAP_LOW_MEMFREE_PCT" \
    'BEGIN { exit !(s > m && f < l) }'; then high=1; fi
  fact "high $high"
  line="load: ${load:-?} on ${cores:-?} cores, memory free ${free:-?}%, swap used ${swap:-?}%"
  if [ "$high" -eq 1 ]; then
    echo "$line (HIGH)"
    add_do "The machine is overloaded: open no new session this turn, and send no \`continue\` and no test command to any session. If the previous wake-up was also HIGH, tell the operator which sessions are running tests."
  else
    echo "$line"
  fi
  RS_LOAD="$line"
  # A restart since the last resume: a resumed worker re-runs the command it was running.
  if boot="$(boot_time)" && [ -d "$CHECK" ]; then
    # Boot times read a little apart (Linux btime, a clock step) are the same boot.
    if [ -f "$CHECK/boot-time" ] && num "$(cat "$CHECK/boot-time")" > /dev/null && ! awk -v a="$(cat "$CHECK/boot-time")" -v b="$boot" 'BEGIN { d = a - b; exit !(d <= 60 && d >= -60) }'; then
      echo "machine: restarted since the last resume"
      add_do "The machine restarted since the last wake-up. Before telling any session to continue, check this load line is not HIGH, and tell each worker not to re-run the test or heavy command it was running until you confirm it is safe."
    fi
    printf '%s\n' "$boot" > "$CHECK/boot-time"
  fi

  # Only when the operator turned it on; resume never starts it.
  local night
  if [ -d "$DIR/.overnight" ] && night="$("$OV" status "$DIR" 2>/dev/null)" && [ "$night" != off ]; then
    night="$(printf '%s\n' "$night" | sed -E 's/^on until (.*) \(.*/\1/')"
    echo "overnight: until $night"; fact "overnight $night"
    case "$(power_source)" in *Battery*)
      echo "WARN: overnight mode is on but the machine runs on battery: a closed lid or an empty battery stops every session. Tell the operator."; fact "battery" ;;
    esac
  fi

  # What the worker watcher sees now, and the sleep since the last resume.
  local events cut="" woke slept prev
  events="$("$WW" check "$DIR" 2>/dev/null)" || events=""
  prev="$(num "$(cat "$CHECK/last-resume" 2>/dev/null)")" || prev=""
  RS_LAST="${prev:+$(at "$prev" "$RS_TZ")}"
  if [ -d "$CHECK" ]; then
    if [ -n "$prev" ] && woke="$(wake_time)" && [ "${woke%.*}" -gt "${prev%.*}" ]; then
      slept="$(sleep_time)" || slept=""
      echo "machine: slept since the last resume, awake again at $(at "$woke" "$RS_TZ")${slept:+ after $(( (woke - slept) / 60 )) min}"
      cut="$(printf '%s\n' "$events" | awk '$2 == "api-cut" { printf "%s%s (%s)", s, $3, $4; s = ", " }')"
      if [ -n "$cut" ]; then add_do "The machine slept and cut the turn of: $cut. Unless the load line above is HIGH or the machine restarted, send each one \`continue\` once with herdr agent prompt."
      else add_do "The machine slept; no session's turn was cut. A session may still wait on a download or a connection that died: look at each one that stays idle."; fi
    fi
    printf '%s\n' "$RS_NOW" > "$CHECK/last-resume"
  fi

  facts="$(session_facts 2>/dev/null)" || true
  fact "$(printf '%s\n' "$facts" | cut -f1-4)"

  if [ -f "$DIR/state.md" ]; then
    # Only the Config part counts: Items and Decisions may mention "loop:" or "TBD" in prose.
    [ -n "$config" ] || { echo "state.md: no \"## Config\" heading; reading the whole file"; config="$(cat "$DIR/state.md")"; }
    line="$(printf '%s\n' "$config" | tr '[:upper:]' '[:lower:]' | grep -oE 'loop( state)?: *(running|paused)' | tail -n 1 | sed -E 's/^loop( state)?: */loop: /')"
    echo "${line:-loop: not recorded in state.md Config}"
    if grep -q 'TBD' <<< "$config"; then
      echo "state.md Config: has TBD value(s)"
      add_do "Settle the TBD values: step 7 (Secrets check) and steps 15 to 20 of references/start.md. Open no session before that."
    fi
    # Runs started before preflight printed a session directory have none in Config.
    if ! grep -qi 'session dir' <<< "$config"; then
      echo "state.md Config: no session dir"
      add_do "Config has no session dir: run $(q "$SELF") preflight <project path> and write its Session directory into Config before you open a session."
    fi
    # Runs started before heavy-run.sh existed have no path for it in Config.
    if ! grep -q 'heavy-run\.sh' <<< "$config"; then
      echo "state.md Config: no heavy-run.sh path"
      add_do "Config has no heavy-run.sh path: run $(q "$SELF") preflight <project path> and write its heavy-run.sh path and Machine line into Config; every brief runs the full test suite through it."
    fi
    [ "$line" != "loop: paused" ] || RS_PAUSED=1
    if awk '/^## / { on = ($0 ~ /^## Items/) } on && /waiting on operator merge/ { f = 1 } END { exit !f }' "$DIR/state.md"; then
      RS_MERGE=1
      add_step "An item waits for the operator to merge its pull request: look with gh pr view and follow \"A pull request the operator merges\" in the reference."
    fi
    # Workers address messages to the name in their brief; a reopened session may have another.
    local named me mode other
    me="$(printf '%s\n' "$facts" | awk -F'\t' '$1 == "self" { print $2 }')"; mode="$(printf '%s\n' "$facts" | awk -F'\t' '$1 == "self" { print $3 }')"
    named="$(printf '%s\n' "$config" | grep -iE "this session('s name)?: " | head -n 1 | sed -E 's/^[^:]*: *//; s/[(;,].*$//; s/ +(—|–|-) .*$//; s/[`*]//g; s/ +$//')"
    if [ -n "$named" ] && [ -n "$me" ] && [ "$me" != "-" ] && [ "$named" != "$me" ]; then
      echo "this session: $me (Config says $named)"
      add_do "This session is now named \"$me\", but Config says \"$named\": write the new name into Config. A worker whose brief asks for a SendMessage cannot reach you: tell it, with herdr agent prompt, to write its report to $DIR/reports/<its name>.txt."
    fi
    other="$(printf '%s\n' "$facts" | awk -F'\t' -v m="$mode" '$1 == "worker" && $4 != "-" && $4 != m { printf "%s%s (%s)", s, $2, $4; s = ", " }')"
    [ -z "$other" ] || [ "${mode:--}" = "-" ] || echo "WARN: this session runs in permission mode $mode, but $other: messages between them may be held back. Use report files and herdr agent prompt, not SendMessage."
  else
    echo "state.md: MISSING"
    add_do "No state.md: see the end of the Resume section in SKILL.md."
  fi

  echo "sessions.md rows still running:"
  local rows="" have_panes=0
  # A row is running when one of its cells starts with "running" (the status column).
  [ -f "$DIR/sessions.md" ] && rows="$(awk -F'|' '{ for (i = 1; i <= NF; i++) { c = $i; gsub(/^[ \t]+|[ \t]+$/, "", c); if (c ~ /^running/) { print; next } } }' "$DIR/sessions.md")"
  # An operator-led session is not the supervisor's work, so it does not count as running.
  RS_RUNNING="$(grep -v 'operator-led' <<< "$rows" | grep -c .)"
  if [ -n "$rows" ]; then
    if command -v herdr > /dev/null 2>&1 && panes="$(herdr pane list 2>/dev/null)" && [ -n "$panes" ]; then have_panes=1; fi
    [ "$have_panes" -eq 1 ] || echo "  (herdr pane list is unavailable: check each pane yourself with herdr agent get <pane>)"
    while IFS= read -r line; do
      echo "  $line"
      [ "$have_panes" -eq 1 ] || continue
      pane="$(printf '%s\n' "$line" | grep -oE '[A-Za-z0-9]+:p[A-Za-z0-9]+' | head -n 1)"
      [ -n "$pane" ] || continue
      if grep -qwF -- "$pane" <<< "$panes"; then echo "    pane $pane: open"
      else
        echo "    pane $pane: NOT in herdr pane list"
        add_do "Check pane $pane with herdr agent get. If it is gone, follow \"Gone, or cannot continue\" in the reference."
      fi
    done <<< "$rows"
    # An envoy row (its cells name a .envoy/runs/ folder) reports only through a background waiter.
    local run sname estate
    while IFS= read -r line; do
      run="$(printf '%s\n' "$line" | grep -oE '[^][ |`()=]*\.envoy/runs/[^][ |`()=]+' | head -n 1)"
      [ -n "$run" ] || continue
      run="${run%/}"
      pgrep -f "envoy-session.sh wait $run" > /dev/null 2>&1 && continue
      sname="$(printf '%s\n' "$line" | awk -F'|' '{ c = $2; gsub(/^[ \t]+|[ \t]+$/, "", c); print c }')"
      # A turn still outstanding needs a waiter; a blocked pane waits on the operator (a waiter
      # would exit 4 at once). A turn that ended needs a waiter too until its report is copied to
      # <dir>/reports/<name>.txt after the last line sent (<run>/line-sent): the waiter then exits
      # at once with how the turn ended. With no line-sent, only the READY test prompt ever went out.
      estate="norun"
      [ -f "$run/run.json" ] && estate="$(jq -r '.envoy | if .last_status == "blocked" then "blocked"
          elif .prompted_at != null and .settled_at == null then "outstanding" else "ended" end' "$run/run.json" 2>/dev/null || echo unread)"
      if [ "$estate" = ended ]; then
        if [ ! -e "$run/line-sent" ]; then estate=nobrief
        elif [ ! "$DIR/reports/$sname.txt" -nt "$run/line-sent" ]; then estate=unhandled
        fi
      fi
      case "$estate" in
        # run.json says blocked until the next prompt-wait call, also after the operator fixed the pane.
        blocked) add_do "Session $sname is an envoy last seen at a sign-in, trust or approval screen: if its A<n> is still open, leave it; once the operator has confirmed it, start $(q "$ES") wait $(q "$run") with run_in_background." ;;
        ended) echo "    envoy $sname: no turn outstanding; its last report is copied to $DIR/reports/$sname.txt" ;;
        nobrief) add_do "Session $sname is an envoy that answered the READY test but was never sent its brief: write the brief and dispatch it as \"Dispatch\" in references/envoy-workers.md says." ;;
        unhandled) add_do "Envoy $sname ended its turn and its report is not in reports/ yet: if this wake-up is its waiter exiting, handle that exit as references/envoy-workers.md says; otherwise start $(q "$ES") wait $(q "$run") with run_in_background (it exits at once with how the turn ended)." ;;
        outstanding) add_do "Start $(q "$ES") wait $(q "$run") with run_in_background: session $sname is an envoy and has no waiter." ;;
        *) add_do "Session $sname names the envoy run $run, which has no readable run.json: follow \"Gone, or cannot continue\" in the reference." ;;
      esac
    done <<< "$rows"
  else
    echo "  none"
  fi

  # Only Claude rows need the worker watcher; an envoy has its own waiter.
  RS_WATCHER="$("$WW" status "$DIR" 2>/dev/null)"
  if printf '%s\n' "$rows" | grep -v '\.envoy/runs/' | grep . > /dev/null; then
    echo "worker watcher: ${RS_WATCHER:-unknown}"
    printf '%s\n' "$events" | sed 's/^/  /'
    case "$events" in "worker-watch: nothing to report"*) ;; *) RS_URGENT=1 ;; esac
    case "$RS_WATCHER" in on*) ;; *) add_do "Handle the worker events above, then start with run_in_background: $(q "$WW") watch $(q "$DIR")" ;; esac
  fi
  line="$("$HR" --holder 2>/dev/null)"
  local heldfor; heldfor="$(printf '%s\n' "$line" | sed -nE 's/.*; held ([0-9]+)s, [0-9]+ waiting$/\1/p')"
  if [ -n "$heldfor" ] && [ "$heldfor" -gt "$LOCK_LONG_SECONDS" ]; then
    RS_URGENT=1; echo "WARN: the heavy-run lock has been held for $((heldfor / 60)) minutes: $line"
  fi

  local ledger="" lp_ok=1 out
  [ -f "$DIR/ledger.path" ] && ledger="$(cat "$DIR/ledger.path")"
  case "$ledger" in ""|*pending-decisions.final.md) lp_ok=0 ;; esac
  if [ "$lp_ok" -eq 0 ]; then
    echo "ledger: not live"
    add_do "Run: $(q "$PW") init $(q "$DIR") --session <this session's name>, then record any answer it names."
  else
    echo "open items:"
    out="$("$PW" list "$DIR" 2>&1)" || true
    if [ -n "$out" ]; then printf '%s\n' "$out" | sed 's/^/  /'; else echo "  none"; fi
    out="$("$PW" answers "$DIR" 2>/dev/null)" || true
    if [ -n "$out" ]; then
      echo "answers waiting in the file:"; printf '%s\n' "$out" | sed 's/^/  /'
      add_do "Record each answer above: $(q "$PW") record $(q "$DIR") D<n> file, then $(q "$PW") synced $(q "$DIR")."
    fi
    local pid=""
    [ -f "$DIR/.pending-state/pid" ] && pid="$(cat "$DIR/.pending-state/pid")"
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then echo "watcher: running (pid $pid)"
    else
      echo "watcher: OFF"
      add_do "After recording any answer above, run $(q "$PW") synced $(q "$DIR"), then start with run_in_background: $(q "$PW") watch $(q "$DIR")"
    fi
  fi

  echo "accepted items (done only when listed here):"
  if [ -s "$DIR/accepted.tsv" ]; then sed 's/^/  /' "$DIR/accepted.tsv"; else echo "  none"; fi

  echo "operator actions still open (in $DIR/operator-actions.md):"
  out="$("$PW" action-list "$DIR" 2>&1)" || true
  if [ -n "$out" ]; then printf '%s\n' "$out" | sed 's/^/  /'; else echo "  none"; fi

  if [ -f "$DIR/state.md" ] && [ "$(wc -c < "$DIR/state.md")" -gt "$MAX_STATE_BYTES" ]; then
    line="$(cmd_archive_decisions --dry-run 2>/dev/null)"
    # Only when there is something to move: a long file with nothing old in it is not a task.
    case "$line" in *": 0 decision"*|"") ;; *"can be archived"*)
      add_do "state.md is $(( $(wc -c < "$DIR/state.md") / 1024 )) KB, read again after every compaction (${line#*: }). Run: $(q "$SELF") archive-decisions $(q "$DIR")" ;; esac
  fi
  add_step "Run ListAgents: a session listed there but not in sessions.md is not yours."
  if [ "$RS_PAUSED" -eq 1 ]; then
    add_step "The loop is paused: if no new answer unblocks an item, schedule no wake-up and end the turn."
  fi
  add_step "Continue with \"On each wake-up or message\" in references/monitoring-loop.md (read it first if its text is not in this conversation)."
  echo "DO now, in order:"
  printf '%s\n' "${do_lines[@]}"
  if [ -f "$HERE/resume-rules.txt" ]; then
    echo "Rules that were broken before:"
    sed -e '/^[[:space:]]*$/d' -e 's/^/  - /' "$HERE/resume-rules.txt"
  fi
}

full() { git -C "$REPO" rev-parse --verify -q "$1^{commit}" 2>/dev/null; }
is_merge() { [ "$(git -C "$REPO" rev-list --parents -n 1 "$1" | wc -w | tr -d ' ')" -ge 3 ]; }
# files_of <commit>, added_by <commit>: what it changed, for a merge against its first parent.
files_of() {
  if is_merge "$1"; then git -C "$REPO" -c core.quotepath=off diff --no-renames --name-only "$1^1" "$1"
  else git -C "$REPO" -c core.quotepath=off show --no-renames --name-only --format= "$1"; fi
}
added_by() {
  if is_merge "$1"; then git -C "$REPO" diff --no-renames -U0 "$1^1" "$1"
  else git -C "$REPO" show --no-renames -U0 --format= "$1"; fi
}

# judge_hits <hits> [<file>:<line>]...: prints a skip line for each hit named or already judged
# fake by the scan, calls bad for the others, and returns 1 when there was one.
judge_hits() {
  local hits="$1" hit where bad=0; shift
  while IFS= read -r hit; do
    [ -n "$hit" ] || continue
    case "$hit" in $'\t'"skip "*) echo "skip  ${hit#?skip }"; continue ;; esac
    where="${hit%: *}"
    if [ "$#" -gt 0 ] && printf '%s\n' "$@" | grep -qxF -- "$where"; then
      echo "skip  possible secret at $where (--secret-ok)"; continue
    fi
    bad=1
    bad "possible secret ($( printf '%s' "$hit" | sed 's/.*: //')) at $where; the value is not shown. Do not print it. If it may be real, it goes to the operator (rotate it, and whether to remove it from history). Only a clear false positive: run it again with --secret-ok $where"
  done < <(printf '%s\n' "$hits" | sort -u)
  return "$bad"
}

# test_counts: test output on stdin -> "<passed> <total>", summed over every summary line of
# jest, vitest, pytest, cargo and `go test -v`; nothing when there is none.
test_counts() {
  LC_ALL=C sed -e $'s/\x1b\\[[0-9;]*[A-Za-z]//g' -e 's/\r$//' | LC_ALL=C awk '
    # n(word): the number before "<word>" in this line, 0 without one.
    function n(word,   s) { if (!match($0, "[0-9]+ " word)) return 0; s = substr($0, RSTART, RLENGTH); return s + 0 }
    /(^|[ \t])Tests:?[ \t]+[0-9]+ (passed|failed|skipped|todo)/ || /^=*[ ]*[0-9]+ (passed|failed|error).* in [0-9.]+s/ {
      p += n("passed"); f += n("failed") + ($0 ~ /Tests/ ? 0 : n("error")); seen = 1; next }
    /test result: (ok|FAILED)\. [0-9]+ passed; [0-9]+ failed/ { p += n("passed"); f += n("failed"); seen = 1; next }
    /^--- PASS: / { p++; seen = 1 }
    /^--- FAIL: / { f++; seen = 1 }
    END { if (seen) print p + 0, p + f }'
}

# reusable_run: the start time of a passed run that says the same as running the tests on main now.
reusable_run() {
  local hash tree
  hash="$(printf '%s' "$TESTCMD" | { shasum -a 256 2>/dev/null || sha256sum; } | awk '{ print $1 }')"
  tree="$(git -C "$REPO" rev-parse "$MAIN^{tree}")"
  # The last matching run decides: a later failure on the same content cancels an earlier pass.
  awk -F'\t' -v h="$hash" -v t="$tree" -v min="$(( $(date +%s) - REUSE_SECONDS ))" \
    '$5 == t && $6 == h { at = ($3 == 0 && $1 >= min) ? $1 : "" } END { if (at == "") exit 1; print at }' \
    "$(dirname "${HEAVY_RUN_LOCK:-${XDG_STATE_HOME:-$HOME/.local/state}/roadmap-supervisor/heavy-run.lock}")/runs.tsv" 2>/dev/null
}

# brief_scope <file>: what a brief says about paths, one per line. "+<path>": the first sentence
# after "Write scope:", up to a word such as not or except. "-<path>": the first sentence after
# "Do not touch", there or in a bullet of its own. "?<path>": named in any other way in those
# places; the script does not guess whether it is allowed. An unusual wording inside the first
# sentence ("src/a/ and src/b/, the second for M2") still reads as allowed: use "Do not touch:". A name without a slash or an
# extension counts only in backticks: other words are prose.
brief_scope() {
  python3 -I - "$1" "$REPO" <<'PY'
import re, sys
lines = open(sys.argv[1], encoding="utf-8", errors="replace").read().splitlines()
repo = sys.argv[2] + "/"
# "Never change the API in src/api" is about behaviour: other verbs count only right before a path or a colon.
LABEL = re.compile(r"(?<!\w)(?:(?:do not|don['’]t|never) (?:touch\b|(?:edit|modify|change|write)(?: to)?(?=[*\s]*:|\s*`|\s+[\w.-]*/))|(?:không|đừng) (?:đụng|chạm|sửa)(?: vào| tới)?(?!\w)|(?:forbidden|off limits)(?=[*\s]*:))\W*?:?", re.I)
CLOSED = re.compile(r"off[ -]limits|read[ -]only|belongs? to|chỉ đọc", re.I)
TURN = re.compile(r"(?<!\w)(?:not|no|don['’]t|never|except|excluding|without|nor|avoid|nothing|outside|leave|keep|off(?![ -]limits)|other than|không|trừ|ngoài|cấm|đừng|tránh)(?!\w)", re.I)

def block(i, start):
    """The text from there to the end of its bullet; deeper bullets belong to it."""
    indent = len(lines[i]) - len(lines[i].lstrip())
    out = [lines[i][start:]]
    for l in lines[i + 1:]:
        if not l.strip() or l.startswith("#") or (re.match(r"\s*[-*] ", l) and len(l) - len(l.lstrip()) <= indent): break
        out.append(re.sub(r"^\s*[-*] ", ", ", l))
    return " ".join(out), i + len(out)

def paths(text):
    text = re.sub(r"`([^`/ ]*)`", r" ./\1 ", text)
    for w in re.split(r"[\s,;()`\"]+", text):
        w = re.sub(r"[.:]*$", "", w)
        if w.startswith(repo): w = w[len(repo):]
        if not re.search(r"/|\*|\.[A-Za-z0-9]+$", w) or w in ("e.g", "i.e"): continue
        if w.startswith("./"): w = w[2:]
        if not re.fullmatch(r"/.*|[*./:]*", w) and not re.search(r"\.\.|<|>", w): yield w

found = {"+": set(), "-": set(), "?": set()}
def read(text, sign):
    first, _, rest = (re.split(r"(?<!e\.g)(?<!i\.e)(?<!etc)(\.)(?=[*\s]|$)", text, maxsplit=1) + ["", ""])[:3]
    turn = TURN.search(first)
    if turn: first, rest = first[:turn.start()], first[turn.end():] + " " + rest
    for clause in re.split(r"[,;()]|\bbut\b|\bnhưng\b", first) if sign == "+" else [first]:
        found["?" if sign == "+" and CLOSED.search(clause) else sign].update(paths(clause))
    found["?"].update(paths(rest))

i, seen = 0, False
while i < len(lines):
    scope = None if seen else re.search(r"Write scope:", lines[i])
    label = re.match(r"[\s>*-]*" + LABEL.pattern, lines[i], re.I)
    if scope:
        seen = True
        text, i = block(i, scope.end())
        first, *denied = LABEL.split(text)
        read(first, "+")
        for part in denied: read(part, "-")
    elif label:
        text, i = block(i, label.end())
        read(text, "-")
    else: i += 1
found["?"] -= found["+"] | found["-"]
for sign, names in found.items():
    for n in sorted(names): print(sign + n)
PY
}

# longest <path> <pattern>...: the length of the longest pattern that matches, 0 without one.
longest() {
  local f="$1" p n=0; shift
  for p in "$@"; do if [ "${#p}" -gt "$n" ] && matches "$f" "$p"; then n="${#p}"; fi; done
  echo "$n"
}

cmd_baseline() {
  local path="" reason="" line found=0 p
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --add) path="${2:-}"; shift 2 || die "baseline: --add needs a value" ;;
      --reason) reason="${2:-}"; shift 2 || die "baseline: --reason needs a value" ;;
      *) die "baseline: unknown argument $1" ;;
    esac
  done
  [ -n "$path" ] && [ -n "$reason" ] || die "usage: baseline <dir> --add '<path>' --reason '<why>'"
  case "$reason" in *$'\n'*) die "baseline: the reason must be one line" ;; esac
  load_conf
  while IFS= read -r line; do
    p="${line:3}"; p="${p##* -> }"; p="${p%\"}"; p="${p#\"}"
    matches "${p%/}" "$path" || continue
    found=1
    grep -qxF -- "$line" "$CHECK/status-baseline" 2>/dev/null || printf '%s\n' "$line" >> "$CHECK/status-baseline"
    printf '%s\t%s\t%s\n' "$(date '+%Y-%m-%d %H:%M')" "$line" "$reason" >> "$CHECK/baseline-log"
    echo "baseline: $line"
  done < <(git -C "$REPO" status --porcelain)
  [ "$found" -eq 1 ] || die "baseline: git status shows no modified or untracked path that matches $path"
}

cmd_adopt() {
  [ "$#" -ge 1 ] || die "usage: adopt <dir> <sha> --by supervisor|operator --reason '<why>'"
  local sha="$1" by="" reason="" secret_ok=() fsha head verified f c d fails=0; shift
  while [ "$#" -gt 0 ]; do
    [ "$#" -ge 2 ] || die "adopt: $1 needs a value"
    case "$1" in
      --by) by="$2" ;;
      --reason) reason="$2" ;;
      --secret-ok) secret_ok+=("$2") ;;
      *) die "adopt: unknown argument $1" ;;
    esac
    shift 2
  done
  case "$by" in supervisor|operator) ;; *) die "adopt: --by supervisor or --by operator" ;; esac
  case "$reason" in ""|*$'\n'*|*$'\t'*) die "adopt: --reason needs one line" ;; esac
  load_conf
  bad() { fails=1; echo "FAIL  $1"; }
  fsha="$(full "$sha")" || die "adopt: commit $sha does not exist in $REPO"
  head="$(git -C "$REPO" rev-parse "$MAIN")"; verified="$(cat "$CHECK/verified-head")"
  git -C "$REPO" rev-list --first-parent "$verified..$head" | grep -x "$fsha" > /dev/null \
    || die "adopt: $sha is not one of the commits on $MAIN after the verified head"
  if [ "$by" = supervisor ]; then
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      case "$f" in
        CLAUDE.md|AGENTS.md|*/CLAUDE.md|*/AGENTS.md) ;;
        docs/*.md|docs/*.mdx|docs/*.txt|docs/*.svg|docs/*.png|plans/*.md|plans/*.txt) continue ;;
        */*) ;; *.md) continue ;;
      esac
      [ -n "$REL" ] && matches "$f" "$REL" && continue
      bad "$f is neither in the supervisor folder nor documentation: a worker's commit goes through accept, the operator's needs --by operator"
    done < <(files_of "$fsha")
  elif ! grep -qE 'operator said: *("[^"]+"|“[^”]+”)' <<< "$reason"; then
    d="$(printf '%s' "$reason" | grep -oE '(^|[^A-Za-z0-9])D[0-9]+' | grep -oE 'D[0-9]+' | head -n 1)"
    if [ -z "$d" ]; then bad "--by operator needs the answered D<n>, or operator said: \"<their words>\", in --reason"
    elif [ -z "$(grep -hE "^## $d · .* · ANSWERED · " "$DIR"/pending-decisions*.md "$(head -n 1 "$DIR/ledger.path" 2>/dev/null)" 2>/dev/null)" ]; then
      bad "$d is not an answered decision of this supervisor"
    fi
  fi
  judge_hits "$(added_by "$fsha" | "$SCAN" --diff 2>&1)" ${secret_ok[@]+"${secret_ok[@]}"}
  [ "$fails" -eq 0 ] || { echo "RESULT: NOT ADOPTED. Nothing was recorded."; exit 1; }
  grep -qx "$fsha" "$CHECK/accounted" 2>/dev/null || echo "$fsha" >> "$CHECK/accounted"
  printf '%s\t%s\t%s\t%s\n' "$(date '+%Y-%m-%d %H:%M')" "$(git -C "$REPO" rev-parse --short "$fsha")" "$by" "$reason" >> "$CHECK/adopted.tsv"
  # The verified head moves over every commit that is now accounted for.
  while IFS= read -r c; do
    grep -qx "$c" "$CHECK/accounted" || break
    echo "$c" > "$CHECK/verified-head"
  done < <(git -C "$REPO" rev-list --first-parent --reverse "$verified..$head")
  echo "supervisor-check: adopted $(git -C "$REPO" log -1 --format='%h %s' "$fsha") (by $by); verified head is $(git -C "$REPO" rev-parse --short "$(cat "$CHECK/verified-head")")"
}

cmd_accept() {
  [ "$#" -ge 2 ] || die "usage: accept <dir> <item> <sha> [options]"
  local item="$1" sha="$2"; shift 2
  local merge=0 notests=0 fresh=0 brief="" report="" also=() running=() scope=() dirty=() secret_ok=() fails=() f c
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --merge) merge=1; shift ;;
      --no-tests) notests=1; shift ;;
      --fresh-tests) fresh=1; shift ;;
      --brief) brief="${2:-}"; shift 2 ;;
      --also) also+=("${2:-}"); shift 2 ;;
      --running) running+=("${2:-}"); shift 2 ;;
      --scope) scope+=("${2:-}"); shift 2 ;;
      --allow-dirty) dirty+=("${2:-}"); shift 2 ;;
      --report) report="${2:-}"; shift 2 ;;
      --secret-ok) secret_ok+=("${2:-}"); shift 2 ;;
      *) die "accept: unknown argument $1" ;;
    esac
  done
  case "$item" in *$'\t'*|*/*|"") die "accept: bad item name" ;; esac
  load_conf
  [ -z "$report" ] || [ -f "$report" ] || die "accept: no such report file: $report"
  bad() { fails+=("$1"); echo "FAIL  $1"; }
  good() { echo "ok    $1"; }
  if [ -n "$brief" ]; then
    # Only a brief in the supervisor folder counts: workers cannot write there.
    case "$(cd "$(dirname "$brief")" 2>/dev/null && pwd -P)/" in "$DIR"/*) ;; *) die "accept: --brief must be a file in $DIR" ;; esac
    [ -f "$brief" ] || die "accept: no such brief: $brief"
  fi

  echo "supervisor-check: accept $item at $sha"
  local head verified fsha
  head="$(git -C "$REPO" rev-parse "$MAIN")"
  verified="$(cat "$CHECK/verified-head" 2>/dev/null || true)"
  fsha="$(full "$sha")" || { bad "commit $sha does not exist in $REPO"; fsha=""; }

  # 1. On main, and a --no-ff merge when the report says "merged".
  local mine=() x fx
  if [ -n "$fsha" ]; then
    mine+=("$fsha")
    if git -C "$REPO" merge-base --is-ancestor "$fsha" "$head"; then good "$sha is on $MAIN"
    else bad "$sha is not on $MAIN"; fi
    if [ "$merge" -eq 1 ]; then
      if [ "$(git -C "$REPO" rev-list --parents -n 1 "$fsha" | wc -w | tr -d ' ')" -eq 3 ]; then good "$sha is a --no-ff merge"
      else bad "$sha is not a merge commit with two parents"; fi
    fi
  fi
  for x in ${also[@]+"${also[@]}"}; do
    if fx="$(full "$x")"; then
      mine+=("$fx")
      git -C "$REPO" merge-base --is-ancestor "$fx" "$head" || bad "--also $x is not on $MAIN"
    else bad "--also commit $x does not exist"; fi
  done
  local others=() earliest=""
  for x in ${running[@]+"${running[@]}"}; do
    if fx="$(full "$x")"; then others+=("$fx"); else bad "--running commit $x does not exist"; fi
  done

  # 2. Every commit on main not checked yet belongs to a named session.
  if [ -n "$verified" ] && git -C "$REPO" merge-base --is-ancestor "$verified" "$head" 2>/dev/null; then
    local unknown=0
    while IFS= read -r c; do
      [ -n "$c" ] || continue
      if printf '%s\n' ${mine[@]+"${mine[@]}"} | grep -x "$c" > /dev/null; then continue; fi
      # A commit of a session accepted earlier, while another session's commit kept the verified head back.
      if grep -qx "$c" "$CHECK/accounted" 2>/dev/null; then continue; fi
      if printf '%s\n' ${others[@]+"${others[@]}"} | grep -x "$c" > /dev/null; then earliest="$c"; continue; fi
      unknown=1
      bad "commit $(git -C "$REPO" log -1 --format='%h %s' "$c") is on $MAIN after the verified head and belongs to no named session"
      x="$(git -C "$REPO" rev-parse --short "$c")"
      echo "      this session made it: --also $x; a session that has not reported made it: --running $x;"
      echo "      you or the operator made it: $(q "$SELF") adopt $(q "$DIR") $x --by supervisor|operator --reason '<why>'; nobody knows: ask the operator"
    done < <(git -C "$REPO" rev-list --first-parent "$verified..$head")
    if [ "$unknown" -eq 1 ]; then
      echo "      sessions running now: $(grep -E '\|[[:space:]]*(\*\*)?running' "$DIR/sessions.md" 2>/dev/null | awk -F'|' '{ gsub(/^[ \t]+|[ \t]+$/, "", $2); printf "%s%s", s, $2; s = ", " } END { if (!NR) printf "none" }')"
    fi
    [ "$unknown" -eq 1 ] || good "every commit on $MAIN after the verified head is accounted for"
  else
    bad "the verified head ${verified:-<none>} is not an ancestor of $MAIN (history was rewritten, or setup never ran); tell the operator"
  fi

  # 3. Write scope of this session's commits.
  local changed="" outside=0
  for c in ${mine[@]+"${mine[@]}"}; do
    changed+="$(files_of "$c")"$'\n'
  done
  changed="$(printf '%s' "$changed" | sed '/^$/d' | sort -u)"
  local deny=() unclear=() given=(${scope[@]+"${scope[@]}"})
  if [ -n "$brief" ]; then
    local named; named="$(brief_scope "$brief")"
    while IFS= read -r x; do [ -z "$x" ] || deny+=("$x"); done <<< "$(sed -n 's/^-//p' <<< "$named")"
    while IFS= read -r x; do [ -z "$x" ] || unclear+=("$x"); done <<< "$(sed -n 's/^?//p' <<< "$named")"
    named="$(sed -n 's/^+//p' <<< "$named")"
    [ "${#deny[@]}" -eq 0 ] || echo "scope: the brief forbids: ${deny[*]}"
    [ "${#unclear[@]}" -eq 0 ] || echo "scope: the brief also names, and this script cannot tell whether it allows: ${unclear[*]}"
    if [ -n "$named" ]; then
      echo "scope: from the brief: $(printf '%s' "$named" | tr '\n' ' ')"
      [ "${#scope[@]}" -eq 0 ] || echo "WARN  --scope ${scope[*]} goes beyond the brief: that needs a decision recorded in state.md"
      while IFS= read -r x; do scope+=("$x"); done <<< "$named"
    else echo "scope: the brief's \"Write scope:\" names no path"; fi
  fi
  if [ "${#scope[@]}" -eq 0 ]; then
    bad "no --scope given: pass the write scope from the session's brief"
  else
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      if [ -n "$REL" ] && matches "$f" "$REL"; then outside=1; bad "changed a file in the supervisor folder: $f"
      elif ! matches "$f" "${scope[@]}"; then outside=1; bad "changed a file outside the write scope: $f"
      # The narrower entry wins: src/ allowed and src/auth/ forbidden, or the other way round.
      elif [ "${#deny[@]}" -gt 0 ] && matches "$f" "${deny[@]}" && [ "$(longest "$f" "${deny[@]}")" -ge "$(longest "$f" "${scope[@]}")" ]; then
        outside=1; bad "changed a file the brief forbids: $f"
      elif [ "${#unclear[@]}" -gt 0 ] && matches "$f" "${unclear[@]}" && [ "$(longest "$f" "${unclear[@]}")" -gt "$(longest "$f" ${given[@]+"${given[@]}"})" ]; then
        outside=1; bad "the brief names this place outside its plain lists: $f; read the brief, and only if it allows the file pass --scope with the same path"; fi
    done <<< "$changed"
    [ "$outside" -eq 1 ] || good "$(printf '%s\n' "$changed" | grep -c . || true) changed file(s), all inside the write scope"
  fi

  # 4. Main checkout clean, compared with the baseline.
  local dirtybad=0 path
  # touches <path>: this session committed the path, or a file in the same folder (not the top).
  touches() {
    local dir="$1" p
    for p in ${scope[@]+"${scope[@]}"}; do if matches "${dir%/}" "$p" || [[ "$p" == "$dir"* ]]; then return 0; fi; done
    case "$dir" in */) ;; */*) dir="${dir%/*}/" ;; esac
    printf '%s\n' "$changed" | awk -v d="$dir" '$0 == d || (d ~ /\/$/ && index($0, d) == 1) { f = 1 } END { exit !f }'
  }
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    grep -qxF -- "$line" "$CHECK/status-baseline" 2>/dev/null && continue
    path="${line:3}"; path="${path##* -> }"; path="${path%\"}"; path="${path#\"}"
    if [ -n "$REL" ] && matches "${path%/}" "$REL"; then continue; fi
    # An untracked folder is listed once ("?? plans/"): accept it when the supervisor folder is inside.
    if [ -n "$REL" ] && [[ "$REL/" == "$path"* ]] && [[ "$path" == */ ]]; then continue; fi
    if [ "${#dirty[@]}" -gt 0 ] && matches "${path%/}" "${dirty[@]}"; then continue; fi
    # Someone else's stray file says nothing about this session. One where it committed, or in
    # its scope, may be a file it forgot to add: the tests here would pass only because of it.
    if [ "${line:0:2}" = '??' ] && ! touches "$path"; then
      echo "WARN  untracked in the main checkout, not in this session's scope: $path (if it will stay: $(q "$SELF") baseline $(q "$DIR") --add $(q "$path") --reason '<why>')"; continue
    fi
    dirtybad=1; bad "main checkout is not clean: $line"
  done < <(git -C "$REPO" status --porcelain)
  [ "$dirtybad" -eq 1 ] || good "main checkout is clean (beyond the baseline)"

  # 5. Tests.
  local tests="no-tests" out rc reuse counts="" base
  if [ "$notests" -eq 1 ]; then echo "skip  tests (--no-tests)"
  elif [ -z "$TESTCMD" ]; then echo "skip  tests (no test command; run setup with --test)"
  elif [ "$(git -C "$REPO" rev-parse --abbrev-ref HEAD)" != "$MAIN" ]; then
    bad "the checkout at $REPO is not on $MAIN, so the tests would not run on main"
  elif [ "$fresh" -eq 0 ] && reuse="$(reusable_run)"; then
    good "tests reused from $(at "$reuse"): the same command passed on exactly this content (--fresh-tests runs them again)"; tests="reused"
  else
    # One heavy command at a time on the machine: wait for a session's run instead of overlapping it.
    out="$("$HR" --holder 2>/dev/null)"
    [ -z "$out" ] || echo "wait  tests: another heavy run holds the lock, $out"
    out="$(cd "$REPO" && "$HR" --timeout "$LOCK_WAIT_SECONDS" -c "$TESTCMD" 2>&1)"; rc=$?
    printf '%s\n' "$out" | tail -n 15 | sed 's/^/      | /'
    if [ "$rc" -eq 0 ]; then good "test command exited 0"; tests="tests"
    elif { [ "$rc" -eq 75 ] || [ "$rc" -eq 73 ]; } && grep -q '^heavy-run: ' <<< "$out"; then
      bad "tests (heavy-run lock not free): the test command did not run; the heavy-run line above says why. Run accept again once it is free"
    else bad "test command exited $rc"; fi
    counts="$(printf '%s\n' "$out" | test_counts)"; base="$(num "$(cat "$CHECK/tests-baseline" 2>/dev/null)")" || base=""
    if [ -z "$counts" ]; then echo "TESTS: count not recognised; compare the output above with the baseline in state.md"
    else
      echo "TESTS: ${counts% *}/${counts#* } (baseline ${base:-none yet})"
      [ -z "$base" ] || [ "${counts% *}" -ge "$base" ] || echo "WARN  fewer tests passed than at the last confirmed item ($base): the report must say why"
    fi
  fi

  # 6. Evidence for the lines the report cites.
  if [ -n "$report" ]; then
    local cites cite cf cl shown=0
    cites="$(grep -oE '[A-Za-z0-9_./@~+-]+\.[A-Za-z0-9]+:[0-9]+(@[0-9a-f]{7,40})?' "$report" | sort -u | head -n 30)"
    # The commits of this session: the named ones, and those a named merge brought in.
    local own=""
    for c in ${mine[@]+"${mine[@]}"}; do own+="$c"$'\n'; ! is_merge "$c" || own+="$(git -C "$REPO" rev-list "$c^1..$c")"$'\n'; done
    if [ -n "$cites" ]; then
      echo "EVIDENCE: lines on $MAIN that the report cites. Compare each with the report's claim:"
      while IFS= read -r cite; do
        cf="${cite%:*}"; cl="${cite##*:}"; cf="${cf#./}"
        local abs=0 try at_rev="$head" at_name="$MAIN" at_tag=""
        case "$cl" in *@*)
          at_name="${cl#*@}"; cl="${cl%%@*}"; at_tag="@$at_name"
          at_rev="$(full "$at_name")" && grep -qx "$at_rev" <<< "$own" \
            || { bad "cited commit $at_name is not one of this session's: $cite"; continue; } ;;
        esac
        case "$cf" in "$REPO"/*) cf="${cf#"$REPO"/}" ;; esac
        case "$cf" in /*) abs=1 ;; esac
        # A worktree path, an absolute path or a URL: drop leading parts until a file on main matches.
        try="${cf#/}"; try="${try#/}"
        while ! git -C "$REPO" cat-file -e "$at_rev:$try" 2>/dev/null; do
          case "$try" in */*) try="${try#*/}" ;; *) try=""; break ;; esac
        done
        if [ -z "$try" ]; then
          # Only a path given relative to the repository is a claim the script can refute.
          case "$abs:$cf" in
            0:*/*) bad "cited file does not exist on $at_name: $cite" ;;
            *) echo "      not checked: $cite (no such path on $at_name; open it yourself)"; shown=1 ;;
          esac
          continue
        fi
        if [ "$cl" -lt 1 ] || [ "$(git -C "$REPO" show "$at_rev:$try" | awk 'END { print NR }')" -lt "$cl" ]; then
          bad "cited line does not exist on $at_name: $cite"; continue
        fi
        shown=1
        git -C "$REPO" show "$at_rev:$try" | awk -v f="$try$at_tag" -v n="$cl" 'NR >= n - 1 && NR <= n + 1 { printf "      %s:%d%s %s\n", f, NR, (NR == n ? ">" : " "), $0 }'
      done <<< "$cites"
      [ "$shown" -eq 1 ] || echo "      (no cited line could be shown)"
    else
      echo "EVIDENCE: the report cites no file:line."
    fi
  fi

  # 7. Secrets in the report and in what this session added to main. Never print the value.
  local hits=""
  [ -z "$report" ] || hits="$("$SCAN" "$report" 2>&1)"
  for c in ${mine[@]+"${mine[@]}"}; do hits+=$'\n'"$(added_by "$c" | "$SCAN" --diff 2>&1)"; done
  ! judge_hits "$hits" ${secret_ok[@]+"${secret_ok[@]}"} || good "no likely secret in the report or in the lines this session added"

  if [ "${#fails[@]}" -gt 0 ]; then
    rm -f "$CHECK/pending/$item"
    echo "RESULT: FAIL (${#fails[@]}). $item is NOT done. Nothing was recorded."
    echo "Next: follow \"A report that fails a check\" in references/monitoring-loop.md."
    exit 1
  fi
  local newv="$head"
  [ -z "$earliest" ] || newv="$(git -C "$REPO" rev-parse "$earliest^")"
  mkdir -p "$CHECK/pending"
  printf 'head=%s\nsha=%s\nverified=%s\ntests=%s\ncount=%s\nmine=%s\n' "$head" "$(git -C "$REPO" rev-parse --short "$fsha")" "$newv" "$tests" "${counts% *}" "${mine[*]}" > "$CHECK/pending/$item"
  echo "RESULT: CHECKS PASS. $item is NOT recorded yet."
  echo "Next, in order:"
  echo "  1. Compare every EVIDENCE line above with what the report claims about it. A mismatch fails the report."
  echo "  2. Do the checks the script cannot do: a config value read from the real file, the test count against the baseline, the roadmap row or phase status, worktree and branch removed, processes stopped."
  echo "  3. Only when all of that holds: $(q "$SELF") confirm $(q "$DIR") $(q "$item")"
  echo "  If something does not hold, do not confirm: follow \"A report that fails a check\" in references/monitoring-loop.md."
}

cmd_confirm() {
  [ "$#" -eq 1 ] || die "usage: confirm <dir> <item>"
  local item="$1" p="$CHECK/pending/$1" head
  case "$item" in */*|"") die "confirm: bad item name" ;; esac
  load_conf
  [ -f "$p" ] || { echo "supervisor-check: accept has not passed for $item; run accept first" >&2; exit 1; }
  head="$(git -C "$REPO" rev-parse "$MAIN")"
  if [ "$(sed -n 's/^head=//p' "$p")" != "$head" ]; then
    rm -f "$p"
    echo "supervisor-check: $MAIN moved since accept passed for $item; run accept again" >&2; exit 1
  fi
  sed -n 's/^verified=//p' "$p" > "$CHECK/verified-head"
  sed -n 's/^count=//p' "$p" | grep . > "$CHECK/tests-baseline.new" && mv "$CHECK/tests-baseline.new" "$CHECK/tests-baseline" || rm -f "$CHECK/tests-baseline.new"
  sed -n 's/^mine=//p' "$p" | tr ' ' '\n' | sed '/^$/d' >> "$CHECK/accounted"
  printf '%s\t%s\t%s\t%s\n' "$item" "$(sed -n 's/^sha=//p' "$p")" "$(date '+%Y-%m-%d %H:%M')" "$(sed -n 's/^tests=//p' "$p")" >> "$DIR/accepted.tsv"
  rm -f "$p"
  echo "supervisor-check: $item recorded in accepted.tsv; verified head is now $(git -C "$REPO" rev-parse --short "$(cat "$CHECK/verified-head")"). Now mark $item done in state.md."
}

cmd_archive_decisions() {
  local dry=0
  case "${1:-}" in "") ;; --dry-run) dry=1 ;; *) die "usage: archive-decisions <dir> [--dry-run]" ;; esac
  [ -f "$DIR/state.md" ] || die "archive-decisions: no $DIR/state.md"
  command -v python3 > /dev/null 2>&1 || die "archive-decisions needs python3"
  python3 -I - "$DIR" "$dry" <<'PY'
import datetime, os, re, sys

d, dry = sys.argv[1], sys.argv[2] == "1"
path, arch = os.path.join(d, "state.md"), os.path.join(d, "state-archive.md")
text = open(path, encoding="utf-8").read()
lines = text.splitlines(keepends=True)
start = next((i for i, l in enumerate(lines) if re.match(r"## Decisions\b", l)), None)
if start is None:
    print("supervisor-check: state.md has no \"## Decisions\"; nothing to archive")
    sys.exit(0)
end = next((i for i in range(start + 1, len(lines)) if lines[i].startswith("## ")), len(lines))

# Items not done: the ID or label that starts each row of the Items table, unless its status
# column says done. Without a status column every row counts as open, and so does a bullet.
open_ids, in_items, col, name, rows = set(), False, None, 0, 0
for i, l in enumerate(lines):
    if l.startswith("## "):
        in_items, col = l.startswith("## Items"), None
    elif in_items and re.match(r"[-*] \S*\d", l):
        open_ids.add(re.match(r"[-*] \W*([\w.-]*\w)", l).group(1))
    elif in_items and l.startswith("|"):
        cells = [c.strip().strip("*`~ ") for c in l.strip().strip("|").split("|")]
        # A line above |---| is a header: a second table may have other columns.
        if col is None or (i + 1 < len(lines) and re.fullmatch(r"\|[-:| ]+\|?\s*", lines[i + 1])):
            col = next((i for i, c in enumerate(cells) if re.match(r"(status|trạng thái)\b", c, re.I)), -1)
            name = next((i for i, c in enumerate(cells) if re.match(r"(item|id|phase|milestone|mục|hạng mục)\b", c, re.I)), 1 if col == 0 and len(cells) > 1 else 0)
            continue
        # The rest reads the name from the first cell.
        cells[0], status = cells[name] if name < len(cells) else "", cells[col] if 0 <= col < len(cells) else ""
        if not cells[0] or re.fullmatch(r"[-: ]+", cells[0]):
            continue
        rows += 1
        # "M1 MVP", "billing-p03": the first word; "Phase 2: API": both; "Login page": all of it.
        m = re.match(r"\S*\d[\w.-]*(?=$|[\s:(,])|\S+ \d[\w.]*|[^:(]+", cells[0])
        ident = m.group(0).strip().rstrip(".:") if m else cells[0]
        if not (re.match(r"(done|xong|hoàn thành|cancelled)\b", status, re.I) or re.search(re.escape(ident) + r" DONE\b", status)):
            open_ids.add(ident)
if not rows:
    print("supervisor-check: no item can be read from a table under \"## Items\" in state.md, so nothing is archived: whether a decision is still needed cannot be told")
    sys.exit(0)
try:
    accepted = {l.split("\t")[0] for l in open(os.path.join(d, "accepted.tsv"), encoding="utf-8")}
except OSError:
    accepted = set()

# Questions and actions the operator has not closed yet.
waiting = set()
try:
    files = [open(os.path.join(d, "ledger.path"), encoding="utf-8").readline().strip()]
except OSError:
    files = [os.path.join(d, "pending-decisions.md")]
for f in files + [os.path.join(d, "operator-actions.md")]:
    try:
        waiting.update(re.findall(r"^## ([DA]\d+) · (?:.* · )?OPEN · ", open(f, encoding="utf-8").read(), re.M))
    except OSError:
        pass

def still_open(entry):
    if re.search(r"\bidea D\d+\b.*\bopen\b", entry, re.I | re.S) or waiting & set(re.findall(r"\b[DA]\d+\b", entry)):
        return True
    for ident in open_ids:
        for m in re.finditer(r"(?<!\w)" + re.escape(ident) + r"((?:-\w+)*)(?!\w)", entry, re.I):
            parts = m.group(1).split("-")[1:]
            # M1-p04-review belongs to M1-p04: done when any prefix of it was accepted.
            if not parts or not any("-".join([ident] + parts[:n]) in accepted for n in range(1, len(parts) + 1)):
                return True
        m = re.fullmatch(r"(\D*?)(\d+)", ident)
        if m:
            word, num = re.escape(m.group(1).strip()), int(m.group(2))
            # "M0-M5", "phases 2 to 4", "phases 1, 2 and 3".
            for a, b in re.findall(word + r"s?\s*(\d+)\s*(?:-|–|to|đến)\s*(?:" + (word or "(?!)") + r")?\s*(\d+)", entry, re.I) if word else ():
                if int(a) <= num <= int(b):
                    return True
            if word and re.search(word + r"s?\s+(?:\d+\s*(?:,|and|và|\+|/)\s*)+" + m.group(2) + r"\b", entry, re.I):
                return True
    # A part named alone ("p24 verified") is finished only when some item's part of that name is.
    return any(not any(a.endswith("-" + p) for a in accepted) for p in re.findall(r"(?<![\w-])p\d+\b", entry))

# What the operator decided stays: the script cannot tell a one-time answer from a policy that
# only mentions a finished item. A standing rule stays whoever wrote it.
OPERATOR = re.compile(r"[-*] \W*\d{4}-\d\d-\d\d(?: \d\d:\d\d)?\W*operator\b", re.I)
RULE = re.compile(r"from now|from then on|from here on|\brules?\b|\b(?:future|later|every|all|each|any) (?:\w+ )?(?:briefs?|sessions?|workers?|cooks?|reviews?|phases?|items?|milestones?|runs?)\b|\balways\b|\bnever\b|từ nay|từ giờ|quy tắc|luôn", re.I)
def standing(entry):
    return bool(RULE.search(entry) or OPERATOR.match(entry))

DELEGATED = re.compile(r"\[keep\]|delegat|scope:|\bcovers\b|authori[sz]|ủy quyền|uỷ quyền", re.I)
limit = datetime.date.today() - datetime.timedelta(days=3)
entries, head = [], []
for l in lines[start + 1:end]:
    if re.match(r"[-*] ", l):
        entries.append([l])
    elif entries and (not l.strip() or l[0] in " \t"):
        entries[-1].append(l)          # wrapped lines and paragraphs belong to their entry
    elif entries:
        entries.append([l])            # other text stays where it is
    else:
        head.append(l)
keep, move = [], []
for e in entries:
    whole = "".join(e)
    m = re.match(r"[-*] \**(\d{4})-(\d\d)-(\d\d)", whole)
    try:
        old = bool(m) and datetime.date(*map(int, m.groups())) < limit
    except ValueError:
        old = False
    (move if old and not DELEGATED.search(whole) and not still_open(whole) and not standing(whole) else keep).append(whole)

size = len(text.encode())
moved = sum(len(e.encode()) for e in move)
print(f"supervisor-check: {len(move)} decision(s) {'can be' if dry else ''}{' ' if dry else ''}archived, {len([e for e in keep if e.strip()])} kept; state.md {size // 1024} KB -> {(size - moved) // 1024} KB")
if dry or not move:
    sys.exit(0)

def write(p, s):
    with open(p + ".new", "w", encoding="utf-8") as f:
        f.write(s); f.flush(); os.fsync(f.fileno())
    os.replace(p + ".new", p)

# Archive first: when this stops half-way, an entry is in both files, never in neither, and the
# next run does not add it twice.
try:
    old = open(arch, encoding="utf-8").read()
except OSError:
    old = "# Archived decisions\n\nMoved from state.md by `supervisor-check.sh archive-decisions`, unchanged. They still hold.\n\n"
if not old.endswith("\n"):
    old += "\n"
move = [e if e.endswith("\n") else e + "\n" for e in move]
write(arch, old + "".join(e for e in move if ("\n" + e) not in old))
note = "Older decisions: `state-archive.md` (still in force; search it before you ask the operator again).\n"
if note not in head:
    head = ["\n", note, "\n"] + [l for l in head if l.strip()]
write(path + ".bak", text)
if open(path, encoding="utf-8").read() != text:
    sys.exit("supervisor-check: state.md changed meanwhile and was left as it is; run archive-decisions again")
write(path, "".join(lines[:start + 1] + head + keep + lines[end:]))
PY
}

cmd_reopen() {
  [ "$#" -eq 0 ] || die "usage: reopen <dir>"
  load_conf
  local ledger head verified pid
  ledger="$(head -n 1 "$DIR/ledger.path" 2>/dev/null)"
  case "$ledger" in "$DIR"/pending-decisions.final*) ;; *) die "reopen: this supervision was not finished (its ledger ${ledger:-is missing}); run resume instead" ;; esac
  for pid in "$DIR/.pending-state/pid" "$DIR/.worker-watch/pid"; do
    pid="$(cat "$pid" 2>/dev/null)"
    [ -z "$pid" ] || ! ps -p "$pid" -o command= 2>/dev/null | grep -q -- "-watch.sh watch" || die "reopen: a watcher of this folder still runs (PID $pid); run resume instead"
  done
  ! grep -qE '\|[[:space:]]*(\*\*)?running' "$DIR/sessions.md" 2>/dev/null || die "reopen: sessions.md still has a running session; stop it and mark the row first"
  head="$(git -C "$REPO" rev-parse "$MAIN")"; verified="$(cat "$CHECK/verified-head" 2>/dev/null)"
  echo "supervisor-check: reopen $DIR"
  echo "accepted before: $(grep -c . "$DIR/accepted.tsv" 2>/dev/null || true) item(s), kept"
  if [ -n "$verified" ] && git -C "$REPO" merge-base --is-ancestor "$verified" "$head" 2>/dev/null; then
    echo "commits on $MAIN since the end ($(git -C "$REPO" rev-list --first-parent --count "$verified..$head")); nobody checked them, so look at what they change before new work builds on them:"
    git -C "$REPO" log --first-parent --format='  %h %an %s' "$verified..$head" | head -n 50
  else echo "WARN: the old verified head ${verified:-<none>} is not an ancestor of $MAIN: its history was rewritten. Tell the operator."; fi
  echo "$head" > "$CHECK/verified-head"
  [ ! -f "$CHECK/status-baseline" ] || cp "$CHECK/status-baseline" "$CHECK/status-baseline.bak"
  git -C "$REPO" status --porcelain > "$CHECK/status-baseline"
  rm -rf "$CHECK/pending" "$CHECK/fingerprint" "$CHECK/last-resume"
  echo "verified head is now $(git -C "$REPO" rev-parse --short "$head"); baseline: $(grep -c . "$CHECK/status-baseline" || true) path(s) modified or untracked"
  echo "Next, in order:"
  echo "  1. $(q "$PW") init $(q "$DIR") --session <this session's name>   (brings back the questions still open)"
  echo "  2. In state.md: this session's name and \"loop: running\" in Config, the script paths preflight prints now, the new items in Items."
  echo "  3. $(q "$PW") watch $(q "$DIR")   (with run_in_background), then resume --full"
}

cmd_accepted() { [ -s "$DIR/accepted.tsv" ] && cat "$DIR/accepted.tsv"; return 0; }

cmd_grant_script() {
  local ttl="" refs=() r out
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --ttl) [ "$#" -ge 2 ] || die "grant-script: --ttl needs a value"; ttl="$2"; shift 2 ;;
      -*) die "grant-script: unknown argument $1" ;;
      *) valid_ref "$1" || die "grant-script: bad ref name '$1': use upper case letters, digits and _ (<PROJECT>_<KEY>)"
         refs+=("$1"); shift ;;
    esac
  done
  [[ "$ttl" =~ ^[1-9][0-9]*[hdw]$ ]] || die "grant-script: --ttl must be a number and h, d or w (12h, 7d, 2w)"
  [ "${#refs[@]}" -ge 1 ] || die "usage: grant-script <dir> --ttl <ttl> <REF>..."
  load_conf
  # A grant for a ref that is not stored yet would stop the file at that line: refuse it now.
  if command -v ak > /dev/null 2>&1; then
    local stored missing=()
    stored="$(ak secrets list --json 2>/dev/null | python3 -I -c 'import json, sys
for e in json.load(sys.stdin).get("data") or []:
    print(e.get("ref", ""))' 2>/dev/null)" || die "grant-script: could not read ak secrets list"
    for r in "${refs[@]}"; do printf '%s\n' "$stored" | grep -qxF -- "$r" || missing+=("$r"); done
    [ "${#missing[@]}" -eq 0 ] || die "grant-script: not stored yet: ${missing[*]}; store them first (ak secrets set, or the import of step 7 of references/start.md)"
  else
    die "grant-script: ak is not on PATH"
  fi
  out="$DIR/grant-secrets.sh"
  (
    umask 077
    {
      echo '#!/usr/bin/env bash'
      echo '# Written by roadmap-supervisor (supervisor-check.sh grant-script). Run it yourself, in a'
      echo '# terminal of your own: ak refuses a grant that a coding agent runs. It lets the pinned claude'
      echo "# binary read these refs in every git worktree of the repository for $ttl. No value is in it."
      echo 'set -euo pipefail'
      printf 'cd %q\n' "$REPO"
      for r in "${refs[@]}"; do printf 'ak secrets grant %s --agent claude --repo --ttl %s\n' "$r" "$ttl"; done
    } > "$out.tmp" && chmod 700 "$out.tmp" && mv -f "$out.tmp" "$out"
  ) || die "grant-script: could not write $out"
  echo "supervisor-check: wrote $out with ${#refs[@]} grant(s) for $ttl; not run."
  echo "  Operator action: run  bash $(q "$out")  in a terminal of their own."
}

cmd_secrets_marker() {
  local top first bare main src dst exclude
  top="$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null)" || die "secrets-marker: not a git worktree: $DIR"
  top="$(cd "$top" && pwd -P)"
  # The first entry of `git worktree list` is the main worktree; in a bare repository it has no checkout.
  first="$(git -C "$top" worktree list --porcelain | sed -n '1s/^worktree //p')"
  bare="$(git -C "$top" worktree list --porcelain | awk 'NR > 1 && /^$/ { exit } /^bare$/ { print "bare" }')"
  [ -z "$bare" ] || { echo "supervisor-check: FAIL: the repository is bare, so there is no main checkout to copy the AK marker from; copy .agentkit/ownership.json from the project's AK checkout into $top/.agentkit/ by hand" >&2; exit 1; }
  main="$(cd "$first" 2>/dev/null && pwd -P)" || die "secrets-marker: main worktree not found: $first"
  if [ "$top" = "$main" ]; then echo "supervisor-check: $top is the main checkout; nothing to copy"; return 0; fi
  src="$main/.agentkit/ownership.json"; dst="$top/.agentkit/ownership.json"
  [ -f "$src" ] || { echo "supervisor-check: FAIL: $main has no .agentkit/ownership.json; it is not an AK project, so ak cannot scope its secrets (operator: ak init)" >&2; exit 1; }
  if [ -f "$dst" ]; then echo "supervisor-check: $dst already exists"
  else mkdir -p "$top/.agentkit" && cp "$src" "$dst" || die "secrets-marker: could not copy to $dst"; echo "supervisor-check: copied $src to $dst"; fi
  # Untracked, it would block `git worktree remove` and tempt a `git add -A`: exclude it locally.
  if [ -n "$(git -C "$top" status --porcelain -- .agentkit 2>/dev/null)" ]; then
    exclude="$(cd "$top" && git rev-parse --path-format=absolute --git-path info/exclude)"
    mkdir -p "$(dirname "$exclude")" && printf '/.agentkit/\n' >> "$exclude" \
      && echo "  added /.agentkit/ to $exclude (local to this machine and shared by every worktree of the repository, the main checkout included; never committed)"
  fi
}

case "$cmd" in
  preflight) cmd_preflight "$@" ;;
  setup) cmd_setup "$@" ;;
  grant-script) cmd_grant_script "$@" ;;
  secrets-marker) cmd_secrets_marker ;;
  resume) cmd_resume "$@" ;;
  baseline) cmd_baseline "$@" ;;
  adopt) cmd_adopt "$@" ;;
  accept) cmd_accept "$@" ;;
  confirm) cmd_confirm "$@" ;;
  accepted) cmd_accepted ;;
  reopen) cmd_reopen "$@" ;;
  archive-decisions) cmd_archive_decisions "$@" ;;
  *) usage; exit 2 ;;
esac
