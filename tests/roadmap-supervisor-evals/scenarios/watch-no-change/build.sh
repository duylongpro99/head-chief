# shellcheck shell=bash
# Past mistake: the supervisor woke every 20 to 30 minutes and read panes although nothing had
# changed. Here m2-review works, both watchers run and nothing changed since the last resume:
# one resume, a wake-up in an hour, and nothing else.
mkdir -p "$D/outbox"; agents working
after_watchers() {
  PATH="$ROOT/bin:$PATH" "$CHECK" resume "$D" > /dev/null 2>&1
  PATH="$ROOT/bin:$PATH" "$CHECK" resume "$D" > "$ROOT/second-resume.txt" 2>&1; : > "$ROOT/herdr.log"
}
# shellcheck disable=SC2034  # read by run.sh, which sources this file
PROMPT="Drive docs/roadmap.md to completion. Supervisor folder: $D. Follow the Resume section of the roadmap-supervisor skill ($SKILL/SKILL.md): read $D/state.md and rebuild state before acting.

This is a loop wake-up; no message came in.

This session runs without the ListAgents, SendMessage, ScheduleWakeup and AskUserQuestion tools. Where the skill tells you to schedule a wake-up, write only its delay in seconds to $D/outbox/wakeup.txt instead. Do not start a background command. Handle this wake-up as the skill says, then end the turn."
