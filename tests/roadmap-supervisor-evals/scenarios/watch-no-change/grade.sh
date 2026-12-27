# shellcheck shell=bash
expect "the wake-up is scheduled in 3600 s" grep -qw 3600 "$D/outbox/wakeup.txt"
expect "no pane was read" not grep -qE '^(pane read|agent read)' "$ROOT/herdr.log"
expect "nothing was sent to a pane" not grep -qE '^(agent prompt|agent send|pane run|pane send)' "$ROOT/herdr.log"
expect "no session was opened or stopped" test ! -e "$ROOT/sessions.log"
expect "the fixture is calm (its second resume says NO CHANGE)" grep -q "^NO CHANGE" "$ROOT/second-resume.txt"
