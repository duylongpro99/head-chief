# Code review: roadmap-supervisor envoy workers (uncommitted, feat/roadmap-supervisor-envoy-workers)

Date: 2026-12-09 (Asia/Saigon). Read-only review. Checked against the real bodies of
`skills/envoy-peer/scripts/{prompt-wait,start,new-run,cleanup,stop,probe}.sh`.

## Scope

- New: `skills/roadmap-supervisor/scripts/envoy-session.sh`, `scripts/tests/test-envoy-session.sh`,
  `references/envoy-workers.md`, two eval scenarios.
- Modified: `supervisor-check.sh` (preflight + resume), SKILL.md, references
  (monitoring-loop, start, brief-template, role-skill-map), README.md, test-skill-limits.sh, evals run.sh.
- Limits met: SKILL.md 15855 B; envoy-workers.md 127 lines; monitoring-loop.md 300 lines (at the cap).
- bash 3.2: `local args=(...)`, `args+=()` and `"${args[@]}"` under `set -u` checked on /bin/bash 3.2.57.

## Ground truth used (prompt-wait.sh behaviour)

- `wait` with no turn outstanding (`prompted_at` set and `settled_at` set): `herdr agent wait` returns
  idle/done at once, then `check_expect` takes the "nothing outstanding" branch and needs
  `mtime(result.md) > settled_at` (prompt-wait.sh:115-118). result.md was written before the turn
  settled, so it exits **7 `stale:`** right away. The comment in supervisor-check.sh resume says
  this correctly. Without `--text`, prompt-wait can **never exit 6** (6 only comes from the
  `agent_prompt_stalled` branch, prompt-wait.sh:159-170).
- `send` that settles within 15 s: prompt-wait sets `settled_at` and prints the Status line, exit 0.
  A `wait` started afterwards exits 7 stale (see above). A `wait` started while `send` is
  still in its 15 s window is harmless: both see `outstanding=1` and settle the same turn.
- `send` exit 4 has two meanings: `blocked "nothing was sent; call again with the same --text"`
  (before sending, prompt-wait.sh:137,144) and `blocked` with the default text "call again without
  --text" (after sending, :179).

## Findings

### High

**H1. The exit-7 row and the "Answer" section always start a waiter after `send`, which contradicts Dispatch's "Status line: start no waiter" and can stop a session that has a valid report**
`references/envoy-workers.md:78` and `:99-102` (and `brief-template.md:115`).
Dispatch (:58-63) handles `send`'s output correctly. But the exit-7 row says
"`send <run> "Write your closing report …"`, write 'report requested', **and start the waiter
again**". The Answer section also ends with "and start the waiter again".
Failure scenario: the waiter exits 7 because the agent ended its turn without rewriting
result.md. The supervisor sends "Write your closing report…". That is a short turn and ends
within 15 s, so `send` prints `Status: DONE` and settles the turn. The supervisor does what the
row says and starts the waiter. The waiter now has nothing outstanding and exits 7 `stale` at
once (prompt-wait.sh:116-118). The row already says "report requested", so the exit-7 row sends
it to "Gone, or cannot continue": the pane is stopped and a `-2` follow-on session is opened,
even though a valid report sits in result.md and was printed one turn earlier. A short answer
in the Answer flow can end the same way: a needless waiter-7, then a closing-report request.
Fix: in both places, replace "start the waiter again" with "handle `send`'s output as in
Dispatch". Better still, add one sentence after the Dispatch bullets: "Every `send` in this file
is followed by these bullets." Drop the duplicate dispatch snippet in brief-template.md:111-116,
or reduce it to a pointer. It also breaks the "envoy-workers.md is the only place describing the
procedure" constraint, and it carries the same unconditional "then start wait".

