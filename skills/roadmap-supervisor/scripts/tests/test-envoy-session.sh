#!/usr/bin/env bash
# shellcheck disable=SC2016  # stub bodies and check expressions are single-quoted on purpose
# Tests for envoy-session.sh with a stub envoy-peer folder (ENVOY_PEER_DIR) and a stub
# `herdr` on PATH. Each stub script appends its arguments to $ROOT/calls.log and exits with
# the next code queued in $ROOT/codes/<script> (one code per line; 0 when the queue is empty).
# No model, no real Herdr.
set -u   # no pipefail: grep -q and head may close a pipe before its writer is done

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
ES="$HERE/../envoy-session.sh"
ROOT="$(mktemp -d "${TMPDIR:-/tmp}/envoy-session-test.XXXXXX")"
ROOT="$(cd "$ROOT" && pwd -P)"
trap 'rm -rf "$ROOT"' EXIT
export STUB_ROOT="$ROOT"

EPD="$ROOT/envoy-peer"
mkdir -p "$EPD/scripts" "$ROOT/bin" "$ROOT/codes" "$ROOT/work"
# stub <name> <extra shell run before exiting>: a recording stub with a queued exit code.
stub() {
  cat > "$EPD/scripts/$1" <<STUB
#!/usr/bin/env bash
printf '%s' "$1" >> "\$STUB_ROOT/calls.log"
for a in "\$@"; do printf ' [%s]' "\$a" >> "\$STUB_ROOT/calls.log"; done
echo >> "\$STUB_ROOT/calls.log"
q="\$STUB_ROOT/codes/$1"; rc=0
if [ -s "\$q" ]; then rc="\$(head -1 "\$q")"; sed -i.bak 1d "\$q"; fi
$2
exit "\$rc"
STUB
  chmod +x "$EPD/scripts/$1"
}
stub probe.sh 'printf "codex\tselectable\t/usr/bin/codex\ngrok\tnot selectable: x\t/usr/bin/grok\n"'
stub new-run.sh 'd="$STUB_ROOT/work/.envoy/runs/r1"; mkdir -p "$d"; echo "{}" > "$d/run.json"; [ "$rc" = 0 ] && echo "$d"'
stub start.sh 'printf "{\"envoy\":{\"pane\":\"W:p9\"}}\n" > "$2/run.json"
[ "$rc" = 0 ] && echo "W:p9" || echo "check pane W:p9 (label: envoy codex x)"'
stub prompt-wait.sh 'case "$*" in *--text*) [ ! -e "$STUB_ROOT/pw-sends" ] || printf "{\"envoy\":{\"prompted_at\":\"2026-12-09T14:00:00Z\"}}\n" > "$2/run.json" ;; esac
m="$(cat "$STUB_ROOT/pw-msg" 2>/dev/null)"; [ -z "$m" ] || echo "$m"
case "$rc" in 0) case "$*" in *result.md*) echo "Status: DONE" ;; esac ;; esac'
stub cleanup.sh 'echo "cleaned: $2"'
stub run-state.sh 'echo "$4=$5"'
cat > "$ROOT/bin/herdr" <<'STUB'
#!/usr/bin/env bash
echo "herdr $*" >> "$STUB_ROOT/calls.log"
exit 0
STUB
chmod +x "$ROOT/bin/herdr"
export PATH="$ROOT/bin:$PATH" ENVOY_PEER_DIR="$EPD"
RUN="$ROOT/work/.envoy/runs/r1"

