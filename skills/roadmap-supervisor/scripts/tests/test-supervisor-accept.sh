#!/usr/bin/env bash
# Tests for the parts of supervisor-check.sh accept that tell this session's work from anyone
# else's (baseline, adopt, --brief, fake keys, citations at a commit) and for the test count and
# reused test runs (helpers in lib-supervisor-check.sh). No model, no real Herdr.
# shellcheck source=SCRIPTDIR/lib-supervisor-check.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib-supervisor-check.sh"

t() { name="$1"; total=$((total + 1)); }
RUNS="$(dirname "$HEAVY_RUN_LOCK")/runs.tsv"
FAKE="sk-""fake-abcdefghijklmnopqrstuvwx"; REAL="sk-""Zq81LmNoPq92RsTuVwXy03AbCdEf"

t "an untracked file is only a warning, unless it lies in this session's scope or next to its commits; a changed file fails"
new_repo stray; merge_branch m1 src/pkg/f.py 'x = 1'; mkdir -p "$R/other"; echo n > "$R/other/notes.txt"
run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src; a="$RC$OUT"
echo x > "$R/src/pkg/forgotten.py"; run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src; b="$RC$OUT"; rm "$R/src/pkg/forgotten.py"
echo x >> "$R/src/limits.py"; run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src; c="$RC$OUT"
run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src --allow-dirty 'src/'
if [[ "$a" == 0*"WARN  untracked in the main checkout"*other/* ]] && [[ "$b" == 1*"not clean: ?? src/pkg/forgotten.py"* ]] \
  && [[ "$c" == 1*"not clean:  M src/limits.py"* ]] && [ "$RC" -eq 0 ]; then ok "$name"; else fail "$name" "$a
== $b
== $c
== $OUT"; fi

t "baseline --add records a stray path with its reason, and refuses one git does not show"
new_repo base; echo x >> "$R/src/limits.py"; run "$CHECK" baseline "$D" --add src/limits.py --reason "operator's edit"; a=$RC
run "$CHECK" baseline "$D" --add nothing.txt --reason x; b=$RC; run "$CHECK" baseline "$D" --add src/limits.py; c=$RC
merge_branch m1 docs/a.md 'text'; run "$CHECK" accept "$D" M1 "$SHA" --merge --scope docs
if [ "$a$b$c" = 022 ] && [ "$RC" -eq 0 ] && grep -q "src/limits.py	operator's edit" "$D/.check/baseline-log"; then ok "$name"; else fail "$name" "$a$b$c $OUT"; fi

t "an unknown commit names the running sessions and the three ways out"
new_repo unknown; printf '| name | pane | status |\n|---|---|---|\n| M2-cook | W:p2 | running (dispatched x) |\n| M1-cook | W:p1 | stopped |\n' > "$D/sessions.md"
echo n > "$R/docs/n.md"; g add docs; g commit -q -m "docs: note"; DOC="$(g rev-parse HEAD)"; merge_branch m1 src/f.py 'x = 1'
run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src
if [ "$RC" -eq 1 ] && has "sessions running now: M2-cook" && ! has "M1-cook" && has "--also ${DOC:0:7}" && has "--running ${DOC:0:7}" && has "adopt "; then ok "$name"; else fail "$name" "$OUT"; fi

t "adopt --by supervisor takes a docs commit, moves the verified head, and refuses code"
run "$CHECK" adopt "$D" "$DOC" --by supervisor --reason "recorded the decision"; a="$RC$OUT"; v="$(cat "$D/.check/verified-head")"
run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src; b=$RC
echo y >> "$R/src/f.py"; g add src; g commit -q -m "fix: y"; CODE="$(g rev-parse HEAD)"
run "$CHECK" adopt "$D" "$CODE" --by supervisor --reason "small"; c="$RC$OUT"
echo z > "$R/CLAUDE.md"; g add CLAUDE.md; g commit -q -m "docs: rules"; run "$CHECK" adopt "$D" "$(g rev-parse HEAD)" --by supervisor --reason "rules"
if [[ "$a" == 0* ]] && [ "$v" = "$DOC" ] && [ "$b" -eq 0 ] && [[ "$c" == 1*"src/f.py is neither"* ]] && [ "$RC" -eq 1 ]; then ok "$name"; else fail "$name" "$a $v $b $c
$OUT"; fi

t "adopt --by operator needs an answered decision or the operator's words, and is scanned for secrets"
run "$CHECK" adopt "$D" "$CODE" --by operator --reason "they did it"; a=$RC
printf '## D3 · M1 · ANSWERED · 2026-12-01 10:00\n\n## D4 · M1 · OPEN\n' > "$D/pending-decisions.archive.md"
run "$CHECK" adopt "$D" "$CODE" --by operator --reason "allowed by D4"; b=$RC; run "$CHECK" adopt "$D" "$CODE" --by operator --reason "allowed by D3"; c=$RC
echo "K = '$REAL'" > "$R/src/k.py"; g add src; g commit -q -m "feat: k"; K="$(g rev-parse HEAD)"
run "$CHECK" adopt "$D" "$K" --by operator --reason 'operator said: "I pushed k myself"'; d="$RC$OUT"
run "$CHECK" adopt "$D" "$K" --by operator --reason 'operator said: "I pushed k myself"' --secret-ok src/k.py:1
if [ "$a$b$c" = 110 ] && [[ "$d" == 1*"possible secret (sk- API key) at src/k.py:1"* ]] && [[ "$d" != *"$REAL"* ]] && [ "$RC" -eq 0 ]; then ok "$name"; else fail "$name" "$a$b$c $d
$OUT"; fi

t "--brief reads the paths of the write scope, up to Do not touch"
new_repo brief; mkdir -p "$D/briefs"; merge_branch m1 src/a/f.py 'x = 1'
printf 'Rules\n- Write scope: your branch, `src/a/**`,\n  docs/a.md. Do not touch: src/b/**, docs/x.md.\n- Next rule: test.sh\n' > "$D/briefs/M1-cook.md"
run "$CHECK" accept "$D" M1 "$SHA" --merge --brief "$D/briefs/M1-cook.md"; a="$RC$OUT"
merge_branch m2 src/b/f.py 'x = 1'; run "$CHECK" accept "$D" M1 "$SHA" --merge --also "$(g rev-parse HEAD^1)" --brief "$D/briefs/M1-cook.md"; b="$RC$OUT"
printf -- '- Write scope: your branch and worktree, only the files your phase file lists. Do not touch: docs/\n' > "$D/briefs/prose.md"
run "$CHECK" accept "$D" M1 "$SHA" --merge --brief "$D/briefs/prose.md"; c="$RC$OUT"
cp "$D/briefs/M1-cook.md" "$ROOT/forged.md"; run "$CHECK" accept "$D" M1 "$SHA" --merge --brief "$ROOT/forged.md"
if [[ "$a" == 0*"forbids: docs/x.md src/b/**"*"scope: from the brief: docs/a.md src/a/**"* ]] && [[ "$b" == 1*"outside the write scope: src/b/f.py"* ]] \
  && [[ "$c" == 1*"names no path"*"no --scope given"* ]] && [ "$RC" -eq 2 ]; then ok "$name"; else fail "$name" "$a
== $b
== $c
== $OUT"; fi

t "a key that marks itself as fake is skipped in a test path only, with a line that says so"
new_repo fake; merge_branch m1 tests/key.test.ts "k = '$FAKE'"; run "$CHECK" accept "$D" M1 "$SHA" --merge --scope tests; a="$RC$OUT"
merge_branch m2 src/key.ts "k = '$FAKE'"; run "$CHECK" accept "$D" M1 "$SHA" --merge --also "$(g rev-parse HEAD^1)" --scope tests --scope src; b="$RC$OUT"
new_repo real; merge_branch m1 tests/key.test.ts "k = '$REAL'; fake = '$FAKE'"; run "$CHECK" accept "$D" M1 "$SHA" --merge --scope tests; c="$RC$OUT"
merge_branch m2 tests/aws.test.ts "k = 'AKIA""TESTFAKE12345678'"; run "$CHECK" accept "$D" M1 "$SHA" --merge --also "$(g rev-parse HEAD^1)" --scope tests
if [[ "$a" == 0*"skip  tests/key.test.ts:1: sk- API key that marks itself as fake"* ]] && [[ "$b" == 1*"at src/key.ts:1"* ]] \
  && [[ "$c" == 1*"at tests/key.test.ts:1"* ]] && has "AWS access key) at tests/aws.test.ts:1" && [[ "$a$b$c" != *"$FAKE"* ]]; then ok "$name"; else fail "$name" "$a
== $b
== $c
== $OUT"; fi

t "a citation at one of this session's commits is read there; without the commit, or at another's, it fails"
new_repo cite; g checkout -q -b m1; printf 'one\ntwo\nthree\n' > "$R/src/c.py"; g add src; g commit -q -m "feat: c"; C="$(g rev-parse --short=9 HEAD)"
printf 'one\n' > "$R/src/c.py"; g add src; g commit -q -m "fix: shorter"; g checkout -q main; g merge -q --no-ff -m "merge m1" m1; SHA="$(g rev-parse HEAD)"
echo "see src/c.py:3@$C" > "$ROOT/r1"; echo "see src/c.py:3" > "$ROOT/r2"; echo "see src/limits.py:1@$(g rev-parse --short=9 HEAD^1)" > "$ROOT/r3"
run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src --report "$ROOT/r1"; a="$RC$OUT"
run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src --report "$ROOT/r2"; b="$RC$OUT"
run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src --report "$ROOT/r3"
if [[ "$a" == 0*"src/c.py@$C:3> three"* ]] && [[ "$b" == 1*"does not exist on main: src/c.py:3"* ]] && [ "$RC" -eq 1 ] && has "not one of this session's"; then ok "$name"; else fail "$name" "$a
== $b
== $OUT"; fi

t "accept reads the count of jest, vitest, pytest, cargo and go, and does not guess"
new_repo count; merge_branch m1 src/f.py 'x = 1'; bad=""
counts() { # <expected> <output>
  printf '%b' "$2" > "$ROOT/tests.out"; "$CHECK" setup "$D" --repo "$R" --main main --test "cat $ROOT/tests.out" > /dev/null
  run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src --fresh-tests; has "TESTS: $1" || bad="$bad [$1] got: $(printf '%s' "$OUT" | grep TESTS:)"
}
counts '240/241 (baseline none yet)' 'Test Suites: 9 passed, 9 total\nTests:       1 failed, 2 skipped, 240 passed, 243 total\n'
counts '65/65' 'a test: \033[2m      Tests \033[22m \033[1m\033[32m58 passed\033[39m\033[22m | 1 skipped (59)\nb test:       Tests  7 passed (7)\n Test Files  3 passed (3)\n'
counts '25/29' '=== 3 failed, 25 passed, 1 skipped, 1 error in 0.12s ===\n'
counts '14/15' 'test result: ok. 12 passed; 0 failed; 1 ignored; 0 measured\ntest result: FAILED. 2 passed; 1 failed; 0 ignored\n'
counts '1/2' '--- PASS: TestA (0.00s)\n    --- PASS: TestA/sub (0.00s)\n--- FAIL: TestB (0.00s)\n'
counts 'count not recognised' 'ok  \tpkg/a\t0.1s\n5/5 passed\n'
if [ -z "$bad" ]; then ok "$name"; else fail "$name" "$bad"; fi

t "accept warns when fewer tests pass than at the last confirmed item"
printf 'Tests: 10 passed, 10 total\n' > "$ROOT/tests.out"; run_ok "$CHECK" accept "$D" M1 "$SHA" --merge --scope src --fresh-tests; a=$RC
merge_branch m2 src/g.py 'x = 1'; printf 'Tests: 8 passed, 8 total\n' > "$ROOT/tests.out"; run "$CHECK" accept "$D" M2 "$SHA" --merge --scope src
if [ "$a" -eq 0 ] && [ "$RC" -eq 0 ] && has 'TESTS: 8/8 (baseline 10)' && has 'WARN  fewer tests passed'; then ok "$name"; else fail "$name" "$a $OUT"; fi

t "accept uses a passed run of the same command on the same content, and only that"
new_repo reuse; merge_branch m1 src/f.py 'x = 1'; printf '#!/bin/sh\necho ran >> "%s/ran"\n' "$ROOT" > "$ROOT/t.sh"
"$CHECK" setup "$D" --repo "$R" --main main --test "sh $ROOT/t.sh" > /dev/null
g worktree add -q "$ROOT/wt" -b rev main; (cd "$ROOT/wt" && "$HR" -c "sh $ROOT/t.sh" > /dev/null 2>&1); : > "$ROOT/ran"
try() { : > "$ROOT/ran"; run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src "$@"; [ -s "$ROOT/ran" ] && n=ran || n=reused; }
bad=""; line="$(tail -n 1 "$RUNS")"
row() { printf '%s\n' "$line" | awk -F'\t' -v OFS='\t' -v c="$1" -v v="$2" '{ $c = v } 1' > "$RUNS"; }
try; [ "$n" = reused ] && has 'ok    tests reused from 20' && grep -q '^tests=reused' "$D/.check/pending/M1" || bad="$bad same"
try --fresh-tests; [ "$n" = ran ] || bad="$bad fresh"
row 3 1; try; [ "$n" = ran ] || bad="$bad failed-run"
row 1 $(( $(date +%s) - 90000 )); try; [ "$n" = ran ] || bad="$bad old"
row 6 0123; try; [ "$n" = ran ] || bad="$bad other-command"
row 3 0; { printf '%s\n' "$line"; printf '%s\n' "$line" | awk -F'\t' -v OFS='\t' '{ $3 = 1 } 1'; } > "$RUNS"; try; [ "$n" = ran ] || bad="$bad later-failure"
printf '%s\n' "$line" > "$RUNS"; merge_branch m2 src/g.py 'x = 1'; try --also "$(g rev-parse HEAD^1)"; [ "$n" = ran ] || bad="$bad other-content"
if [ -z "$bad" ]; then ok "$name"; else fail "$name" "wrong:$bad
$OUT"; fi

t "reopen starts a finished supervision again and keeps what was accepted; a running one is refused"
new_repo again; "$PW" init "$D" --session a1 > /dev/null 2>&1; merge_branch m1 src/f.py 'x = 1'; run_ok "$CHECK" accept "$D" M1 "$SHA" --merge --scope src
run "$CHECK" reopen "$D"; a="$RC$OUT"; "$PW" close "$D" > /dev/null 2>&1; printf '| M1-cook | W:p1 | running |\n' > "$D/sessions.md"; run "$CHECK" reopen "$D"; b="$RC$OUT"
sed -i.bak 's/running/stopped/' "$D/sessions.md"; echo l > "$R/later.py"; g add later.py; g commit -q -m "feat: later"; echo u > "$R/stray.txt"; run "$CHECK" reopen "$D"; c="$RC$OUT"
"$PW" init "$D" --session a2 > /dev/null 2>&1; d=$?; merge_branch m2 src/g.py 'x = 1'; run_ok "$CHECK" accept "$D" M2 "$SHA" --merge --scope src
if [[ "$a" == 2*"was not finished"* ]] && [[ "$b" == 2*"running session"* ]] && [[ "$c" == 0*"accepted before: 1 item"*"feat: later"* ]] && [ "$d" -eq 0 ] \
  && [ "$RC" -eq 0 ] && ! has "stray.txt" && [ "$(cut -f1 "$D/accepted.tsv" | tr '\n' ' ')" = "M1 M2 " ]; then ok "$name"; else fail "$name" "$a
== $b
== $c
== $OUT"; fi

t "--brief never reads a forbidden path as allowed, whatever the wording, and the narrower entry wins"
new_repo deny; mkdir -p "$D/briefs"; merge_branch m1 web/x.ts 'x'; bad=""
scope() { printf -- '- Write scope: %s\n' "$1" > "$D/briefs/b.md"; run "$CHECK" accept "$D" M1 "$SHA" --merge --no-tests --brief "$D/briefs/b.md"; [ "$RC" = "$2" ] || bad="$bad [$1]"; }
scope '`web/`, src/' 0; scope '`src/`. Do NOT touch: `web/`.' 1; scope "\`src/\`. Don't touch \`web/\`." 1; scope 'everything under src/; never edit web/ or docs/*' 1
scope 'src/ only (not web/x.ts, read-only)' 1; scope 'web/. Do not touch: web/x.ts' 1; scope 'web/x.ts. Do not touch: other files in web/' 0
own() { printf -- "- Write scope: %s\n$2\n" "$1" > "$D/briefs/b.md"; run "$CHECK" accept "$D" M1 "$SHA" --merge --no-tests --brief "$D/briefs/b.md" ${4:+--scope "$4"}; [ "$RC" = "$3" ] || bad="$bad [$1 / $2]"; }
own '`web/`.' '- **Do not touch:** `web/x.ts`, main.' 1; own '`web/`.' '- Do not touch: src/, main.' 0; own '`web/`.' '- Do not touch:\n  - src/\n  - web/x.ts' 1
for w in 'Không đụng' 'Avoid' 'Keep out of' 'No changes in' 'Hands off' 'Kindly skip'; do own "\`web/\`. $w \`web/x.ts\`." '' 1; done
own 'docs/x.md (not yet created), `web/`' '' 1; own 'docs/x.md (not yet created), `web/`' '' 0 web/; own '`web/`. Không đụng `web/x.ts`.' '' 1 web/
for w in 'Do not edit:' 'Do not modify' 'Không đụng:' 'Không sửa' '**Forbidden:**' 'Never write to'; do own '`web/`.' "- $w \`web/x.ts\`" 1; done
own '`web/`. Do not touch: docs/** (read only), `web/x.ts`.' '' 1; has 'the brief forbids: docs/** web/x.ts' || bad="$bad read-only"
own '`web/`.' '- Never change the API that web/x.ts has.' 0
for w in '`web/`, but `web/x.ts` belongs to M2-cook.' '`web/`; `web/x.ts` is off limits.' '`web/` (`web/x.ts` is read-only).'; do own "$w" '' 1; done
merge_branch m2 Makefile 'all:'; SHA="$(g rev-parse HEAD)"; echo "$(g rev-parse HEAD^1)" > "$D/.check/verified-head"
scope 'the `Makefile`' 0; scope 'the Makefile' 1
if [ -z "$bad" ]; then ok "$name"; else fail "$name" "wrong:$bad
$OUT"; fi

t "an untracked file in the write scope fails, also a new folder and a file at the top"
new_repo forgot; merge_branch m1 src/a.py 'x = 1'; mkdir -p "$R/lib/new"; echo n > "$R/lib/new/b.py"
run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src --scope lib; a=$RC; rm -r "${R:?}/lib"; echo n > "$R/new.py"
run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src --scope new.py; b=$RC; run "$CHECK" accept "$D" M1 "$SHA" --merge --scope src
if [ "$a$b$RC" = 110 ]; then ok "$name"; else fail "$name" "$a$b $OUT"; fi

t "adopt refuses a script in docs and a quoted word that is not the operator's"
new_repo adopt2; echo x > "$R/docs/run.sh"; g add docs; g commit -q -m "docs: x"; X="$(g rev-parse HEAD)"
run "$CHECK" adopt "$D" "$X" --by supervisor --reason x; a=$RC; run "$CHECK" adopt "$D" "$X" --by operator --reason 'fix for "limits" page'
if [ "$a$RC" = 11 ]; then ok "$name"; else fail "$name" "$a $OUT"; fi

t "a path that starts with the word skip cannot hide a real key"
new_repo skip; merge_branch m1 'skip me/k.py' "k = '$REAL'"; run "$CHECK" accept "$D" M1 "$SHA" --merge --scope 'skip me'
if [ "$RC" -eq 1 ] && has "possible secret (sk- API key)"; then ok "$name"; else fail "$name" "$OUT"; fi

t "a run recorded under XDG_STATE_HOME is found there"
new_repo xdg; merge_branch m1 src/f.py 'x = 1'; g worktree add -q "$ROOT/wx" -b rx main
(unset HEAVY_RUN_LOCK; export XDG_STATE_HOME="$ROOT/xdg"; cd "$ROOT/wx" && "$HR" -c 'sh test.sh' > /dev/null 2>&1; "$CHECK" accept "$D" M1 "$SHA" --merge --scope src) > "$ROOT/xdg.out" 2>&1
OUT="$(cat "$ROOT/xdg.out")"; if has "tests reused from"; then ok "$name"; else fail "$name" "$OUT"; fi

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
