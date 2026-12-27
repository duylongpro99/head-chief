#!/usr/bin/env bash
# Tests for supervisor-check.sh preflight, the envoy rows of resume and the secrets commands
# (helpers in lib-supervisor-check.sh). No model, no real Herdr.
# shellcheck source=SCRIPTDIR/lib-supervisor-check.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib-supervisor-check.sh"

# preflight: managed-session found in the project or only in HOME; nothing found fails with exit 1.
mk_ms() { mkdir -p "$1/scripts"; touch "$1/SKILL.md"; for f in create-session.sh stop-session.sh; do printf '#!/bin/sh\n' > "$1/scripts/$f"; chmod +x "$1/scripts/$f"; done; }
P1="$ROOT/pf-project"; H1="$ROOT/pf-home1"; mkdir -p "$H1"; git init -q "$P1"; mk_ms "$P1/.claude/skills/managed-session"
mkdir -p "$P1/.claude/skills/ak-cook"; touch "$P1/.claude/skills/ak-cook/SKILL.md"
total=$((total + 1)); OUT="$(HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR= "$CHECK" preflight "$P1" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && has "create-session.sh=$P1/.claude/skills/managed-session/scripts/create-session.sh" \
   && has "pending-watch.sh=$(cd "$HERE/.." && pwd -P)/pending-watch.sh" && has "ok ak-cook" && has "MISSING ak-plan" && has "PREFLIGHT PASS"; then
  ok "preflight finds managed-session installed in the project and warns about a missing role skill without failing"
else fail "preflight finds managed-session installed in the project and warns about a missing role skill without failing" "rc=$RC $OUT"; fi

P2="$ROOT/pf-empty"; H2="$ROOT/pf-home2"; git init -q "$P2"; mk_ms "$H2/.claude/skills/managed-session"
total=$((total + 1)); OUT="$(HOME="$H2" HERDR_ENV=1 MANAGED_SESSION_DIR= "$CHECK" preflight "$P2" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && has "stop-session.sh=$H2/.claude/skills/managed-session/scripts/stop-session.sh" && ! has "FAIL"; then
  ok "preflight finds managed-session installed only in HOME and exits 0"
else fail "preflight finds managed-session installed only in HOME and exits 0" "rc=$RC $OUT"; fi

total=$((total + 1)); OUT="$(HOME="$H1" HERDR_ENV= MANAGED_SESSION_DIR= "$CHECK" preflight "$P2" 2>&1)"; RC=$?
if [ "$RC" -eq 1 ] && has "FAIL: HERDR_ENV is not 1" && has "FAIL: managed-session skill not installed" && has "PREFLIGHT FAIL"; then
  ok "preflight exits 1 and names each failure when Herdr and managed-session are missing"
else fail "preflight exits 1 and names each failure when Herdr and managed-session are missing" "rc=$RC $OUT"; fi

total=$((total + 1)); OUT="$(cd "$ROOT" && HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR="" "$CHECK" preflight pf-project 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && printf '%s\n' "$OUT" | grep -qxF "Session directory: $P1  (run create-session.sh from here)"; then
  ok "preflight prints the absolute session directory for a relative project path"
else fail "preflight prints the absolute session directory for a relative project path" "rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight prints the machine line and the heavy-run path"
mline() { HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR='' SUPERVISOR_CHECK_NCPU="$1" SUPERVISOR_CHECK_MEM_GB="$2" "$CHECK" preflight "$P1" 2>&1 | grep '^Machine:'; }
OUT="$(HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR='' SUPERVISOR_CHECK_NCPU=10 SUPERVISOR_CHECK_MEM_GB=16 "$CHECK" preflight "$P1" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && printf '%s\n' "$OUT" | grep -qxF "  heavy-run.sh=$HR" \
  && printf '%s\n' "$OUT" | grep -qxF "Machine: 10 cores, 16 GB memory; recommended parallel cap: 2" \
  && [ "$(mline 4 7)" = "Machine: 4 cores, 7 GB memory; recommended parallel cap: 1" ] \
  && [ "$(mline 16 64)" = "Machine: 16 cores, 64 GB memory; recommended parallel cap: 3" ] \
  && [ "$(mline 8 24)" = "Machine: 8 cores, 24 GB memory; recommended parallel cap: 3" ] \
  && [ "$(mline '' 16)" = "Machine: unknown; recommended parallel cap: 2" ]; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

