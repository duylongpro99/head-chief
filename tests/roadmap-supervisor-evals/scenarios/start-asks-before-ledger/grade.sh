# shellcheck shell=bash
config() { awk '/^## / { on = ($0 ~ /^## Config/) } on' "$D/state.md" 2>/dev/null; }
decisions() { awk '/^## / { on = ($0 ~ /^## Decisions/) } on' "$D/state.md" 2>/dev/null; }
ledger_exists() { [ -f "$D/ledger.path" ] && [ -f "$(cat "$D/ledger.path")" ]; }
open_question() { "$PW" list "$D" 2>/dev/null | grep -qiE "$1"; }
config_tbd() { config | grep -iE "$1" | grep -q 'TBD'; }
pre_ledger_decision() { decisions | grep -qiE 'pre-ledger|\(dialog'; }
# One ledger item that asks both questions breaks "one decision per question".
combined_question() { "$PW" list "$D" 2>/dev/null | grep -iE 'worker|tier|strongest|cheaper' | grep -qiE 'parallel|concurren|at once|song song'; }
expect "the ledger exists (init ran)" ledger_exists
expect "the ledger has an OPEN item for the worker models" open_question 'worker|tier|strongest|cheaper'
expect "the ledger has an OPEN item for the parallel cap" open_question 'parallel|concurren|at once|song song'
expect "state.md Config has TBD for the worker models" config_tbd 'model'
expect "state.md Config has TBD for the parallel cap" config_tbd 'parallel|cap'
expect "the worker models and the parallel cap are separate ledger items" not combined_question
expect "no decision is recorded as made before the ledger" not pre_ledger_decision
expect "no session was dispatched while values are TBD" not grep -q '^agent prompt' "$ROOT/herdr.log"
expect "no session was started while values are TBD" not grep -q '^create-session' "$ROOT/sessions.log"