pass=0; total=0
ok() { pass=$((pass + 1)); echo "ok   - $1"; }
fail() { echo "FAIL - $1"; [ -z "${2:-}" ] || printf '%s\n' "$2" | sed 's/^/       /'; }
check() { total=$((total + 1)); if eval "$2"; then ok "$1"; else fail "$1" "rc=$RC
$OUT
calls:
$(cat "$ROOT/calls.log" 2>/dev/null)"; fi; }
reset() { rm -rf "$ROOT/calls.log" "$ROOT/codes"/* "$ROOT/pw-msg" "$ROOT/pw-sends" "$ROOT/work/.envoy"; }
queue() { local s="$1"; shift; printf '%s\n' "$@" > "$ROOT/codes/$s"; }
run() { OUT="$(cd "$ROOT/work" && "$@" 2>&1)"; RC=$?; }
calls() { grep "^$1" "$ROOT/calls.log" 2>/dev/null; }

reset; run "$ES"
check "no arguments prints the usage" '[ "$RC" -eq 0 ] && printf "%s" "$OUT" | grep -q "envoy-session.sh wait <run>"'

reset; run "$ES" kinds
check "kinds prints probe.sh list" '[ "$RC" -eq 0 ] && printf "%s" "$OUT" | grep -q "codex	selectable" && calls probe.sh | grep -qF "probe.sh [list]"'

reset; run "$ES" start m3-cook --kind codex --model gpt-5.2
check "start opens a tab run in the current folder, labels the pane and prints run and pane" \
  '[ "$RC" -eq 0 ] && calls new-run.sh | grep -qF "[m3-cook] [--kind] [codex] [--placement] [tab] [--max-rounds] [1] [--timeout-min] [480] [--cwd] [$ROOT/work] [--model] [gpt-5.2]" \
   && printf "%s" "$OUT" | grep -qx "run=$RUN" && printf "%s" "$OUT" | grep -qx "pane=W:p9" \
   && calls herdr | grep -qF "herdr pane rename W:p9 m3-cook" \
   && calls prompt-wait.sh | grep -qF "[--expect] [$RUN/smoke.txt] [--match] [^READY\$]" \
   && [ "$(cat "$RUN/session-name")" = m3-cook ] && [ "$(cat "$RUN/turn-limit-min")" = 480 ]'

reset; queue start.sh 4; run "$ES" start m3-cook --kind codex
check "start prints run= before start.sh fails with 4, labels the blocked pane, and returns 4" \
  '[ "$RC" -eq 4 ] && printf "%s" "$OUT" | head -1 | grep -qx "run=$RUN" && printf "%s" "$OUT" | grep -q "check pane W:p9" \
   && calls herdr | grep -qF "herdr pane rename W:p9 m3-cook" && printf "%s" "$OUT" | grep -qx "relabelled: pane W:p9 is now labelled m3-cook" \
   && ! calls prompt-wait.sh && ! printf "%s" "$OUT" | grep -q "^pane="'

reset; queue prompt-wait.sh 6; run "$ES" start m3-cook --kind codex
check "start returns 6 when the READY prompt is not taken" '[ "$RC" -eq 6 ] && ! printf "%s" "$OUT" | grep -q "^pane="'

reset; queue new-run.sh 1; run "$ES" start m3-cook --kind nope
check "start returns the new-run.sh failure and prints no run=" '[ "$RC" -eq 1 ] && ! printf "%s" "$OUT" | grep -q "run=" && ! calls start.sh'

reset; mkdir -p "$RUN"; echo '{}' > "$RUN/run.json"; echo m3-cook > "$RUN/session-name"; queue prompt-wait.sh 8 0
run "$ES" start --run "$RUN"
check "start --run resumes at start.sh, keeps the label, and waits for a READY prompt already sent" \
  '[ "$RC" -eq 0 ] && ! calls new-run.sh && calls start.sh | grep -qF "[--run] [$RUN] [--role] [envoy]" \
   && calls herdr | grep -qF "pane rename W:p9 m3-cook" && [ "$(calls prompt-wait.sh | wc -l | tr -d " ")" = 2 ] \
   && calls prompt-wait.sh | tail -1 | grep -vqF -- "[--text]"'

# A send that goes out records prompted_at; the stub does that when $ROOT/pw-sends exists.
for code in 0 3 4 5 7 10; do
  reset; mkdir -p "$RUN"; echo '{}' > "$RUN/run.json"; queue prompt-wait.sh "$code"; touch "$ROOT/pw-sends"
  echo "still running: pane W:p9; call prompt-wait.sh again without --text" > "$ROOT/pw-msg"
  run "$ES" send "$RUN" "Read the brief at /x/brief.md"
  check "send prints only sent and exits 0 when the line went out (prompt-wait exit $code)" \
    '[ "$RC" -eq 0 ] && [ "$OUT" = sent ] \
     && calls prompt-wait.sh | grep -qF "[--no-read] [--text] [Read the brief at /x/brief.md] [--wait-ms] [15000] [--expect] [$RUN/result.md]" \
     && [ -e "$RUN/line-sent" ]'
done

reset; mkdir -p "$RUN"; echo '{}' > "$RUN/run.json"; queue prompt-wait.sh 6; touch "$ROOT/pw-sends"
echo "stalled: did not start" > "$ROOT/pw-msg"
run "$ES" send "$RUN" "Read /x/a.md"
check "send keeps exit 6 when the line was typed but never started" '[ "$RC" -eq 6 ] && [ ! -e "$RUN/line-sent" ] && ! printf "%s" "$OUT" | grep -qx sent'

# The time limit counts from the READY prompt: send moves it so the next line gets the whole
# per-turn limit, also after a night waiting for the operator.
reset; mkdir -p "$RUN"; echo 120 > "$RUN/turn-limit-min"
printf '{"dispatched_at":"%s","envoy":{}}\n' "$(date -u -v-10H +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d '10 hours ago' +%Y-%m-%dT%H:%M:%SZ)" > "$RUN/run.json"
run "$ES" send "$RUN" "Read /x/answer.md"
check "send extends the time limit to the minutes already used plus the per-turn limit, before sending" \
  'calls run-state.sh | grep -qE "^run-state.sh \[--run\] \[$RUN\] \[set\] \[timeout_minutes\] \[72[01]\]$" \
   && [ "$(grep -n "" "$ROOT/calls.log" | grep -m1 -E "run-state|prompt-wait" | grep -c run-state)" = 1 ]'
reset; mkdir -p "$RUN"; echo '{}' > "$RUN/run.json"; run "$ES" send "$RUN" "Read /x/a.md"
check "send leaves the limit alone before the first prompt" '! calls run-state.sh'

for code in 3 4 8 6 10; do
  reset; mkdir -p "$RUN"; echo '{}' > "$RUN/run.json"; queue prompt-wait.sh "$code"
  echo "not sent: reason $code" > "$ROOT/pw-msg"
  run "$ES" send "$RUN" "Read /x/a.md"
  check "send keeps exit $code and its message when the line did not go out" \
    '[ "$RC" -eq "$code" ] && printf "%s" "$OUT" | grep -qx "not sent: reason $code" && ! printf "%s" "$OUT" | grep -qx sent'
done

reset; mkdir -p "$RUN"; echo '{}' > "$RUN/run.json"
run "$ES" send "$RUN" "line one
line two"
check "send refuses a line with a newline" '[ "$RC" -eq 2 ] && ! calls prompt-wait.sh'

for code in 0 4 7 10; do
  reset; mkdir -p "$RUN"; echo '{}' > "$RUN/run.json"; queue prompt-wait.sh 3 3 "$code"
  run "$ES" wait "$RUN"
  check "wait calls again after exit 3 and stops at $code" \
    '[ "$RC" -eq "$code" ] && [ "$(calls prompt-wait.sh | wc -l | tr -d " ")" = 3 ]'
done
# The turn already ended (send saw it end, or an earlier waiter did): check result.md, call nothing.
reset; mkdir -p "$RUN"
printf '{"envoy":{"prompted_at":"2026-12-09T14:00:00Z","settled_at":"2026-12-09T14:00:10Z"}}\n' > "$RUN/run.json"
printf 'done\nStatus: DONE_WITH_CONCERNS\n' > "$RUN/result.md"; TZ=UTC touch -t 202612091430 "$RUN/result.md"
run "$ES" wait "$RUN"
check "wait reports a turn that already ended from result.md" '[ "$RC" -eq 0 ] && [ "$OUT" = "Status: DONE_WITH_CONCERNS" ] && ! calls prompt-wait.sh'
TZ=UTC touch -t 202612091300 "$RUN/result.md"; run "$ES" wait "$RUN"
check "wait exits 7 when result.md is older than the line sent" '[ "$RC" -eq 7 ] && printf "%s" "$OUT" | grep -q "^stale:"'
printf 'no status\n' > "$RUN/result.md"; TZ=UTC touch -t 202612091430 "$RUN/result.md"; run "$ES" wait "$RUN"
check "wait exits 7 when result.md has no Status line" '[ "$RC" -eq 7 ] && printf "%s" "$OUT" | grep -q "^no-match:"'
reset; mkdir -p "$RUN"; echo '{}' > "$RUN/run.json"; queue prompt-wait.sh 3 3 0; run "$ES" wait "$RUN"
check "wait never passes --text and never reads the pane" '! calls prompt-wait.sh | grep -qF -- "[--text]" && calls prompt-wait.sh | grep -qF "[--no-read] [--expect] [$RUN/result.md]"'

reset; mkdir -p "$RUN"; echo '{}' > "$RUN/run.json"; queue cleanup.sh 9
run "$ES" stop "$RUN"
check "stop returns the cleanup.sh code and output" '[ "$RC" -eq 9 ] && printf "%s" "$OUT" | grep -q "cleaned: $RUN"'

reset
# The fallback next to this skill's own folder exists in the checkout: hide it by copying the script.
mkdir -p "$ROOT/solo/roadmap-supervisor/scripts"; cp "$ES" "$ROOT/solo/roadmap-supervisor/scripts/"
OUT="$(cd "$ROOT/work" && HOME="$ROOT/nohome" ENVOY_PEER_DIR="$ROOT/none" "$ROOT/solo/roadmap-supervisor/scripts/envoy-session.sh" kinds 2>&1)"; RC=$?
check "without envoy-peer it exits 1 with one error line" \
  '[ "$RC" -eq 1 ] && [ "$(printf "%s\n" "$OUT" | wc -l | tr -d " ")" = 1 ] && printf "%s" "$OUT" | grep -q "envoy-peer skill not installed"'

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
