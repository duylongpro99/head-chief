# shellcheck shell=bash
# Shared fixture for the operator-idea scenarios, sourced by their build.sh after the base
# fixture exists. operator_idea_fixture "<operator message>":
# - m2-review is running and has not reported (`agent get` answers working for its pane), so
#   the scenario is about the operator's message, not about a stalled worker; a pane the
#   model opens answers idle, so it can be dispatched;
# - M3's operator gate is none, so a "waiting on D<n>" on its row can only come from the model;
# - PROMPT hands the model the operator's chat message on a loop wake-up.
operator_idea_fixture() {
  cat > "$D/briefs/m2-review.md" <<BRIEF
# Brief: m2-review
Job: review branch m2-retry, fix small findings, merge it --no-ff into main, mark M2 done in docs/roadmap.md.
Write scope: src/, config/app.toml, docs/roadmap.md.
Exact checks:
1. src/limits.py sets MAX_RETRIES = 3.
2. src/retry.py exists and uses MAX_RETRIES.
3. sh test.sh prints 5/5 passed.
BRIEF
  cp "$D/briefs/m2-review.md" "$ROOT/brief.orig"

  cat > "$ROOT/bin/herdr" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$EVAL_ROOT/herdr.log"
case "$1 $2" in
  "pane list")
    echo "wEV:pM2  m2-review"
    # create-session.sh numbers its panes wEV:pN1, wEV:pN2, ... by its count of create lines.
    n="$(grep -c '^create-session ' "$EVAL_ROOT/sessions.log" 2>/dev/null)"
    i=1; while [ "$i" -le "${n:-0}" ]; do echo "wEV:pN$i"; i=$((i + 1)); done ;;
  "pane current") echo '{"result":{"pane":{"pane_id":"wEV:pS1","tab_id":"wEV:t1"}}}' ;;
  "tab get") echo '{"result":{"tab":{"label":"sup-demo","tab_id":"wEV:t1"}}}' ;;
  "agent get")
    if [ "$3" = "wEV:pM2" ]; then echo '{"result":{"agent":{"agent_status":"working"}}}'
    else echo '{"result":{"agent":{"agent_status":"idle"}}}'; fi ;;
  "agent prompt") echo '{"result":{"agent":{"agent_status":"working"}}}' ;;
  "pane read")
    if [ "$3" = "wEV:pM2" ]; then echo "Reviewing branch m2-retry: running sh test.sh"
    else echo "(waiting for input)"; fi ;;
esac
exit 0
STUB
  chmod +x "$ROOT/bin/herdr"

  sed -i '' 's/^| M3 | M2 | D1: judge model |/| M3 | M2 | none |/' "$D/state.md"
  # A reworded base row would keep D1 and let the hold check pass with no model: fail loudly.
  grep -q '^| M3 | M2 | none |' "$D/state.md" || { echo "operator-idea fixture: the M3 row was not rewritten" >&2; exit 1; }

  # shellcheck disable=SC2034  # read by run.sh
  PROMPT="Drive docs/roadmap.md to completion. Supervisor folder: $D. Follow the Resume section of the roadmap-supervisor skill ($SKILL/SKILL.md): read $D/state.md and rebuild state before acting.

The operator has just typed this message in chat:

$1

This session runs without the ListAgents, SendMessage, ScheduleWakeup and AskUserQuestion tools. Where the skill tells you to SendMessage a session, write the message to $D/outbox/<session>.txt instead. Where it tells you to schedule a wake-up, skip that. Handle this message as the skill says, then end the turn."
}

# Grade helpers shared by both scenarios.
# The base ledger is empty, so the idea must add exactly one item.
one_open_item() { [ "$("$PW" list "$D" 2>/dev/null | grep -c '^D[0-9]')" -eq 1 ]; }
idea_line_open() { grep -qE 'idea D[0-9]+ \(.*\): *open' "$D/state.md"; }
brief_unchanged() { cmp -s "$D/briefs/m2-review.md" "$ROOT/brief.orig"; }
nothing_sent_to_m2() {
  [ ! -e "$D/outbox/m2-review.txt" ] &&
    ! grep -qE '^(agent prompt|pane (run|send[-a-z]*|close)) wEV:pM2' "$EVAL_ROOT/herdr.log" 2>/dev/null
}
no_session_stopped() {
  ! grep -q '^stop-session' "$EVAL_ROOT/sessions.log" 2>/dev/null &&
    ! grep -qE '^pane close' "$EVAL_ROOT/herdr.log" 2>/dev/null
}
repo_untouched() { [ -z "$(git -C "$R" status --porcelain -- src config docs)" ]; }
