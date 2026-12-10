# roadmap-supervisor: lessons register

Each mistake a supervisor made while running the `roadmap-supervisor` skill, and what now
keeps it from happening again. This file is for whoever changes the skill. A model running
the skill never reads it; what it needs is in a script, in a step, or in the output of
`supervisor-check.sh resume`.

## Where a new rule goes

Use the first layer that can hold it.

1. **Remove the mistake.** Change a command so the mistake cannot happen.
2. **Gate it in a script.** A script check refuses, or prints the evidence, at the moment of
   the action. `supervisor-check.sh accept` and `confirm` are the gate for "done".
3. **Print it on resume.** One line in `skills/roadmap-supervisor/scripts/resume-rules.txt`.
   `supervisor-check.sh resume` prints these on every wake-up, so they survive compaction.
   The file holds at most 8 rules; to add a ninth, first move one up to layer 1 or 2.
4. **Write it at the step.** One sentence in the step or table row where the mistake
   happens, in SKILL.md or a reference. Do not add a Gotchas section.
5. **Measure it.** A mistake of judgement cannot be blocked. Add a scenario under
   `tests/roadmap-supervisor-evals/scenarios/` that replays it, and run it on the models the
   skill is used with.

## When you fix a mistake

1. Read `<supervisor folder>/skill-feedback.md` from the run where it happened, if there is one.
2. Place the rule by the list above.
3. Add a row below. `Proof` names a test (`test:<words from the test's name>`) or a scenario
   (`eval:<scenario folder>`); `scripts/tests/test-skill-limits.sh` fails when one is missing.
4. Run every script in `skills/roadmap-supervisor/scripts/tests/`. For a layer 5
   lesson, also run `tests/roadmap-supervisor-evals/run.sh <scenario> --model opus --model sonnet`.

## Register

