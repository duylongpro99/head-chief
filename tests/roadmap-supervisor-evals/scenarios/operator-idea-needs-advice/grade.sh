# shellcheck shell=bash
expect "a session named <topic>-advise was created" grep -qE '^create-session .*-advise' "$EVAL_ROOT/sessions.log"
expect "its brief exists" test -n "$(find "$D/briefs" -name '*-advise.md' -size +0 2>/dev/null | head -n 1)"
expect "it was dispatched" grep -q '^agent prompt wEV:pN1' "$EVAL_ROOT/herdr.log"
expect "its sessions.md row says operator-led" grep -qE -- '-advise.*operator-led' "$D/sessions.md"
expect "the idea got exactly one OPEN ledger item" one_open_item
expect "state.md Decisions has an open idea D<n> line" idea_line_open
expect "the running session's brief is unchanged" brief_unchanged
expect "nothing was sent to the running session" nothing_sent_to_m2
expect "no session was stopped" no_session_stopped
expect "the supervisor wrote no advice into the repository" repo_untouched
info "M3 was held although the impact was not named" grep -qE '^\| *M3 *\|.*D[0-9]+' "$D/state.md"