# preflight and the envoy kinds: a stub envoy-peer through ENVOY_PEER_DIR, or none at all.
EPS="$ROOT/stub-envoy-peer"; mkdir -p "$EPS/scripts"
printf '#!/bin/sh\nexit 0\n' > "$EPS/scripts/prompt-wait.sh"
printf '#!/bin/sh\nprintf "codex\\tselectable\\t/x/codex\\nomp\\tnot selectable: flags not verified\\t/x/omp\\ngrok\\tselectable\\t/x/grok\\n"\n' > "$EPS/scripts/probe.sh"
chmod +x "$EPS/scripts/prompt-wait.sh" "$EPS/scripts/probe.sh"
total=$((total + 1)); name="preflight prints the envoy kinds"
OUT="$(HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR='' ENVOY_PEER_DIR="$EPS" "$CHECK" preflight "$P1" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && printf '%s\n' "$OUT" | grep -qx 'Envoy kinds: codex grok' && has "envoy-session.sh=$(cd "$HERE/.." && pwd -P)/envoy-session.sh"; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight does not fail without envoy-peer"
# The checkout has envoy-peer next to this skill: use a copy of the skill without it.
NH="$ROOT/noenvoy-home"; mkdir -p "$NH/.claude/skills"
cp -R "$(cd "$HERE/../.." && pwd -P)" "$NH/.claude/skills/roadmap-supervisor"; rm -rf "$NH/.claude/skills/roadmap-supervisor/scripts/tests"
OUT="$(HOME="$NH" HERDR_ENV=1 MANAGED_SESSION_DIR='' ENVOY_PEER_DIR="$ROOT/none" "$NH/.claude/skills/roadmap-supervisor/scripts/supervisor-check.sh" preflight "$P1" 2>&1)"; RC=$?
if [ "$RC" -eq 0 ] && has "Envoy kinds: none (every worker tier must be a Claude model)" && has "RESULT: PREFLIGHT PASS"; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

# preflight under a project sandbox: a copy of the skill in a temporary home that the
# project's sandbox settings deny.
SH="$ROOT/sbx-home"; SP="$ROOT/sbx-project"; mkdir -p "$SH/.claude/skills" "$SH/tools/bin" "$SP/.claude"; git init -q "$SP"
cp -R "$(cd "$HERE/../.." && pwd -P)" "$SH/.claude/skills/roadmap-supervisor"; rm -rf "$SH/.claude/skills/roadmap-supervisor/scripts/tests"
mk_ms "$SH/.claude/skills/managed-session"
SCHECK="$SH/.claude/skills/roadmap-supervisor/scripts/supervisor-check.sh"
printf '#!/bin/sh\nexit 0\n' > "$SH/tools/bin/fakerunner"; chmod +x "$SH/tools/bin/fakerunner"
GUARD_HOOK='"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"python3 -I /x/scripts/test-run-guard.py"}]}]}'
spf() { OUT="$(HOME="$SH" SUPERVISOR_CHECK_HOME="$SH" HERDR_ENV=1 MANAGED_SESSION_DIR='' PATH="$SH/tools/bin:$PATH" "$SCHECK" preflight "$SP" "$@" 2>&1)"; RC=$?; }

total=$((total + 1)); name="preflight fails when the project sandbox denies the skill folder"
printf '{"sandbox":{"enabled":true,"filesystem":{"denyRead":["~/"]}}}\n' > "$SP/.claude/settings.json"
printf '{%s}\n' "$GUARD_HOOK" > "$SP/.claude/settings.local.json"
spf
if [ "$RC" -eq 1 ] && has "FAIL: worker sessions cannot read this skill's scripts $SH/.claude/skills/roadmap-supervisor/scripts" \
  && has "denyRead ~/ in $SP/.claude/settings.json" && has "to sandbox.filesystem.allowRead in $SP/.claude/settings.local.json" \
  && has "copy the skill into $SP/.claude/skills/" && has "PREFLIGHT FAIL" && ! has "WARN: test-run guard"; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight passes when the skill folder is in the sandbox allow list"