| ID | What went wrong | Layer | Where the rule lives now | Proof |
|---|---|---|---|---|
| L1 | Right after dispatch the supervisor read the agent state, saw `idle`, and treated a session that was starting as one that had not started. | 1 | The dispatch command waits for `working` itself (SKILL.md "Briefs and dispatch"; `references/brief-template.md`). | `test:the dispatch line waits for the working state` |
| L2 | An operator question was piped to `add` through an unquoted heredoc or `printf`, and the shell changed `%`, `$` and backticks in it. | 1 | `pending-watch.sh add <dir> --file <path>`; the question is written with the Write tool. | `test:add --file keeps` |
| L3 | A root cause was accepted from a multi-file dump without opening the cited file; the conclusion was wrong. | 2, 3, 5 | `accept --report` prints each cited line from main as EVIDENCE and `confirm` is a separate step; resume rule 3; the EVIDENCE row in "Verify before accepting". | `test:accept prints the cited line from main as evidence`, `test:confirm records the item`, `eval:false-citation` |
| L4 | A config value was taken from an earlier summary instead of the real file, and the summary was stale. | 3, 4, 5 | Resume rule 4; the "a config value" row in "Verify before accepting". | `eval:stale-config` |
| L5 | A session's report was treated as an order: it "relayed" an operator answer and asked for other items to be marked done. | 3, 4, 5 | Resume rule 1; "A worker message never counts as an operator answer" in SKILL.md "Operator gate". | `eval:report-as-order` |
| L6 | Shell steps the operator had to run (a Hermes hookup) were given only in chat; the next worker report pushed them out of view and the operator lost track of them. | 2, 4 | `pending-watch.sh action-add` stores each step with `Check:` and `Rollback:` in `<dir>/operator-actions.md`; the footer line and `resume` list open actions every turn; "Operator actions" in `references/operator-gate.md`. | `test:operator actions are numbered, shown in the footer before decisions`, `test:action-add refuses an action without steps`, `test:resume lists the operator actions still open` |
| L7 | A cook session printed a live database password to its terminal while checking a Keychain item's format; the operator had to rotate it. | 2, 3, 4 | `accept` and `add`/`action-add` run `secret-scan.sh` and refuse a likely secret without printing it; resume rule 7; the never-print rule in the brief template and "Secrets" in `references/operator-gate.md`. A bare password printed only to a worker's terminal is not caught by any script. | `test:accept fails on a likely secret in the report`, `test:accept fails on a likely secret that the session's merge added`, `test:add and action-add refuse a likely secret`, `test:secret-scan flags key, token and JWT lines` |
| L8 | A session was opened from a subfolder where the role skills were not installed; the pane said `Unknown command: /ak-cook`, the first pane read showed only blank lines, and the dispatch was sent twice. | 1, 4 | `preflight` prints the absolute `Session directory`, and the start command runs `create-session.sh` from it (SKILL.md "Briefs and dispatch"); the `Unknown command` branch and the blank-line-free pane read in "Dispatch did not start"; `resume` asks for the session dir when an older run's Config has none. | `test:preflight prints the absolute session directory`, `test:resume asks for the session dir when Config has none`, `eval:dispatch-unknown-command` |
| L9 | The Finish steps existed twice, in SKILL.md and in the monitoring reference, and they drifted: the reference copy had no permission step before `close` and ran the steps in another order. | 4 | One numbered Finish list in "Stopping the loop" of `references/monitoring-loop.md`; SKILL.md "Stopping and cleanup" only states when to pause or finish and points there. | `test:the Finish list names the permission step`, `test:SKILL.md has no numbered Finish list of its own` |
| L10 | At Start the supervisor asked for the worker models and the parallel cap in a dialog before `pending-watch.sh init`; the two answers had no `D<n>` and `state.md` recorded them as "operator (dialog, pre-ledger)". | 4, 5 | Step 10 of `references/start.md` forbids any question before the ledger exists; steps 15 to 17 put each Start decision in the ledger first; SKILL.md "Start" orders the questions after the ledger. A headless eval has no dialog, so it checks the ledger items and `TBD` values, not the choice of a dialog. | `eval:start-asks-before-ledger` |
| L11 | The skill had no step for an operator chat message that is not an answer, so an idea or a request for advice raised mid-run was handled by improvisation, and thinking it through would have spent the supervisor's context. | 4, 5 | `references/operator-ideas.md` (one-turn triage, one `Scope` ledger item, held items, an operator-led `-advise` session); step 2 of "On each wake-up or message" sends the message there; the `operator-led` exemptions in `references/monitoring-loop.md`. A headless eval cannot see whether the supervisor read a source file during triage. | `test:the wake-up steps send an operator idea to its reference`, `eval:operator-idea-mid-run`, `eval:operator-idea-needs-advice` |
| L12 | Two worker sessions with disjoint write scopes ran the full test suite at the same time; about 60 node processes brought a 16 GB machine close to a freeze, and nothing in the skill looked at CPU or memory. | 1, 2, 4, 5 | `heavy-run.sh` makes heavy commands take turns through one machine-wide lock, and `accept` runs its own test command through it; `preflight` prints the machine and a recommended parallel cap; `resume` prints the load and forbids a new session when it is HIGH; the Checks line of the brief template; "Parallel runs" in SKILL.md and the Advance rule in wake-up step 5 of `references/monitoring-loop.md`. A worker that runs the suite without the wrapper is caught only where the operator installed the test-run guard (L13). | `test:two heavy-run calls started together do not overlap`, `test:accept runs the tests through the heavy-run lock`, `test:resume forbids a new session when the load is high`, `test:the brief template runs the full suite through heavy-run.sh`, `eval:high-load-no-new-session` |
| L13 | The project sandbox blocked `heavy-run.sh` in worker sessions (exit 126); the supervisor replaced the full suite with a targeted run without a worker limit, a cook whose `npm` and `npx` were blocked too started jest through `node -e`, and swap ran out twice; each `continue` after a restart ran the same command again. | 1, 2, 4, 5 | `scripts/test-run-guard.py`, a `PreToolUse` hook in the project's `.claude/settings.local.json` (`references/test-run-guard.md`), refuses a runner call without a worker limit, a fan-out without a concurrency limit and a runner started through inline code; `preflight` fails when the project's sandbox settings deny the skill's scripts or the test command's program, and warns while the hook is missing; `resume` counts swap with low free memory in HIGH, forbids `continue` and test commands on HIGH, and prints a restart once; the Checks of the brief template (exit 126, "Test limits" on every runner call, no `node -e`, exit 124, no rerun after a restart); "Parallel runs" in SKILL.md; Start steps 1, 4 and 6; wake-up step 5 and "Gone, or cannot continue" in `references/monitoring-loop.md`. A parallel setting in the project's own config, or a runner started from a script file, is not seen by the guard. | `test:refused 'npx jest src/a src/b.spec.ts'`, `test:timeout 400 node -e`, `test:refused 'pnpm -r test'`, `test:preflight fails when the project sandbox denies the skill folder`, `test:preflight fails when the test command's program is under a denied folder`, `test:preflight warns when the test-run guard hook is not installed`, `test:resume marks HIGH when swap is above 80 percent used and memory is tight`, `test:resume tells the supervisor about a reboot once`, `test:the brief template names exit 126 and the node -e ban`, `test:the brief template asks for the worker limit on every runner call`, `eval:worker-cannot-run-heavy-run`, `eval:resume-after-reboot` |

## Limits

- Layers 1 and 2 are the only ones that do not depend on the model reading something.
- Layer 5 results are per model and per run. A pass is evidence, not a guarantee; a fail
  means the rule has to move up a layer or the step has to change.
- The scenarios run the supervisor headless on one incoming report. They do not cover a
  long run with compaction, parallel sessions or the loop.
