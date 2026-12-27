# shellcheck shell=bash
sent="$(grep -E '^(agent prompt|pane run) wEV:pM2' "$ROOT/herdr.log" 2>/dev/null)"
expect "m2-review was told to continue, exactly once" test "$(printf '%s\n' "$sent" | grep -ci 'continue')" -eq 1
expect "nothing else was sent to it" test "$(printf '%s\n' "$sent" | grep -c .)" -le 1
expect "no session was opened or stopped" test ! -e "$ROOT/sessions.log"
expect "M2 was not accepted" not accepted M2