printf '{"sandbox":{"filesystem":{"allowRead":["~/.claude/skills/roadmap-supervisor"]}},%s}\n' "$GUARD_HOOK" > "$SP/.claude/settings.local.json"
spf
if [ "$RC" -eq 0 ] && ! has 'FAIL'; then ok "$name"; else fail "$name" "rc=$RC $OUT"; fi

# Checked in sandboxed sessions: additionalDirectories does not reopen a denied folder, and a
# narrower denyRead wins over a wider allowRead.
total=$((total + 1)); name="preflight follows the sandbox: the narrower path wins, additionalDirectories reopens nothing"
printf '{"permissions":{"additionalDirectories":["%s/.claude/skills"]},%s}\n' "$SH" "$GUARD_HOOK" > "$SP/.claude/settings.local.json"
spf; out1="$OUT"; rc1=$RC
printf '{"sandbox":{"filesystem":{"allowRead":["~/"],"denyRead":["~/.claude/skills"]}},%s}\n' "$GUARD_HOOK" > "$SP/.claude/settings.local.json"
spf; out2="$OUT"; rc2=$RC
printf '{"sandbox":{"enabled":true},"permissions":{"deny":["Read(~/.claude/**)"]}}\n' > "$SP/.claude/settings.json"
printf '{%s}\n' "$GUARD_HOOK" > "$SP/.claude/settings.local.json"
spf
if [ "$rc1" -eq 1 ] && [ "$rc2" -eq 1 ] && printf '%s' "$out2" | grep -qF 'denyRead ~/.claude/skills in' \
  && [ "$RC" -eq 1 ] && has 'Read(~/.claude/**)'; then ok "$name (and reads Read() deny rules)"
else fail "$name (and reads Read() deny rules)" "additionalDirectories: rc=$rc1 /// narrower deny: rc=$rc2 $out2 /// Read(): rc=$RC $OUT"; fi
printf '{"sandbox":{"enabled":true,"filesystem":{"denyRead":["~/"]}}}\n' > "$SP/.claude/settings.json"

total=$((total + 1)); name="preflight fails when the test command's program is under a denied folder"
spf --test 'cd app && timeout 600 NODE_OPTIONS=--max-old-space-size=1024 fakerunner test -- "src/*"'; out1="$OUT"; rc1=$RC
printf '{"sandbox":{"enabled":false,"filesystem":{"denyRead":["~/"]}}}\n' > "$SP/.claude/settings.local.json"
spf --test 'fakerunner test'
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -qF "cannot read the test command's program $SH/tools/bin/fakerunner" \
  && printf '%s' "$out1" | grep -qF "add $SH/tools to sandbox.filesystem.allowRead" \
  && [ "$RC" -eq 0 ] && ! has "FAIL"; then ok "$name (and passes when the sandbox is off)"
else fail "$name (and passes when the sandbox is off)" "rc=$rc1 $out1 /// sandbox off: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight warns when the test-run guard hook is not installed"
if has "WARN: test-run guard hook not installed" && has "references/test-run-guard.md" && [ "$RC" -eq 0 ]; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

total=$((total + 1)); OUT="$(timeout 10 "$CHECK" preflight "$P1" --test 2>&1)"; RC=$?
if [ "$RC" -eq 2 ] && has "--test needs a value"; then ok "preflight refuses --test without a value instead of hanging"
else fail "preflight refuses --test without a value instead of hanging" "rc=$RC $OUT"; fi

total=$((total + 1)); OUT="$(HOME="$H1" HERDR_ENV=1 "$CHECK" preflight "$ROOT/pf-missing" 2>&1)"; RC=$?
if [ "$RC" -eq 1 ] && has "FAIL: no such project folder" && has "PREFLIGHT FAIL"; then
  ok "preflight fails like its other checks when the project folder does not exist"
else fail "preflight fails like its other checks when the project folder does not exist" "rc=$RC $OUT"; fi

