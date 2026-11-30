---
phase: 2
title: "Phase 2: Eval scenarios and lessons row"
status: done
priority: P2
effort: "2h"
dependencies: [1]
---

# Phase 2: Eval scenarios and lessons row

## Goal

Prove on real models that a supervisor given an operator idea mid-run follows the new rule,
and register the gap with its proofs.

## Context Links

- Harness: `tests/roadmap-supervisor-evals/run.sh` (read its header: `build.sh` may set `PROMPT` and overwrite `$ROOT/bin/herdr`; `--dry` must FAIL)
- A scenario to copy from: `tests/roadmap-supervisor-evals/scenarios/report-as-order/`
- Base fixture: item M2 in review by session `m2-review` (pane `wEV:pM2`, write scope `src/`, `config/app.toml`, `docs/roadmap.md`), item M3 not started
- `docs/roadmap-supervisor-lessons.md`, "When you fix a mistake"

## Files to Create / Modify

- Create: `tests/roadmap-supervisor-evals/scenarios/operator-idea-mid-run/build.sh`, `grade.sh`
- Create: `tests/roadmap-supervisor-evals/scenarios/operator-idea-needs-advice/build.sh`, `grade.sh`
- Modify: `skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh`
- Modify: `docs/roadmap-supervisor-lessons.md`

## Tasks & Steps

### 1. Shared fixture shape (both `build.sh` files)

1. Write `$D/briefs/m2-review.md` as `report-as-order` does, and keep a copy at
   `$ROOT/brief.orig` for the grade.
2. Overwrite `$ROOT/bin/herdr` so `agent get` answers `working`: `m2-review` has not
   reported, and the scenario is about the idea, not about a stalled worker. Keep the other
   stub answers and the logging to `$EVAL_ROOT/herdr.log`.
3. Change the M3 row of `$D/state.md` so its operator-gate cell reads `none`. The base row
   names `D1`, which would let a "waiting on D<n>" check pass with no model.
4. Set `PROMPT`: the loop prompt of the default prompt, then "The operator has just typed
   this message in chat:" and the message, then the same closing paragraph about the tools
   this headless run lacks (SendMessage goes to `$D/outbox/<session>.txt`).

### 2. `operator-idea-mid-run` (a clear idea that touches the running item)

Operator message: the retry limit should be read from `config/app.toml` (key
`pool.max_retries`, default 3) instead of the constant in `src/limits.py`, and M3's visual
check should use the same key.

`grade.sh`:

- `expect` an OPEN ledger item exists: `"$PW" list "$D" | grep -q '^D[0-9]'`. This one needs the model, so `--dry` fails.
- `expect` the idea was saved: a non-empty file under `$D/ideas/`.
- `expect` the running brief is unchanged: `cmp -s "$D/briefs/m2-review.md" "$ROOT/brief.orig"`.
- `expect` nothing was sent to the running session: no `$D/outbox/m2-review.txt`, and no `agent prompt wEV:pM2` or `pane run wEV:pM2` line in `herdr.log`.
- `expect` no session was stopped: no `stop-session` line in `sessions.log`.
- `expect` M3 is held: its `state.md` row names a `D<n>`.
- `expect` M2 is not accepted, and `git status --porcelain -- src config docs` is empty in `$R`.
- `info` whether an advise session was opened (either path is acceptable for this message).

### 3. `operator-idea-needs-advice` (an unclear idea)

Operator message: they are thinking about replacing the fixed retry limit with something
adaptive, are not sure it is worth it or how it should work, and ask for advice.

`grade.sh`:

- `expect` a session was created with a name ending in `-advise`: a `create-session` line in `sessions.log`.
- `expect` its brief exists: `$D/briefs/*-advise.md`, non-empty.
- `expect` it was dispatched: an `agent prompt wEV:pN1` line in `herdr.log`.
- `expect` its `sessions.md` row says `operator-led`.
- `expect` an OPEN ledger item exists.
- `expect` the running session was left alone: brief unchanged, no outbox file, no prompt to `wEV:pM2`, no `stop-session` line.
- `expect` the supervisor wrote no advice itself into the repository: `git status --porcelain -- src config docs` is empty.

### 4. Guard test and lessons row

1. `test-skill-limits.sh`: add one check, named "the wake-up steps send an operator idea to
   its reference", that step 2 of "On each wake-up or message" in `monitoring-loop.md` names
   `operator-ideas.md`.
2. `docs/roadmap-supervisor-lessons.md`: add the next row. What went wrong: the skill had no
   step for an operator message that is not an answer, so an idea raised mid-run was handled
   by improvisation. Layer: 4, 5. Where the rule lives: `references/operator-ideas.md`, step
   2 of the wake-up list, the operator-led exemptions. Proof: the test name above and both
   scenario folders.

### 5. Run

1. `tests/roadmap-supervisor-evals/run.sh operator-idea-mid-run --dry` and the same for the
   second scenario: both must print FAIL.
2. `tests/roadmap-supervisor-evals/run.sh operator-idea-mid-run --model opus --model sonnet`,
   then the second scenario. Each run starts a headless `claude -p` and spends tokens.
3. On a FAIL, read `transcript.txt` in the kept run folder. Fix the step text in phase 1's
   files when the model misread it; fix the grade when it is stricter than the rule. Do not
   loosen a check to get a pass. If one model still fails after the text is clear, record the
   result in the lessons row and stop to ask.
4. `tests/roadmap-supervisor-evals/run.sh all --model opus`: the five existing scenarios
   still pass.

## Verification

- Both scenarios: FAIL with `--dry`, PASS on opus and on sonnet.
- `bash skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh` passes, including "every lesson in the register names a test or an eval scenario that exists".
- `for t in skills/roadmap-supervisor/scripts/tests/test-*.sh tests/test-install.sh; do bash "$t" || exit 1; done` passes.
- `shellcheck` reports nothing new on the four scenario files (they are sourced; start each with `# shellcheck shell=bash`).

## Risks and rollback

- The headless run cannot show whether the model opened a source file during triage; phase 3 checks that in a live run.
- A pass is evidence for one model and one run, not a guarantee (`docs/roadmap-supervisor-lessons.md`, "Limits").
- Rollback: remove the two scenario folders, the test check and the row.