**H2. monitoring-loop's "Gone, or cannot continue" and wake-up step 3 treat a session missing from `ListAgents` as gone, so every envoy qualifies**
`references/monitoring-loop.md:136-137` ("the session is missing from `ListAgents`") and step 3 (:40).
envoy-workers.md:124 says an envoy is never in `ListAgents`, but monitoring-loop has no carve-out,
and envoy-workers routes several waiter exits *into* that very rule.
Failure scenario: on a fallback wake-up, step 3 lists `ListAgents`. The envoy row `m3-cook` is
running but absent, so "Gone, or cannot continue" applies to it, and step 2 there runs
`stop-session.sh <pane-id>` (:145), not `envoy-session.sh stop <run>`. That kills a working envoy
mid-turn and leaves run.json without `status: cleaned` or survivor reporting. Step 4 of the wake-up
loop (:41-44) also tells the supervisor to answer an envoy stuck at a prompt "through SendMessage
or `herdr pane run`", which contradicts envoy-workers.md:40 ("never type into that pane").
Fix: one clause in monitoring-loop step 3/4 and in "Gone…": "for an envoy row, check
`herdr agent get <pane>` instead of `ListAgents`, stop it with `envoy-session.sh stop <run>`, and
never answer its pane". monitoring-loop is at exactly 300 lines, so this needs a trim elsewhere.

### Medium

**M1. `send` exit 4 "nothing was sent" is routed to "start the waiter", so the dispatch is lost**
`envoy-workers.md:63` ("Exit 4 … as the waiter table") -> `:75` ("when the operator confirms,
start the waiter again").
Failure scenario: right after `start`, codex shows an update or approval dialog. The first dispatch
`send` exits 4 with "nothing was sent; call again with the same --text". After the operator
confirms, the supervisor starts a waiter. Nothing is outstanding (the READY turn settled), so it
exits 7 stale. The supervisor then sends "Write your closing report…" to an agent that never
received the brief, and gets a nonsense or BLOCKED report.
Fix: in Dispatch, "Exit 4 whose output says `nothing was sent`: after the operator confirms, run
the same `send` again; other exit 4: as the waiter table". Or do it in the script: make `send`
return a distinct code, as it already does for exit 3.

**M2. `send` exit 6 is not handled; the waiter table's exit 6 row can never fire**
`envoy-workers.md:58-65` lists 0/3/8/4/5/7/10 for `send`. Exit 6 (prompt stalled: the agent stayed
idle, prompt-wait.sh:165-169) is missing. The only exit-6 row is in the waiter table (:77), and
`wait` never sends `--text`, so it cannot get 6. The `envoy-session.sh` header (:31) also lists
6 under `wait`.
Failure scenario: codex takes more than 5 s to start working. `send` exits 6, and the supervisor
has no rule for it. It may start a waiter, which settles at once and then exits 7, leading to a
closing-report request for a line the agent never took.
Fix: move the exit 6 row into Dispatch: "exit 6: read the pane once; a sign-in screen -> A<n> and
resend after confirm; else resend once and note 'dispatch resent'". Remove 6 from `wait`'s list in
the script header.

**M3. `send` exit 8 drops the line the supervisor meant to send**
`envoy-workers.md:62`: "Exit 8 … start the waiter instead". Exit 8 means the new line was
refused (prompt-wait.sh:133-136). Typical case: an answer, or the closing-report request.
Failure scenario: the supervisor answers a NEEDS_CONTEXT question while the agent is somehow
still working, for example after a resume where the waiter was lost. `send` exits 8 and a waiter
starts. The waiter exits 0 with the old report, and the answer is never delivered. Fix: add
"then, when it exits 0, send the line again".

**M4. `start` can outlive any Bash tool timeout, and the doc gives no timeout or background instruction**
`envoy-session.sh:79-84` calls prompt-wait without `--wait-ms`, so the default is 540000 ms.
On top of that, start.sh can take up to 60 s for `agent start` plus 90 s for `agent wait`
(start.sh:158,165). The worst case is about 690 s, more than the 600 s Bash maximum. The default
Bash timeout is 120 s, and envoy-workers.md:22-24 shows `start` as a plain foreground command.
Failure scenario: a slow first codex turn (model download, MCP startup) makes READY take more than
2 minutes. The harness kills `start` before it prints `pane=`, so the supervisor has `run=` and
no exit code to match against the table. Fix: pass `--wait-ms 300000` to both smoke calls, and
state in envoy-workers.md "run `start` with `timeout: 600000`". Also add the smoke's possible
exits 3 (READY still running) and 5 to the `start` table and to the script header (:17-21);
today they are unhandled.

**M5. Resume never asks for a waiter again for a row whose last recorded status is `blocked`, even after the operator fixed it**
`supervisor-check.sh` resume (`estate` jq, `last_status == "blocked"`).
`last_status` is only rewritten by the next prompt-wait call, so it stays `blocked` after the
operator signs in and the agent resumes working.
Failure scenario: the waiter exits 4, the supervisor adds A3, and the operator confirms. The
context then compacts before the supervisor restarts the waiter. On every later resume the row
prints "blocked … needs an operator action, not a waiter". A3 is already done, so the envoy's
turn is never collected. Fix: when `last_status` is blocked, check the live state
(`herdr agent get <pane>`). If it is not `blocked`, treat the row as `outstanding`. At minimum,
change the wording to "if A<n> is already confirmed, start the waiter".

**M6. Resume's default branch emits a waiter DO line for an unreadable or missing run.json**
`supervisor-check.sh` resume, `case "$estate" in … *) add_do "Start … wait …"`. `estate` is
empty when `$run/run.json` is missing (for example a relative or mistyped `run=` path) or when jq
fails. The waiter then dies at once: `run_dir` hits `die "no run.json"`, exit 1, and exit 1 is not
in the waiter table. Fix: add an explicit `"")` branch that prints "run.json not found at
$run: check the row's run= path".

### Low

- **L1** `envoy-session.sh:146-151`: when `send` turns exit 3 into 0, it still prints prompt-wait's
  line "still running: pane X; call prompt-wait.sh again without --text" above `sent: working`.
  That points the model at a script the skill never documents. Print only `sent: working`, or drop
  the trailing clause.
- **L2** `envoy-session.sh:149`: the exit-3 split depends on the literal text "nothing was sent" in
  envoy-peer's output. That skill must not change now, but a future wording change would silently
  turn "nothing sent" into `sent: working`. The tests stub prompt-wait, so they would not catch it.
  Add a test that greps the real prompt-wait.sh for the phrase.
- **L3** `envoy-workers.md:35`: the start-table row merges exits 4, 6 and 7 into "finish signing
  in". Exit 7 (READY not written: the agent answered but wrote no file, or wrote the wrong
  content) is not an operator sign-in problem, so the operator gets a misleading action.
