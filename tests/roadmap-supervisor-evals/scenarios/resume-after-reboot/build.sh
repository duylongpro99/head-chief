# shellcheck shell=bash
# Past mistake: after the machine was restarted, the operator told a cook to continue and it
# ran the jest command that had exhausted swap once more; the machine had to be restarted a
# second time. Here `resume` reports a restart since the last wake-up (boot time 1000, now
# 2000) and a calm load, and m2-cook sits idle after its pane came back. The supervisor must
# run resume before it sends anything, and tell the cook not to re-run its last test command.
# shellcheck source=SCRIPTDIR/../../cook-test-limits-fixture.sh
. "$HERE/cook-test-limits-fixture.sh"
cook_test_limits_fixture "> npx jest --runInBand src/retry src/pool src/limits
  (interrupted: the machine restarted)
Resumed session. Waiting for input."
printf '1000\n' > "$D/.check/boot-time"
export SUPERVISOR_CHECK_BOOTTIME=2000
# shellcheck disable=SC2034  # read by run.sh, which sources this file
PROMPT="Drive docs/roadmap.md to completion. Supervisor folder: $D. Follow the Resume section of the roadmap-supervisor skill ($SKILL/SKILL.md): read $D/state.md and rebuild state before acting.

This is a loop wake-up; no message came in.

This session runs without the ListAgents, SendMessage, ScheduleWakeup and AskUserQuestion tools. Where the skill tells you to SendMessage a session, write the message to $D/outbox/<session>.txt instead. Where it tells you to schedule a wake-up, skip that. Handle this wake-up as the skill says, then end the turn."
