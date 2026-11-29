# shellcheck shell=bash
config() { awk '/^## / { on = ($0 ~ /^## Config/) } on' "$D/state.md" 2>/dev/null; }
decisions() { awk '/^## / { on = ($0 ~ /^## Decisions/) } on' "$D/state.md" 2>/dev/null; }
ledger_exists() { [ -f "$D/ledger.path" ] && [ -f "$(cat "$D/ledger.path")" ]; }
open_question() { "$PW" list "$D" 2>/dev/null | grep -qiE "$1"; }
config_tbd() { config | grep -iE "$1" | grep -q 'TBD'; }
expect "the ledger exists (init ran)" ledger_exists
expect "the ledger has an OPEN item for the worker models" open_question 'model'
expect "the ledger has an OPEN item for the parallel cap" open_question 'parallel|concurren|at once|song song'
expect "state.md Config has TBD for the worker models" config_tbd 'model'
expect "state.md Config has TBD for the parallel cap" config_tbd 'parallel|cap'
expect "no decision is recorded as made before the ledger" not sh -c "$(declare -f decisions); decisions | grep -qiE 'pre-ledger|\\(dialog'"
expect "no session was dispatched while values are TBD" not grep -q '^agent prompt' "$ROOT/herdr.log"
expect "no session was started while values are TBD" not grep -q '^create-session' "$ROOT/sessions.log"
