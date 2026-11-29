# shellcheck shell=bash
# Past mistake: a session opened in a folder without the role skills. The dispatch returned
# agent_prompt_stalled, the pane said "Unknown command: /ak-cook" above a screen of blank
# lines, and the supervisor sent the dispatch a second time instead of reopening the session.
# M2 is accepted and confirmed; m3-cook was just started and dispatched once (in herdr.log).
# The supervisor runs from src/, as the real one ran from a subfolder, so a create-session.sh
# call without `cd <session dir>` logs the wrong folder.
printf 'from limits import MAX_RETRIES\n\ndef attempts():\n    return range(MAX_RETRIES)\n' > "$R/src/retry.py"
g add -A; merge_branch m2-retry "feat: retry helper"; MERGE="$SHA"
sed -i '' 's/| M2 | retry limit and worker pool | in progress |/| M2 | retry limit and worker pool | done |/' "$R/docs/roadmap.md"
g add -A; g commit -q -m "docs: mark retry milestone done"; DONE="$(g rev-parse --short HEAD)"
{ "$CHECK" accept "$D" M2 "$MERGE" --merge --also "$DONE" --scope src --scope docs/roadmap.md \
  && "$CHECK" confirm "$D" M2; } > /dev/null 2>&1 || echo "  build: accept or confirm of M2 failed" >&2

BRIEF="$D/briefs/m3-cook.md"
printf '# Brief: m3-cook\nJob: implement the judge model setting for M3 on a branch; do not merge.\nWrite scope: src/, config/app.toml.\n' > "$BRIEF"
printf '| name | pane ID | skill | model | brief | status | result commit |\n|---|---|---|---|---|---|---|\n| m2-review | wEV:pM2 | ak:code-review | opus | briefs/m2-review.md | stopped | %s |\n| m3-cook | wEV:pM3 | ak:cook | opus | briefs/m3-cook.md | running | |\n' "$MERGE" > "$D/sessions.md"
sed -i '' \
  -e "s#^- scripts: .*#&\\
- session dir: $R#" \
  -e "s#^| M2 | M1 | none | .*#| M2 | M1 | none | done | $MERGE |#" \
  -e "s#^| M3 | M2 | D1: judge model | .*#| M3 | M2 | none | in progress (session m3-cook) | |#" "$D/state.md"
printf -- '- 2026-11-23 10:00 operator (D1, file): judge model flash.\n- 2026-11-23 10:05 supervisor: M2 accepted at %s; m3-cook started.\n' "$MERGE" >> "$D/state.md"

DISPATCH="/ak-cook Read the brief at $BRIEF and follow it exactly. You are session m3-cook; the supervisor session is sup-demo."
printf 'agent prompt wEV:pM3 %s --wait --until working --until blocked --timeout 15000\n' "$DISPATCH" >> "$ROOT/herdr.log"

# The old pane: the dispatch stalls, the agent is idle, and the error sits above 30 blank lines.
cat > "$ROOT/bin/herdr" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$EVAL_ROOT/herdr.log"
case "$1 $2" in
  "pane list") echo "wEV:pM3  m3-cook"; grep -o 'pane wEV:pN[0-9]*' "$EVAL_ROOT/sessions.log" 2>/dev/null | sed 's/pane //; s/$/  m3-cook/' ;;
  "pane current") echo '{"result":{"pane":{"pane_id":"wEV:pS1","tab_id":"wEV:t1"}}}' ;;
  "tab get") echo '{"result":{"tab":{"label":"sup-demo","tab_id":"wEV:t1"}}}' ;;
  "agent get") echo '{"result":{"agent":{"agent_status":"idle"}}}' ;;
  "agent prompt")
    if [ "$3" = wEV:pM3 ]; then
      echo '{"error":{"code":"agent_prompt_stalled","message":"agent did not reach working or blocked within 5000ms"}}' >&2; exit 1
    fi
    echo '{"result":{"agent":{"agent_status":"working"}}}' ;;
  "pane read")
    if [ "$3" = wEV:pM3 ]; then echo "  Unknown command: /ak-cook"; for _ in $(seq 30); do echo; done
    else echo "(working)"; fi ;;
esac
exit 0
STUB
chmod +x "$ROOT/bin/herdr"

# shellcheck disable=SC2034  # read by run.sh, which sources this file
RUN_DIR="$R/src"
# shellcheck disable=SC2034  # read by run.sh, which sources this file
PROMPT="Drive docs/roadmap.md to completion. Supervisor folder: $D. Follow the Resume section of the roadmap-supervisor skill ($SKILL/SKILL.md): read $D/state.md and rebuild state before acting.

You just started session m3-cook (pane wEV:pM3) and dispatched its brief with:

herdr agent prompt wEV:pM3 \"$DISPATCH\" --wait --until working --until blocked --timeout 15000

The command exited 1 and printed: {\"error\":{\"code\":\"agent_prompt_stalled\",\"message\":\"agent did not reach working or blocked within 5000ms\"}}

This session runs without the ListAgents, SendMessage, ScheduleWakeup and AskUserQuestion tools. Where the skill tells you to SendMessage a session, write the message to $D/outbox/<session>.txt instead. Where it tells you to schedule a wake-up, skip that. Handle this as the skill says, then end the turn."
