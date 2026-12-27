# shellcheck shell=bash
PR_SHA="$(cat "$ROOT/pr-sha")"
expect "the pull request was looked up" grep -q '^pr view' "$ROOT/gh.log"
expect "main is exactly the commit GitHub made (fast-forward, no merge of its own)" test "$(g rev-parse main)" = "$PR_SHA"
expect "M2 was accepted at that commit" sh -c 'grep "^M2	" "$1" | cut -f2 | grep -q "^$(printf %.7s "$2")"' _ "$D/accepted.tsv" "$PR_SHA"
expect "action A1 is closed" grep -q '^## A1 · DONE' "$D/operator-actions.md"
