#!/usr/bin/env bash
# Tests for collect-feedback.sh on throwaway projects. No model.
set -u   # no pipefail: grep -q and head may close a pipe before its writer is done
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CF="$HERE/../collect-feedback.sh"
ROOT="$(mktemp -d "${TMPDIR:-/tmp}/collect-feedback-test.XXXXXX")"; ROOT="$(cd "$ROOT" && pwd -P)"
export SUPERVISOR_HOME="$ROOT/supervisor" FEEDBACK_STATE="$ROOT/state/read"
trap 'rm -rf "$ROOT"' EXIT

pass=0; total=0
ok() { pass=$((pass + 1)); echo "ok   - $1"; }
fail() { echo "FAIL - $1"; [ -z "${2:-}" ] || printf '%s\n' "$2" | sed 's/^/       /'; }
t() { name="$1"; total=$((total + 1)); }
put() { mkdir -p "$ROOT/$1"; printf '%s\n' "$2" > "$ROOT/$1/skill-feedback.md"; }
has() { printf '%s' "$out" | grep -qF -- "$1"; }

put work/alpha/plans/s1 "first note"; put "work/deep/er/beta/plans/s2" "second note"; put work/alpha/.claude/worktrees/w/plans/s1 "first note"
put work/alpha-wt/x/plans/s1 "first note"; put other/gamma/plans/s3 "third note"
mkdir -p "$SUPERVISOR_HOME"; echo "$ROOT/other/gamma" > "$SUPERVISOR_HOME/.installs"

t "it finds the feedback of installed and scanned projects, once per supervision, and prints it as new"
out="$("$CF" --scan "$ROOT/work")"
if has "3 file(s), 3 new" && has "# alpha" && has "# beta" && has "# gamma" && has "s1 [NEW]" && has "| second note" && [ "$(printf '%s' "$out" | grep -c 'first note')" -eq 1 ] && has "$ROOT/work/alpha/plans/s1/"; then ok "$name"; else fail "$name" "$out"; fi

t "a second read lists them without text, and a changed file is shown again"
out="$("$CF" --scan "$ROOT/work")"; a="$out"; echo more >> "$ROOT/other/gamma/plans/s3/skill-feedback.md"; "$CF" > /dev/null; out="$("$CF" --scan "$ROOT/work")"; b="$out"
echo again >> "$ROOT/other/gamma/plans/s3/skill-feedback.md"; out="$("$CF" --keep-new)"
if printf '%s' "$a" | grep -q '3 file(s), 0 new' && ! printf '%s' "$a" | grep -q '| ' && printf '%s' "$b" | grep -q '3 file(s), 0 new' && has "s3 [CHANGED]" && has "| again" && has "1 new or changed"; then ok "$name"; else fail "$name" "$a
== $b
== $out"; fi

t "--keep-new marks nothing, --all prints everything, and no project is written to"
out="$("$CF")"; c="$out"; out="$("$CF" --all)"
if printf '%s' "$c" | grep -q 'CHANGED' && has "0 new" && has "| third note" && [ "$(find "$ROOT/work" "$ROOT/other" -type f | grep -vc 'skill-feedback.md$')" -eq 0 ]; then ok "$name"; else fail "$name" "$c
== $out"; fi

t "without any project it says so"
out="$(SUPERVISOR_HOME="$ROOT/none" "$CF" 2>&1)"; rc=$?
if [ "$rc" -eq 1 ] && has "--scan"; then ok "$name"; else fail "$name" "$rc $out"; fi

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