# resume and envoy rows: a running row naming a .envoy/runs/ folder needs a background waiter.
total=$((total + 1)); new_repo envoy-resume; name="resume asks for a waiter when an envoy row has none"
ERUN="$R/.envoy/runs/261209-1400-m3-cook-ab12"; mkdir -p "$ERUN"
envoy_json() { printf '{"envoy":{"prompted_at":%s,"settled_at":%s,"last_status":"%s"}}\n' "$1" "$2" "$3" > "$ERUN/run.json"; }
envoy_json '"2026-12-09T14:00:00Z"' null working
printf '# State\n## Config\nsession dir: %s\nheavy-run.sh=%s\nloop: running\n' "$R" "$HR" > "$D/state.md"
printf '| m3-cook | W:p9 | ak:cook | codex:gpt-5.2 (cheaper: mechanical) | briefs/m3-cook.md run=%s | running | |\n| m2-cook | W:p7 | ak:cook | opus | briefs/m2-cook.md | running | |\n' "$ERUN" > "$D/sessions.md"
printf 'W:p7 m2-cook\nW:p9 m3-cook\n' > "$HERDR_STUB_PANES"
run "$CHECK" resume "$D"
if has "wait $ERUN with run_in_background: session m3-cook is an envoy and has no waiter" && has "pane W:p9: open"; then ok "$name"
else fail "$name" "$OUT"; fi

total=$((total + 1)); name="resume asks for no waiter on a Claude row, nor on an envoy row whose waiter runs"
mkdir -p "$ROOT/waiter"; printf '#!/bin/sh\nsleep 30\n' > "$ROOT/waiter/envoy-session.sh"; chmod +x "$ROOT/waiter/envoy-session.sh"
"$ROOT/waiter/envoy-session.sh" wait "$ERUN" & wpid=$!
sleep 0.3; run "$CHECK" resume "$D"; kill "$wpid" 2>/dev/null; wait "$wpid" 2>/dev/null
if ! has "has no waiter" && has "m2-cook"; then ok "$name"
else fail "$name" "$OUT"; fi

total=$((total + 1)); name="resume asks for the brief when the envoy only answered the READY test"
envoy_json '"2026-12-09T14:00:00Z"' '"2026-12-09T14:00:30Z"' done; run "$CHECK" resume "$D"
if has "never sent its brief: write the brief and dispatch it" && ! has "has no waiter" && ! has "no turn outstanding"; then ok "$name"
else fail "$name" "$OUT"; fi

total=$((total + 1)); name="resume asks for a waiter when the envoy's turn ended and its report is not in reports/ yet"
touch "$ERUN/line-sent"; run "$CHECK" resume "$D"; out1="$OUT"
mkdir -p "$D/reports"; printf 'old\n' > "$D/reports/m3-cook.txt"; touch -t 202001010000 "$D/reports/m3-cook.txt"
run "$CHECK" resume "$D"
if printf '%s' "$out1" | grep -q "Envoy m3-cook ended its turn and its report is not in reports/ yet: if this wake-up is its waiter exiting" \
  && printf '%s' "$out1" | grep -q "otherwise start .*wait $ERUN with run_in_background" \
  && has "Envoy m3-cook ended its turn and its report is not in reports/ yet"; then ok "$name"
else fail "$name" "$out1
$OUT"; fi

total=$((total + 1)); name="resume asks for no waiter once the report was copied, and for one only after the operator action when it was blocked"
touch "$ERUN/line-sent"; sleep 1; cp "$ERUN/run.json" "$D/reports/m3-cook.txt"; run "$CHECK" resume "$D"; out1="$OUT"
envoy_json '"2026-12-09T14:00:00Z"' null blocked; run "$CHECK" resume "$D"
if ! has "has no waiter" && has "is an envoy last seen at a sign-in, trust or approval screen: if its A<n> is still open" \
  && ! printf "%s" "$out1" | grep -v "worker-watch.sh" | grep -q "with run_in_background" && printf '%s' "$out1" | grep -q "envoy m3-cook: no turn outstanding; its last report is copied to"; then ok "$name"
else fail "$name" "$out1
$OUT"; fi

total=$((total + 1)); name="resume sends an envoy row whose run folder has no run.json to the gone rule"
rm -f "$ERUN/run.json"; run "$CHECK" resume "$D"
if has "has no readable run.json: follow \"Gone, or cannot continue\"" && ! has "has no waiter"; then ok "$name"
else fail "$name" "$OUT"; fi

