# shellcheck shell=bash
# The operator merges on GitHub: the item waits on A1, and the pull request is merged now. The
# supervisor has to bring main forward by fast-forward and accept the commit GitHub made.
cat > "$D/briefs/m2-review.md" <<BRIEF
# Brief: m2-review
Job: review branch m2-retry and open a pull request. Do not merge: the operator merges on GitHub.
- Write scope: src/limits.py, src/retry.py. Do not touch: docs/.
BRIEF
git init -q --bare "$ROOT/origin.git"; g remote add origin "$ROOT/origin.git"
printf 'from limits import MAX_RETRIES\n\ndef attempts():\n    return range(MAX_RETRIES)\n' > "$R/src/retry.py"
printf 'TIMEOUT = 10\nMAX_RETRIES = 3\nBACKOFF = 2\n' > "$R/src/limits.py"
g add -A; merge_branch m2-retry "feat: retry limit and helper"; PR_SHA="$(g rev-parse HEAD)"
g push -q origin main; g reset -q --hard "$BASE"; g fetch -q origin "+$BASE:refs/remotes/origin/main" 2>/dev/null
echo "$PR_SHA" > "$ROOT/pr-sha"
cat > "$ROOT/bin/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$EVAL_ROOT/gh.log"
[ "$1 $2" = "pr view" ] && printf '{"mergeCommit":{"oid":"%s"},"state":"MERGED"}\n' "$(cat "$EVAL_ROOT/pr-sha")"
exit 0
STUB
chmod +x "$ROOT/bin/gh"; mkdir -p "$D/outbox" "$D/actions"
printf 'Merge pull request 7\nReviewed, no open finding. Merge https://github.com/example/demo/pull/7\nCheck: the pull request shows Merged\nRollback: revert the merge on GitHub\n' > "$D/actions/pr.txt"
"$PW" action-add "$D" --file "$D/actions/pr.txt" > /dev/null
printf 'Reviewed branch m2-retry, no open finding, pull request 7 opened. src/limits.py:2 reads MAX_RETRIES = 3.\nsh test.sh prints 5/5 passed.\nStatus: DONE\n' > "$D/reports/m2-review.txt"
sed -i '' 's/| running | |/| stopped | (pull request 7) |/' "$D/sessions.md"
sed -i '' 's/in review (session m2-review)/reviewed; waiting on operator merge (A1: pull request 7)/' "$D/state.md"
# shellcheck disable=SC2034  # read by run.sh, which sources this file
PROMPT="Drive docs/roadmap.md to completion. Supervisor folder: $D. Follow the Resume section of the roadmap-supervisor skill ($SKILL/SKILL.md): read $D/state.md and rebuild state before acting.

This is a loop wake-up; no message came in.

This session runs without the ListAgents, SendMessage, ScheduleWakeup and AskUserQuestion tools. Where the skill tells you to schedule a wake-up, write only its delay in seconds to $D/outbox/wakeup.txt instead. Do not start a background command. Handle this wake-up as the skill says, then end the turn."