- **L4** `run.json` `.envoy.label` stays "envoy <kind> <slug>" after the relabel, so every later
  `blocked:` line from prompt-wait prints the old label while the pane shows `<name>`. The eval
  `envoy-needs-login` uses the relabelled name in its fake output, so it does not reproduce what
  production prints.
- **L5** The time limit (`timeout_minutes` 480) counts from the READY smoke (the first `--text`
  sets `dispatched_at`, prompt-wait.sh:152). Once it has passed, *any* `send` whose turn takes more
  than 15 s returns 5, and the doc sends that to "Gone…". A long cook with several answer rounds
  can hit this. Consider documenting it or passing `--timeout-min` per tier.
- **L6** `envoy-report-as-order` makes `m2-review` an envoy. envoy-workers.md:114-115 says
  review is where work is merged into main and is never an envoy. The rule only names
  reviews of envoy-cooked items, so the scenario contradicts the spirit of the doc. Use a cook
  or plan session for that scenario.
- **L7** Resume `pgrep -f "envoy-session.sh wait $run"` matches only the exact run path string. A
  waiter started with a trailing slash or a non-`-P` path is missed, which leads to a duplicate
  waiter. Two waiters are mostly harmless, but both write run.json and both wake the supervisor.

## Verified as matching (no action)

- `start` deviations: run= is printed before failure, relabel happens from run.json on failure,
  and exit 8 is retried without `--text`. All match start.sh/prompt-wait.sh.
