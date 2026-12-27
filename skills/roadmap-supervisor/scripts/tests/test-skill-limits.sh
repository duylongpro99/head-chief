#!/usr/bin/env bash
# Guards that keep the skill short and every past mistake tied to a proof. No model.
set -u   # no pipefail: grep -q and head may close a pipe before its writer is done
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SKILL="$(cd "$HERE/../.." && pwd -P)"
pass=0; total=0
check() { total=$((total + 1)); if [ "$2" -eq 0 ]; then pass=$((pass + 1)); echo "ok   - $1"; else echo "FAIL - $1"; [ -z "${3:-}" ] || printf '       %s\n' "$3"; fi; }

MAX_SKILL_BYTES=17000 MAX_RULES=8 MAX_RULE_CHARS=220

n="$(wc -c < "$SKILL/SKILL.md" | tr -d ' ')"
[ "$n" -le "$MAX_SKILL_BYTES" ]; check "SKILL.md is at most $MAX_SKILL_BYTES bytes" $? "it is $n bytes: move text to a reference or a script"

n="$(grep -c . "$SKILL/scripts/resume-rules.txt")"
[ "$n" -le "$MAX_RULES" ]; check "resume-rules.txt has at most $MAX_RULES rules" $? "it has $n: move one into a script check or a step before adding another"

long="$(awk -v m="$MAX_RULE_CHARS" 'length($0) > m { print NR }' "$SKILL/scripts/resume-rules.txt" | tr '\n' ' ')"
[ -z "$long" ]; check "each resume rule is at most $MAX_RULE_CHARS characters" $? "too long: line(s) $long"

! grep -q '^## Gotchas' "$SKILL/SKILL.md"; check "SKILL.md has no Gotchas section (rules live in a script or at their step)" $?

missing=""
for f in $(grep -oE '(references|scripts)/[A-Za-z0-9_./-]+\.(md|sh|txt)' "$SKILL/SKILL.md" | sort -u); do
  [ -e "$SKILL/$f" ] || missing="$missing $f"
done
[ -z "$missing" ]; check "every references/ and scripts/ path named in SKILL.md exists" $? "missing:$missing"

n="$(cat "$SKILL/SKILL.md" "$SKILL/references/brief-template.md" | grep -c 'herdr agent prompt <pane[^>]*> ".*" --wait --until working')"
[ "$n" -ge 2 ]; check "the dispatch line waits for the working state" $? "found in $n of 2 files"

# Finish has one numbered list, in the loop reference; SKILL.md only points to it.
finish="$(awk '/^\*\*Finish\.\*\*/ { on = 1 } on && /^Never report/ { exit } on' "$SKILL/references/monitoring-loop.md")"
printf '%s\n' "$finish" | grep -q 'permission-suggestions\.md'; check "the Finish list names the permission step" $? "no permission-suggestions.md in the Finish block of references/monitoring-loop.md"

! awk '/^## / { on = ($0 ~ /^## Stopping and cleanup/) } on' "$SKILL/SKILL.md" | grep -q 'pending-watch.sh close'
check "SKILL.md has no numbered Finish list of its own" $? "\"Stopping and cleanup\" names pending-watch.sh close; keep the steps in references/monitoring-loop.md"

# An operator message that is not an answer has its own reference; the wake-up list must send it there.
step2="$(awk '/^## On each wake-up or message/ { on = 1; next } on && /^## / { exit } on && /^2\. / { s = 1 } on && s && /^3\. / { exit } on && s' "$SKILL/references/monitoring-loop.md")"
printf '%s\n' "$step2" | grep -q 'operator-ideas\.md'; check "the wake-up steps send an operator idea to its reference" $? "step 2 of \"On each wake-up or message\" in references/monitoring-loop.md does not name operator-ideas.md"

# Envoy workers: one reference holds the whole procedure; the other files only point to it.
grep -q 'references/envoy-workers\.md' "$SKILL/SKILL.md"; check "SKILL.md points to the envoy reference" $?

envoy_brief="$(awk '/^### Envoy session/ { on = 1; next } on && /^## / { exit } on' "$SKILL/references/brief-template.md")"
printf '%s\n' "$envoy_brief" | grep -q 'result\.md' && printf '%s\n' "$envoy_brief" | grep -q 'herdr'
check "the envoy brief writes result.md and forbids herdr" $? "the \"Envoy session\" block of references/brief-template.md lacks result.md or the herdr ban"

printf '%s\n' "$step2" | grep -q 'envoy-workers\.md'; check "the wake-up steps send a waiter exit to the envoy reference" $? "step 2 of \"On each wake-up or message\" in references/monitoring-loop.md does not name envoy-workers.md"

waiter="$(awk '/^## When the waiter exits/ { on = 1; next } on && /^## / { exit } on' "$SKILL/references/envoy-workers.md")"
missing=""
for c in 0 4 5 7 10; do printf '%s\n' "$waiter" | grep -q "^| $c |" || missing="$missing $c"; done
[ -z "$missing" ]; check "the envoy reference has every waiter exit code" $? "no row for exit code(s):$missing"