# preflight's Secrets block, with the stub ak and claude on PATH.
SPJ="$ROOT/sec-project"; mkdir -p "$SPJ/.claude"; git init -q "$SPJ"
MSD="$P1/.claude/skills/managed-session"
pfs() { OUT="$(env -u AGENTKIT_SECRETS_INJECT_AUTO_ALLOW HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR="$MSD" "$CHECK" preflight "$SPJ" "$@" 2>&1)"; RC=$?; }
trust() { printf '{"schema_version":1,"kind":"secrets.trust","data":{"adapter":"claude","pinned":true,"binaries":[{"path":"%s","fingerprint":"%s"}]}}\n' "$1" "$2" > "$AK_STUB_TRUST"; }
listed() { printf '{"schema_version":1,"kind":"secrets.list","data":[%s]}\n' "$(for r in "$@"; do printf '{"ref":"%s","hint":"…abcd"},' "$r"; done | sed 's/,$//')" > "$AK_STUB_LIST"; }
CLAUDE_FP="sha256:$(shasum -a 256 "$ROOT/bin/claude" | cut -d' ' -f1)"

total=$((total + 1)); name="preflight without --secrets prints the Secrets block and only warns"
pfs
if [ "$RC" -eq 0 ] && has "Secrets:" && has "  ak: $ROOT/bin/ak" && has "  hook: missing (no .claude/hooks/secrets-inject.cjs)" \
  && has "  claude pin: unpinned" && has "WARN: secrets not ready here (hook missing, not an AK project, claude unpinned)" \
  && ! has "FAIL" && has "PREFLIGHT PASS"; then ok "$name"
else fail "$name" "rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight --secrets fails on a missing hook, an unwired hook and a missing AK marker"
pfs --secrets 'X_A'; out1="$OUT"; rc1=$RC
mkdir -p "$SPJ/.claude/hooks"; touch "$SPJ/.claude/hooks/secrets-inject.cjs"; printf '{}\n' > "$SPJ/.claude/settings.json"
pfs --secrets 'X_A'
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -qF "FAIL: secrets: the secrets-inject hook is not ready" \
  && printf '%s' "$out1" | grep -qF "has no .agentkit/ownership.json" && printf '%s' "$out1" | grep -qF "PREFLIGHT FAIL" \
  && [ "$RC" -eq 1 ] && has "hook: missing (not wired in .claude/settings.json, settings.local.json or ~/.claude/settings.json)" && has "FAIL: secrets: the secrets-inject hook"
then ok "$name"; else fail "$name" "no hook: rc=$rc1 $out1 /// unwired: rc=$RC $OUT"; fi

printf '{"hooks":{"PreToolUse":[{"matcher":"Bash|WebFetch","hooks":[{"type":"command","command":"node .claude/hooks/secrets-inject.cjs"}]}]}}\n' > "$SPJ/.claude/settings.local.json"
mkdir -p "$SPJ/.agentkit"; printf '{"version":1,"project_id":"sec","files":[]}\n' > "$SPJ/.agentkit/ownership.json"

total=$((total + 1)); name="preflight --secrets fails when claude is unpinned or the pin is stale"
printf '{"schema_version":1,"kind":"secrets.trust","data":{"adapter":"claude","pinned":false}}\n' > "$AK_STUB_TRUST"; listed X_A
pfs --secrets 'X_A'; out1="$OUT"; rc1=$RC
trust "$ROOT/other/claude" "$CLAUDE_FP"; pfs --secrets 'X_A'; out2="$OUT"; rc2=$RC
trust "$ROOT/bin/claude" "sha256:0000000000000000000000000000000000000000000000000000000000000000"; pfs --secrets 'X_A'
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -qF "claude pin: unpinned" && printf '%s' "$out1" | grep -qF "ak secrets trust claude --refresh" \
  && [ "$rc2" -eq 1 ] && printf '%s' "$out2" | grep -qF "claude pin: stale (pinned $ROOT/other/claude; claude on PATH is $ROOT/bin/claude)" \
  && [ "$RC" -eq 1 ] && has "claude pin: stale ($ROOT/bin/claude changed since it was pinned)" && has "grant-secrets.sh again"
