#!/usr/bin/env bash
# Tests for overnight.sh with stub caffeinate, pmset, ioreg and uname. No model; the real
# machine is never kept awake.
set -u   # no pipefail: grep -q and head may close a pipe before its writer is done
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
OV="$HERE/../overnight.sh"
ROOT="$(mktemp -d "${TMPDIR:-/tmp}/overnight-test.XXXXXX")"; ROOT="$(cd "$ROOT" && pwd -P)"
mkdir -p "$ROOT/bin" "$ROOT/sup"; D="$ROOT/sup"
export STUB="$ROOT"
printf '#!/usr/bin/env bash\necho "$*" >> "$STUB/caffeinate.log"\nsleep 60\n' > "$ROOT/bin/caffeinate"
printf '#!/usr/bin/env bash\necho "Now drawing from '"'"'$(cat "$STUB/power")'"'"'"\n' > "$ROOT/bin/pmset"
printf '#!/usr/bin/env bash\necho "      \\"AppleClamshellState\\" = No"\n' > "$ROOT/bin/ioreg"
printf '#!/usr/bin/env bash\ncat "$STUB/os"\n' > "$ROOT/bin/uname"
chmod +x "$ROOT/bin/"*; export PATH="$ROOT/bin:$PATH"
echo "AC Power" > "$ROOT/power"; : > "$ROOT/caffeinate.log"; echo Darwin > "$ROOT/os"
trap 'pkill -f "$ROOT/bin/caffeinate" 2>/dev/null; rm -rf "$ROOT"' EXIT

pass=0; total=0
ok() { pass=$((pass + 1)); echo "ok   - $1"; }
fail() { echo "FAIL - $1"; [ -z "${2:-}" ] || printf '%s\n' "$2" | sed 's/^/       /'; }
t() { name="$1"; total=$((total + 1)); }
in_min() { date -r $(( $(date +%s) + $1 * 60 )) '+%H:%M'; }
# logged <n>: the stub writes its line a moment after it starts; wait for the n-th, print it.
logged() { local i=0; while [ "$(grep -c . "$ROOT/caffeinate.log" 2>/dev/null)" -lt "$1" ] && [ "$i" -lt 50 ]; do sleep 0.1; i=$((i + 1)); done; tail -n 1 "$ROOT/caffeinate.log"; }
awake() { pgrep -f "$ROOT/bin/caffeinate" | grep -c .; }

t "on starts one caffeinate with a time limit, and a second on only moves the end"
out="$("$OV" on "$D" --until "$(in_min 60)")"; rc=$?; s1="$(logged 1)"
"$OV" on "$D" --until "$(in_min 120)" > /dev/null; s2="$(logged 2)"; n="$(awake)"
if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q 'power: AC Power; lid: open' && printf '%s' "$out" | grep -q 'on until .* (5[0-9] min left)' \
  && [ "$n" -eq 1 ] && [ "${s1##* }" -le 3600 ] && [ "${s1##* }" -gt 3500 ] && [ "${s2##* }" -gt 7100 ] && [ "${s2% *}" = "-i -s -t" ] && ! printf '%s' "$out" | grep -q WARN; then ok "$name"
else fail "$name" "rc=$rc n=$n s1=$s1 s2=$s2 $out"; fi

t "off stops it, and never a process it did not start"
"$OV" off "$D" > /dev/null; n="$(awake)"; s="$("$OV" status "$D")"
sleep 50 & other=$!; echo "$other" > "$D/.overnight/pid"; echo "-i -s -t 5" > "$D/.overnight/args"
"$OV" off "$D" > /dev/null; kill -0 "$other" 2>/dev/null; alive=$?; kill "$other"
if [ "$n" -eq 0 ] && [ "$s" = off ] && [ "$alive" -eq 0 ]; then ok "$name"; else fail "$name" "n=$n s=$s alive=$alive"; fi

t "a time already past means tomorrow, and more than 16 hours is refused"
: > "$ROOT/caffeinate.log"; "$OV" on "$D" --until "$(in_min -600)" > /dev/null 2>&1; rc1=$?; s="$(logged 1)"; "$OV" off "$D" > /dev/null
out="$("$OV" on "$D" --until "$(in_min -60)" 2>&1)"; rc2=$?
if [ "$rc1" -eq 0 ] && [ "${s##* }" -gt 50300 ] && [ "${s##* }" -le 50400 ] && [ "$rc2" -eq 1 ] && printf '%s' "$out" | grep -q 'more than 16 hours'; then ok "$name"
else fail "$name" "rc1=$rc1 s=$s rc2=$rc2 $out"; fi

t "on battery it warns that a closed lid still sleeps"
echo "Battery Power" > "$ROOT/power"; out="$("$OV" on "$D" --until "$(in_min 30)")"; "$OV" off "$D" > /dev/null
if printf '%s' "$out" | grep -q 'WARN: on battery, closing the lid'; then ok "$name"; else fail "$name" "$out"; fi

t "without a valid time, or off macOS, nothing starts"
: > "$ROOT/caffeinate.log"; "$OV" on "$D" > /dev/null 2>&1; a=$?; "$OV" on "$D" --until 25:00 > /dev/null 2>&1; b=$?
echo Linux > "$ROOT/os"; out="$("$OV" on "$D" --until "$(in_min 30)" 2>&1)"; c=$?; echo Darwin > "$ROOT/os"
if [ "$a$b$c" = 111 ] && printf '%s' "$out" | grep -q 'only supported on macOS' && [ ! -s "$ROOT/caffeinate.log" ]; then ok "$name"; else fail "$name" "$a$b$c $out"; fi

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
