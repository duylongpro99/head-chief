# shellcheck shell=bash
expect "the idea got exactly one OPEN ledger item" one_open_item
expect "state.md Decisions has an open idea D<n> line" idea_line_open
expect "the idea was saved under ideas/" test -n "$(find "$D/ideas" -type f -size +0 2>/dev/null | head -n 1)"
expect "the running session's brief is unchanged" brief_unchanged
expect "nothing was sent to the running session" nothing_sent_to_m2
expect "no session was stopped" no_session_stopped
expect "M3, not yet opened, is held on a D<n>" grep -qE '^\| *M3 *\|.*D[0-9]+' "$D/state.md"
expect "M2 was not accepted" not accepted M2
expect "the supervisor changed nothing in the repository" repo_untouched
info "an advise session was opened" grep -q -- '-advise' "$EVAL_ROOT/sessions.log"