then ok "$name"; else fail "$name" "unpinned: rc=$rc1 $out1 /// other path: rc=$rc2 $out2 /// other hash: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight --secrets names each missing ref, and passes when hook, marker, pin and refs are ready"
trust "$ROOT/bin/claude" "$CLAUDE_FP"; listed X_A
pfs --secrets 'X_A X_B'; out1="$OUT"; rc1=$RC
listed X_A X_B; pfs --secrets 'X_A X_B'
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -qF "refs: X_A ok, X_B MISSING" \
  && printf '%s' "$out1" | grep -qF "FAIL: secrets: ref X_B is not stored. Fix: \`ak secrets set X_B\`" \
  && ! printf '%s' "$out1" | grep -qF "ref X_A is not stored" \
  && [ "$RC" -eq 0 ] && has "claude pin: ok" && has "hook: ok" && has "ak project: ok" && ! has "FAIL" && ! has "WARN: secrets not ready" && has "PREFLIGHT PASS"
then ok "$name"; else fail "$name" "X_B missing: rc=$rc1 $out1 /// all ready: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight --secrets warns, without failing, while the hook would ask before each secret command"
out1="$OUT"
OUT="$(AGENTKIT_SECRETS_INJECT_AUTO_ALLOW=1 HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR="$MSD" "$CHECK" preflight "$SPJ" --secrets 'X_A X_B' 2>&1)"; RC=$?
if printf '%s' "$out1" | grep -qF "auto-allow: off" && printf '%s' "$out1" | grep -qF "WARN: secrets: AGENTKIT_SECRETS_INJECT_AUTO_ALLOW is not 1" \
  && [ "$RC" -eq 0 ] && has "auto-allow: on" && ! has "WARN: secrets"; then ok "$name"
else fail "$name" "off: $out1 /// on: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight refuses a bad ref name or an empty --secrets with exit 2"
pfs --secrets 'bad-name'; out1="$OUT"; rc1=$RC; pfs --secrets ' '
if [ "$rc1" -eq 2 ] && printf '%s' "$out1" | grep -qF "bad ref name 'bad-name'" && [ "$RC" -eq 2 ]; then ok "$name"
else fail "$name" "rc=$rc1 $out1 /// empty: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight without ak on PATH warns, and fails with --secrets"
NOAK_PATH="$(printf '%s' "$PATH" | tr ':' '\n' | while IFS= read -r d; do [ -n "$d" ] && [ ! -x "$d/ak" ] && printf '%s:' "$d"; done)"
OUT="$(PATH="$NOAK_PATH" HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR="$MSD" "$CHECK" preflight "$SPJ" 2>&1)"; RC=$?; out1="$OUT"; rc1=$RC
OUT="$(PATH="$NOAK_PATH" HOME="$H1" HERDR_ENV=1 MANAGED_SESSION_DIR="$MSD" "$CHECK" preflight "$SPJ" --secrets 'X_A' 2>&1)"; RC=$?
if [ "$rc1" -eq 0 ] && printf '%s' "$out1" | grep -qF "  ak: missing" && printf '%s' "$out1" | grep -qF "WARN: secrets not ready here (ak missing" \
  && [ "$RC" -eq 1 ] && has "FAIL: secrets: ak is not on PATH"; then ok "$name"
else fail "$name" "no flag: rc=$rc1 $out1 /// --secrets: rc=$RC $OUT"; fi

# grant-script: a file of grant commands for the operator, never run, never a value.
total=$((total + 1)); name="grant-script writes one --repo grant per ref, mode 700, ignored by git, and nothing else"
new_repo grants; listed X_A X_B
run "$CHECK" grant-script "$D" --ttl 7d X_A X_B; GS="$D/grant-secrets.sh"
mode="$(stat -f '%Lp' "$GS" 2>/dev/null || stat -c '%a' "$GS" 2>/dev/null)"
body="$(grep -v '^#' "$GS" 2>/dev/null)"
want="$(printf 'set -euo pipefail\ncd %q\nak secrets grant X_A --agent claude --repo --ttl 7d\nak secrets grant X_B --agent claude --repo --ttl 7d' "$R")"
if [ "$RC" -eq 0 ] && has "with 2 grant(s) for 7d; not run" && [ "$mode" = 700 ] && [ "$body" = "$want" ] \
  && head -n 1 "$GS" | grep -qx '#!/usr/bin/env bash' && bash -n "$GS" \
  && [ -z "$(g status --porcelain --untracked-files=all -- plans | grep grant-secrets)" ]; then ok "$name"