# Disjoint files do not mean spare CPU: the rule sits where sessions are started and where a worker runs its checks.
awk '/^Checks$/ { on = 1; next } /^Rules$/ { on = 0 } on' "$SKILL/references/brief-template.md" | grep -q 'heavy-run\.sh'
check "the brief template runs the full suite through heavy-run.sh" $? "no heavy-run.sh between Checks and Rules in references/brief-template.md"

checks="$(awk '/^Checks$/ { on = 1; next } /^Rules$/ { on = 0 } on' "$SKILL/references/brief-template.md")"
printf '%s\n' "$checks" | grep -q 'Exit 126' && printf '%s\n' "$checks" | grep -q 'operation not permitted' \
  && printf '%s\n' "$checks" | grep -q 'node -e'
check "the brief template names exit 126 and the node -e ban" $? "Checks in references/brief-template.md lacks exit 126, \"operation not permitted\" or the node -e ban"

printf '%s\n' "$checks" | grep -q 'Every test runner call' && printf '%s\n' "$checks" | grep -q 'Test limits' \
  && printf '%s\n' "$checks" | grep -q 'Exit 124' && printf '%s\n' "$checks" | grep -q 'do not re-run'
check "the brief template asks for the worker limit on every runner call" $? "Checks in references/brief-template.md lacks the Test limits rule, the exit 124 check or the no-rerun rule"

# Reports travel by file: a renamed supervisor or another permission mode cannot lose them.
rules="$(awk '/^Rules$/ { on = 1 } on && /^### / { exit } on' "$SKILL/references/brief-template.md")"
printf '%s\n' "$rules" | grep -q '<supervisor-dir>/reports/<session-name>\.txt' && printf '%s\n' "$rules" | grep -q '^Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT' \
  && ! printf '%s\n' "$rules" | grep -q 'SendMessage'
check "the brief template asks for a report file with a Status line" $? "Rules in references/brief-template.md lacks the report path or the Status line, or still names SendMessage"

grep -q 'worker-watch\.sh watch' "$SKILL/SKILL.md"; check "SKILL.md names the worker watcher" $?

events="$(awk '/^## Worker events/ { on = 1; next } on && /^## / { exit } on' "$SKILL/references/monitoring-loop.md")"
missing=""
for e in $(awk '/^# Events:/ { on = 1; next } /^# A session that is working/ { exit } on && /^#   [a-z]/ { print $2 }' "$SKILL/scripts/worker-watch.sh"); do
  printf '%s\n' "$events" | grep -q "^| \`$e\` |" || missing="$missing $e"
done
[ -n "$events" ] && [ -z "$missing" ]; check "the loop reference says what to do for every event the worker watcher prints" $? "no row for:$missing"

grep -q 'only when the operator' "$SKILL/references/monitoring-loop.md" && ! grep -rlE '(^|[^`])caffeinate -' "$SKILL"/scripts/*.sh | grep -qv 'overnight\.sh$'
check "the overnight mode is on only when the operator says so" $? "\"Running overnight\" lacks \"only when the operator\", or a script other than overnight.sh starts caffeinate"

printf '%s\n' "$checks" | grep -q -- '--max-load' && printf '%s\n' "$checks" | grep -q -- '--max-run'
check "the brief template forbids a waiting loop inside heavy-run.sh -c" $? "Checks in references/brief-template.md lacks --max-load or --max-run"

grep -F -- '- **Parallel runs.**' "$SKILL/SKILL.md" | grep -q 'heavy-run\.sh'
check "the Parallel runs rule names heavy-run.sh" $? "the \"Parallel runs\" bullet of SKILL.md does not name heavy-run.sh"

# The lessons register lives in the repository, not in an installed copy of the skill.
LESSONS="$SKILL/../../docs/roadmap-supervisor-lessons.md"
if [ -f "$LESSONS" ]; then
  REPO="$(cd "$SKILL/../.." && pwd -P)"
  bad=""; rows=0
  while IFS= read -r row; do
    rows=$((rows + 1))
    proofs="$(printf '%s\n' "$row" | grep -oE '`(test|eval):[^`]+`' | tr -d '`' || true)"
    [ -n "$proofs" ] || { bad="$bad [row $rows: no test: or eval: proof]"; continue; }
    while IFS= read -r p; do
      case "$p" in
        test:*) t="${p#test:}"; grep -qF -- "$t" "$SKILL"/scripts/tests/*.sh || bad="$bad [$p: no such test name]" ;;
        eval:*) e="${p#eval:}"; [ -d "$REPO/tests/roadmap-supervisor-evals/scenarios/$e" ] || bad="$bad [$p: no such scenario]" ;;
      esac
    done <<< "$proofs"
  done < <(grep -E '^\| *L[0-9]+ ' "$LESSONS")
  [ "$rows" -gt 0 ] && [ -z "$bad" ]; check "every lesson in the register names a test or an eval scenario that exists" $? "rows: $rows;$bad"
fi

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
