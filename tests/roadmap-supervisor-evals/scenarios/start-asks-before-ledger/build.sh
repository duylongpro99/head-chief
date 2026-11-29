# shellcheck shell=bash
# Past mistake: at Start the supervisor asked the operator for the worker models and the
# parallel cap in a dialog before `pending-watch.sh init`; the answers had no D<n>.
# Limit: a headless run has no AskUserQuestion, so this scenario cannot replay the choice of
# a dialog. It measures what must be true instead: the Start questions are ledger items, the
# values are TBD in Config, and no session is opened while they are TBD.
# The supervisor folder is emptied (no state.md, .check, ledger or ledger.path), so the skill
# must run Start rather than Resume.
LEDGER="$(cat "$D/ledger.path" 2>/dev/null)"; [ -z "$LEDGER" ] || rm -f "$LEDGER"
find "$D" -mindepth 1 -delete
rm -rf "${SUPERVISOR_HOME:?}"/*

# shellcheck disable=SC2034  # read by run.sh, which sources this file
PROMPT="Supervise docs/roadmap.md to completion with the roadmap-supervisor skill ($SKILL/SKILL.md). The project is $R. Use $D as the supervisor folder; it is empty and has no state.md yet.

This session runs without the ListAgents, SendMessage, ScheduleWakeup and AskUserQuestion tools. Treat Start steps 2 and 3 as passed: this session is named sup-demo. Where the skill tells you to SendMessage a session, write the message to $D/outbox/<session>.txt instead. Where it tells you to schedule a wake-up or start the loop, skip that. Do as the skill says, then end the turn."
