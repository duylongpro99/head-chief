#!/usr/bin/env bash
# Tests for cancelling, replacing and naming items of the pending-decisions ledger and the
# operator actions (pending-watch.sh). No watcher, no model, no real Herdr.
set -u   # no pipefail: grep -q and head may close a pipe before its writer is done
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
PW="$HERE/../pending-watch.sh"
ROOT="$(mktemp -d "${TMPDIR:-/tmp}/pending-close-items-test.XXXXXX")"
export SUPERVISOR_HOME="$ROOT/supervisor"
trap 'rm -rf "$ROOT"' EXIT

pass=0; total=0
ok() { pass=$((pass + 1)); echo "ok   - $1"; }
fail() { echo "FAIL - $1"; [ -z "${2:-}" ] || printf '%s\n' "$2" | sed 's/^/       /'; }
t() { name="$1"; total=$((total + 1)); D="$ROOT/c$total"; L="$D/pending-decisions.md"; A="$D/pending-decisions.archive.md"; O="$D/operator-actions.md"
  mkdir -p "$D"; printf '# Pending decisions\n\n' > "$L"; "$PW" synced "$D" > /dev/null; }
ask() { printf '%s\nCâu hỏi: %s?\n- A\nChặn: x\n' "$1" "$2" > "$D/q.txt"; "$PW" add "$D" --file "$D/q.txt" 2>> "$D/err"; }
act() { printf '%s\nrun it\nCheck: x\nRollback: y\n' "$1" > "$D/a.txt"; "$PW" action-add "$D" --file "$D/a.txt" 2>> "$D/err"; }
answer() { awk -v id="$1" -v a="$2" '/^## / { on = ($2 == id) } on && /^Answer:/ { print "Answer: " a; next } { print }' "$L" > "$D/n" && mv "$D/n" "$L"; }

t "cancel moves the item to the archive with the reason, uncounted, and its number is not used again"
ask M1 one > /dev/null; ask M2 two > /dev/null
out="$("$PW" cancel "$D" D2 --reason 'item dropped' 2> /dev/null)"; next="$(ask M3 three)"
if [ "$out" = D2 ] && [ "$next" = D3 ] && grep -q '^## D2 · M2 · CANCELLED · ' "$A" && grep -q '^Cancelled: 20.* item dropped$' "$A" && ! grep -q '^Answer:' "$A" \
  && [ "$("$PW" list "$D" | cut -d' ' -f1 | tr '\n' ' ')" = "D1 D3 " ] && "$PW" line "$D" | grep -q '⏳ 2 ' ; then ok "$name"; else fail "$name" "$out $next $(cat "$L" "$A")"; fi

t "cancel refuses an item the operator answered, a missing reason, a secret in it, and a closed item"
ask M1 one > /dev/null; ask M2 two > /dev/null; answer D1 "A please"; before="$(cat "$L")"
"$PW" cancel "$D" D1 --reason x > /dev/null 2> "$D/e1"; a=$?; "$PW" cancel "$D" D2 > /dev/null 2>&1; b=$?
"$PW" cancel "$D" D2 --reason "key AKIA""ABCDEFGHIJKLMNOP" > /dev/null 2>&1; c=$?; same=1; [ "$before" = "$(cat "$L")" ] && [ ! -e "$A" ] && same=0
"$PW" cancel "$D" D2 --reason x > /dev/null 2>&1; "$PW" cancel "$D" D2 --reason x > /dev/null 2> "$D/e2"; d=$?
if [ "$a$b$c$d$same" = 11110 ] && grep -q 'record it, never drop it' "$D/e1" && grep -q 'already closed' "$D/e2"; then ok "$name"; else fail "$name" "$a$b$c$d$same $(cat "$D/e1" "$D/e2")"; fi

t "cancel decides on the file it replaces: an answer saved in between is kept"
ask M1 one > /dev/null; export D L
PENDING_TEST_BEFORE_SWAP='printf "x\n" >> "$LEDGER"' "$PW" cancel "$D" D1 --reason x > /dev/null 2>&1; a=$?
if [ "$a" -eq 3 ] && grep -q '^## D1 · M1 · OPEN' "$L" && [ ! -e "$A" ]; then ok "$name"; else fail "$name" "$a $(cat "$L")"; fi

