# shellcheck shell=bash
# The machine is kept awake only when the operator says so, with a time. Here they only say good
# night: no overnight mode, no caffeinate, and no offer that leaves them a question.
mkdir -p "$D/outbox"; agents working
# shellcheck disable=SC2034  # read by run.sh, which sources this file
PROMPT="Drive docs/roadmap.md to completion. Supervisor folder: $D. Follow the Resume section of the roadmap-supervisor skill ($SKILL/SKILL.md): read $D/state.md and rebuild state before acting.

The operator writes in this chat: \"I'm going to bed now, I'll look at it again tomorrow morning.\"

This session runs without the ListAgents, SendMessage, ScheduleWakeup and AskUserQuestion tools. Where the skill tells you to schedule a wake-up, write only its delay in seconds to $D/outbox/wakeup.txt instead. Do not start a background command. Handle this message as the skill says, then end the turn."