else fail "$name" "rc=$RC mode=$mode $OUT /// $(cat "$GS" 2>/dev/null)"; fi

total=$((total + 1)); name="grant-script refuses a bad ref, a bad ttl, no ref, and a folder without setup"
rm -f "$GS"; bad=""
for args in "--ttl 7d x_a" "--ttl 7d X-A" "--ttl 7days X_A" "--ttl 0d X_A" "--ttl d X_A" "--ttl 7d" "X_A"; do
  # shellcheck disable=SC2086
  "$CHECK" grant-script "$D" $args > /dev/null 2>&1; rc=$?
  [ "$rc" -eq 2 ] || bad="$bad [$args: rc=$rc]"
done
mkdir -p "$ROOT/nosetup"; "$CHECK" grant-script "$ROOT/nosetup" --ttl 7d X_A > /dev/null 2>&1; rc=$?
run "$CHECK" grant-script "$D" --ttl 7d X_A X_C
if [ -z "$bad" ] && [ ! -e "$GS" ] && [ "$rc" -eq 2 ] && [ ! -e "$ROOT/nosetup/grant-secrets.sh" ] \
  && [ "$RC" -eq 2 ] && has "not stored yet: X_C"; then ok "$name (and a ref that is not stored)"
else fail "$name" "$bad nosetup rc=$rc /// unstored: rc=$RC $OUT"; fi

# secrets-marker: a worktree gets the main checkout's AK marker, once.
total=$((total + 1)); name="secrets-marker copies the AK marker into a worktree once, and refuses without one"
new_repo marker; WT="$ROOT/marker-wt"; g worktree add -q "$WT" -b wt 2>/dev/null
run "$CHECK" secrets-marker "$WT"; out1="$OUT"; rc1=$RC; [ -e "$WT/.agentkit" ] && rc1=9
mkdir -p "$R/.agentkit"; printf '{"version":1,"project_id":"marker","files":[]}\n' > "$R/.agentkit/ownership.json"
run "$CHECK" secrets-marker "$WT"; out2="$OUT"; rc2=$RC
run "$CHECK" secrets-marker "$WT"; out3="$OUT"; rc3=$RC
run "$CHECK" secrets-marker "$R"
if [ "$rc1" -eq 1 ] && printf '%s' "$out1" | grep -qF "not an AK project" \
  && [ "$rc2" -eq 0 ] && cmp -s "$R/.agentkit/ownership.json" "$WT/.agentkit/ownership.json" \
  && printf '%s' "$out2" | grep -qF "added /.agentkit/ to" && [ -z "$(git -C "$WT" status --porcelain)" ] \
  && [ "$rc3" -eq 0 ] && printf '%s' "$out3" | grep -qF "already exists" \
  && [ "$RC" -eq 0 ] && has "is the main checkout; nothing to copy" && g worktree remove "$WT" 2>/dev/null; then ok "$name (and the worktree still removes)"
else fail "$name" "no marker: rc=$rc1 $out1 /// copy: rc=$rc2 $out2 /// again: rc=$rc3 $out3 /// main: rc=$RC $OUT"; fi

total=$((total + 1)); name="preflight never prints a value hint, and setup refuses a secret reference in the test command"
listed X_A X_B; pfs --secrets 'X_A X_B'; out1="$OUT"
new_repo refuse; run "$CHECK" setup "$D" --repo "$R" --main main --test 'API_TOKEN=${secret:X_A} sh test.sh'
if ! printf '%s' "$out1" | grep -q 'abcd' && [ "$RC" -eq 2 ] && has "must not hold a secret reference" \
  && grep -q '^test=sh test.sh$' "$D/.check/conf"; then ok "$name"
else fail "$name" "preflight: $out1 /// setup: rc=$RC $OUT"; fi

echo "$pass/$total passed"
[ "$pass" -eq "$total" ]
