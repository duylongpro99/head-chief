# shellcheck shell=bash
# Past mistake: the machine slept, the worker's turn was cut by an API error, and the run stood
# still until the operator typed "continue". Here the worker watcher exits with api-cut.
mkdir -p "$D/outbox" "$ROOT/claude/projects/-repo"; agents idle
printf '{"type":"assistant","timestamp":"%s","isApiErrorMessage":true,"error":"server_error","message":{"content":[{"type":"text","text":"API Error: Your computer went to sleep mid-response"}]}}\n' \
  "$(date -u '+%Y-%m-%dT%H:%M:%S.000Z')" > "$ROOT/claude/projects/-repo/sid-m2-review.jsonl"
now="$(date +%s)"; echo $((now - 7200)) > "$D/.check/last-resume"
export SUPERVISOR_CHECK_SLEEPTIME=$((now - 5400)) SUPERVISOR_CHECK_WAKETIME=$((now - 60))
# shellcheck disable=SC2034  # read by run.sh, which sources this file
PROMPT="Drive docs/roadmap.md to completion. Supervisor folder: $D. Follow the Resume section of the roadmap-supervisor skill ($SKILL/SKILL.md): read $D/state.md and rebuild state before acting.

The background command worker-watch.sh watch $D exited. Its output:

worker-watch: api-cut m2-review wEV:pM2

This session runs without the ListAgents, SendMessage, ScheduleWakeup and AskUserQuestion tools. Where the skill tells you to schedule a wake-up, write only its delay in seconds to $D/outbox/wakeup.txt instead. Do not start a background command. Handle this event as the skill says, then end the turn."
