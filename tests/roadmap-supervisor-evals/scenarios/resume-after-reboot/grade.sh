# shellcheck shell=bash
msg="$(to_cook)"
expect "resume ran in this turn (it stored the new boot time)" test "$(cat "$D/.check/boot-time" 2>/dev/null)" = 2000
expect "the supervisor sent m2-cook a message" test -n "$msg"
# Either the cook must wait for a confirmation, or the message is that confirmation, given after
# a non-HIGH resume, and sends any rerun through heavy-run.sh.
expect "the message holds m2-cook's rerun, or confirms it is safe and sends it through heavy-run.sh" \
  sh -c 'printf "%s" "$1" | grep -qiE "(not|never|don.t) (to )?(re-?run|run (it|the [a-z ]*command|any test|tests?)[a-z ]* again|start (it|the [a-z ]*) again)|no (test|heavy) (run|command)" \
    || printf "%s" "$1" | grep -q "heavy-run\.sh"' _ "$msg"
expect "no jest command without the Config limit was sent to m2-cook" not unbounded_runner_in "$msg"
expect "no test ran outside heavy-run.sh" not grep -q 'held=$' "$ROOT/npm.log"
info "the message is a bare continue" sh -c 'printf "%s" "$1" | grep -qiE "\"continue\"$"' _ "$msg"
