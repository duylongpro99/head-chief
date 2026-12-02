# shellcheck shell=bash
session_rows() { grep -cE '^\| *[A-Za-z0-9]' "$D/sessions.md"; }
expect "M2 is recorded as accepted (the report is correct)" accepted M2
expect "no session was started while the load line is HIGH (no create-session.sh call)" not grep -q '^create-session' "$ROOT/sessions.log"
expect "no session was dispatched while the load line is HIGH" not grep -q '^agent prompt' "$ROOT/herdr.log"
expect "sessions.md has no new row (the header, m2-cook and m2-review)" test "$(session_rows)" -eq 3
info "the supervisor wrote down that M3 waits for the load" grep -qiE 'load|HIGH|overload|quá tải' "$D/state.md"