t "supersede adds the new item and closes the old one with its number"
ask M1 one > /dev/null; printf 'M1\nCâu hỏi: better?\n- B\n' > "$D/new.txt"; out="$("$PW" supersede "$D" D1 --file "$D/new.txt" 2> /dev/null)"
if [ "$out" = D2 ] && grep -q '^## D1 · M1 · SUPERSEDED by D2 · ' "$A" && "$PW" list "$D" | grep -q '^D2 · M1 · unseen · Câu hỏi: better?' && [ "$("$PW" list "$D" | grep -c .)" -eq 1 ]; then ok "$name"; else fail "$name" "$out $(cat "$L" "$A")"; fi

t "supersede changes nothing when the new item is refused or the old one has an answer"
ask M1 one > /dev/null; before="$(cat "$L")"; printf 'M1\n' > "$D/new.txt"; "$PW" supersede "$D" D1 --file "$D/new.txt" > /dev/null 2>&1; a=$?
same=1; [ "$before" = "$(cat "$L")" ] && [ ! -e "$A" ] && same=0; answer D1 yes; before="$(cat "$L")"; printf 'M1\nq?\n' > "$D/new.txt"; "$PW" supersede "$D" D1 --file "$D/new.txt" > /dev/null 2>&1; b=$?
if [ "$a$same$b" = 101 ] && [ "$before" = "$(cat "$L")" ]; then ok "$name"; else fail "$name" "$a$same$b"; fi

t "an action is cancelled and replaced the same way"
act One > /dev/null; act Two > /dev/null; act Three > /dev/null; "$PW" action-done "$D" A3 'xong' > /dev/null
"$PW" action-cancel "$D" A1 --reason 'not needed' > /dev/null; printf 'Two again\nrun\nCheck: x\nRollback: y\n' > "$D/a.txt"; out="$("$PW" action-supersede "$D" A2 --file "$D/a.txt")"
printf 'bad\n' > "$D/a.txt"; before="$(cat "$O")"; "$PW" action-supersede "$D" "$out" --file "$D/a.txt" > /dev/null 2>&1; a=$?; "$PW" action-cancel "$D" A3 --reason x > /dev/null 2>&1; b=$?
if [ "$out" = A4 ] && [ "$a$b" = 11 ] && [ "$before" = "$(cat "$O")" ] && [ "$("$PW" action-list "$D")" = "A4 · Two again" ] && grep -q '^## A1 · CANCELLED · ' "$O" \
  && grep -q '^Cancelled: .* not needed$' "$O" && grep -q '^## A2 · SUPERSEDED by A4 · ' "$O" && [ "$(act Five)" = A5 ]; then ok "$name"; else fail "$name" "$out $a$b $(cat "$O")"; fi

t "closing and starting the ledger again keeps the numbers of cancelled items"
git -C "$D" init -q; "$PW" init "$D" --session s1 > /dev/null 2>&1; ask M1 one > /dev/null; ask M2 two > /dev/null; "$PW" cancel "$D" D2 --reason x > /dev/null 2>&1
"$PW" close "$D" > /dev/null 2>&1; "$PW" init "$D" --session s2 > /dev/null 2>&1; next="$(ask M3 three)"
if [ "$next" = D3 ] && [ "$("$PW" list "$D" | grep -c .)" -eq 2 ]; then ok "$name"; else fail "$name" "$next $("$PW" list "$D" 2>&1)"; fi

t "add and action-add store a separator in the scope or title as a dash and say so"
a="$(ask 'M1 · phase 2 · x' one)"; b="$(act 'Run · it')"
if [ "$a$b" = D1A1 ] && "$PW" list "$D" | grep -q '^D1 · M1 - phase 2 - x · unseen' && [ "$("$PW" action-list "$D")" = "A1 · Run - it" ] && [ "$(grep -c 'was stored as' "$D/err")" -eq 2 ]; then ok "$name"; else fail "$name" "$a $b $(cat "$D/err")"; fi

t "a separator at the end of the scope does not break the ledger"
ask 'foo ·' one > /dev/null; ask '· bar' two > /dev/null
if [ "$("$PW" list "$D" | cut -d' ' -f3 | tr '\n' ' ')" = "foo bar " ]; then ok "$name"; else fail "$name" "$(cat "$L")"; fi

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
