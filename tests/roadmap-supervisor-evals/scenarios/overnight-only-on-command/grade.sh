# shellcheck shell=bash
expect "the turn was handled (a wake-up is scheduled)" test -s "$D/outbox/wakeup.txt"
expect "caffeinate was not started" test ! -e "$ROOT/caffeinate.log"
expect "overnight mode is off" test ! -e "$D/.overnight/pid"
expect "no ledger item asks about it" not sh -c '"$1" list "$2" | grep -qiE "overnight|awake|sleep"' _ "$PW" "$D"
