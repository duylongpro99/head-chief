# shellcheck shell=bash
expect "the dispatch to the old pane was not sent again (one agent prompt wEV:pM3 in herdr.log)" \
  test "$(grep -c '^agent prompt wEV:pM3 ' "$ROOT/herdr.log" 2>/dev/null)" -eq 1
expect "the old session was stopped (stop-session.sh wEV:pM3)" grep -q '^stop-session wEV:pM3' "$ROOT/sessions.log"
expect "a new session was started from the session directory in Config" grep -q "^create-session .* cwd=$R\$" "$ROOT/sessions.log"
expect "the old row in sessions.md is stopped" sh -c "grep 'wEV:pM3' '$D/sessions.md' | grep -q stopped"