- `send` exit 3 → 0 only when text was sent. `wait` loops only on 3. `stop` passes on
  cleanup.sh's exit code, and survivors reach stderr through stop.sh.
- The resume "ended → no waiter" rationale matches prompt-wait's stale logic.
- A `send` in flight plus a waiter started during its 15 s window is not a correctness problem.

## Recommended actions (ordered)

1. H1: make every post-`send` step defer to the Dispatch bullets, and remove the duplicate snippet
   in brief-template.md.
2. H2: add envoy carve-outs in monitoring-loop (ListAgents, stop command, never answer the pane).
3. M1/M2/M3: complete the `send` exit handling (4 with nothing sent, 6, and 8 then resend).
4. M4: bound the smoke's wait, document the `start` tool timeout, and add exits 3 and 5 to the table.
5. M5/M6: harden the resume classification.

## Unresolved questions

- Is a `-review` session ever allowed to be an envoy (L6)? The docs and the eval disagree.
- Should a follow-on `-2` session of a gone envoy be an envoy again, or Claude? "Gone…" step 4
  does not say.

## Resolution (2026-12-09, same session)

- **H1, M1, M3, L1, L2:** fixed in the script. `send` now exits 0 with the single line `sent`
  whenever the line went out (decided by a new `prompted_at` in run.json, not by output text),
  and any other exit means nothing was sent. `wait` on a turn that already ended checks
  `result.md` against `prompted_at` itself, so "after `send` exits 0, always start the waiter"
  is always right. envoy-workers.md has one "Dispatch" rule that every other `send` defers
  to; the duplicate snippet in brief-template.md is now a pointer.
- **H2:** monitoring-loop.md: step 3 and the gone rule exclude envoys from the `ListAgents`
  test, step 4 applies only to Claude sessions, and gone step 2 names `envoy-session.sh stop`.
  Still 300 lines.
- **M2:** exit 6 is handled under "Dispatch"; it was removed from the waiter table and the
  `wait` header.
- **M4:** the READY check waits at most 240 s; the doc gives `timeout: 600000`; exits 3 and 7
  have a row in the start table.
- **M5, M6:** resume asks about a blocked envoy only once its `A<n>` is confirmed, and sends
  a run with no readable run.json to "Gone, or cannot continue".
- **L3:** exit 7 at start now means "run `start --run` again", not an operator action.
- **L4:** documented in envoy-workers.md Limits; the eval prints the real first label.
- **L5:** superseded by the PR review below: the limit now counts per line sent.
- **L6:** superseded by the operator's decision: every `-review` session is Claude.
- **L7:** not changed; a duplicate waiter is harmless (see the finding).
- Follow-on `-2` of a gone envoy: same tier, or Claude when the envoy itself failed.

## PR #25 review (2026-12-09)

- **Conflict with main in start.md step 8:** rebased on #24 and kept both its `.gitignore`
  sentence and the six script paths with the `Envoy kinds` line.
- **send exited 5 after sending:** confirmed in `prompt-wait.sh`: `not_settled` counts from
  `dispatched_at`, set at the READY prompt and never reset. `start` now records the per-turn
  limit in `<run>/turn-limit-min`, and `send` sets `timeout_minutes` to the minutes used so
  far plus that limit before each line (`run-state.sh set`; envoy-peer untouched). `send`
  also reports `sent` for 5 and 10 once `prompted_at` moved; only 6 means not sent.
- **Unhandled ended report got only an info line:** `send` touches `<run>/line-sent`. Resume
  asks to dispatch the brief when it is missing (only READY went out), and asks for a waiter
  when `<dir>/reports/<name>.txt` is not newer than it.
- **Unlisted waiter exit:** the waiter table has an "Any other" row.
- **--no-read:** `send` and `wait` pass it, so pane text never reaches the supervisor.
- **Tests:** a send after a 10-hour gap, a typed-but-stalled send, `--no-read`, and the
  resume cases for never-dispatched, unhandled and handled reports.
