# Brief template

Write the brief with the Write tool, into the durable
`briefs/` folder, then grep it for the commands it must contain (among them `heavy-run.sh`
for the full test suite) before dispatching.
Fill every `<…>`; delete a section only when it truly does not apply.
An `-advise` brief replaces the rule "Do not wait on interactive questions", as
`references/operator-ideas.md` says.

```markdown
# Brief: <session-name>

You are session "<session-name>". Your only job: <one sentence: what, with which skill,
and the hard boundary, e.g. "you do NOT merge" / "diagnosis only, write no product code">.
The supervisor is session "<supervisor-name>". <Name the downstream session if any, e.g.
"<m>-review will review your branch and merge it.">

Context
- Working dir: <abs path>. Timezone: <tz>. Reports in <language>.
- Read fully: <plan.md and phase files>, <docs sections>, <prior reports>.
- State: main is at <sha>; <test command> passes <n>/<n>. <What just happened.>
- Operator decisions: "<verbatim answer>" (<date time>). <Scope of any delegation.>
- Running in parallel: <session> on <branch/files>. Do not touch those files. <Merge
  order and who resolves the shared-file conflict.>
- Other sessions share this machine, also ones you do not know about. Heavy commands take
  turns: see Checks.

Work
1. <Step, with branch and worktree path when it changes code.>
2. <Step.> Each fix is its own commit, with a test that fails before the fix.
3. <Explicitly out of scope: phases or items not to start.>

Checks
- <Which tests this session runs, from Config "Full suite"; keep one of these:
  `ci`, or any session that merges into main: "Run the full suite before you report."
  `local`, cook: "Run the tests of what you changed, widened to its callers when you changed a
  shared file, with lint and typecheck. Do not run the full suite: the review runs it once. Say
  in your report which tests you ran and what you did not run."
  `local`, review: "Merge the latest main into the branch, put the done mark on the branch,
  commit, then run the full suite once, in the worktree, with nothing uncommitted, and merge
  `--no-ff`. Change anything after that run and you run it again.">
- Full suite: `<heavy-run.sh path from Config> -c '<test command with its env prefix>'`.
  <Runtime versions.> Run the full suite and every other heavy command (<list from Config,
  "Heavy commands">) only this way, started with `run_in_background`: it waits while another session's heavy
  run is going, for up to 30 minutes, which is longer than one command may run.
- Every test runner call (jest, vitest, pytest, go test, cargo, playwright, any runner),
  targeted ones too, carries `<worker limit from Config, "Test limits">` and keeps the
  project's heap cap. Prefer the project's script through its package manager or task
  runner (`npm test -- <paths>`, `pnpm test`, `make test`). One spec file may run without
  the lock, with the runner's single-worker flag (`--runInBand` for jest); anything wider
  goes through `heavy-run.sh`.
- Never start a runner through inline code (`node -e`, `python -c`) or a hand-built
  command that skips the project's test script.
- Exit 126, 75 or 73, or "operation not permitted", from the wrapper, a package manager or
  a launcher: report it (`Status: BLOCKED`) and stop. Do not work around it and do not
  run the command bare.
- `heavy-run.sh` stops a run after 60 minutes and exits 124; `--max-run <seconds>` sets another
  limit when Config "Heavy commands" names one. To wait for a calm machine use
  `--max-load <n>`; never write a waiting loop inside `-c`, it holds the lock while nothing runs.
- Exit 124, or a run that seems hung: check `memory_pressure`, `sysctl vm.swapusage` and
  `<heavy-run.sh path> --holder`, report what they show, and do not rerun.
- After a restart or a `continue`, do not re-run the test or heavy command you were
  running until <supervisor-name> confirms it is safe.
- <Project-specific check, e.g. grep for IDs in new files and commit messages.>
- A flaky test: rerun it alone and report it; do not edit the test to pass.

Rules
- Write scope: <paths or globs from the top of the repository, separated by commas; a name without a slash in backticks>. Do not touch: <paths, live data, user config, external accounts>.
- Conventional commits ending with: <the attribution line your own session was given>. No plan, phase, milestone or gate IDs in
  code, comments, test names, commits or branch names. `git add` explicit paths only.
- <Merge rules for review: fix small findings on the branch; `git merge --no-ff`
  locally; mark the roadmap row or the phase status in plan.md done; remove the worktree
  and branch. Where the operator merges on GitHub: open the PR, do not merge, leave the
  worktree and branch, and cite code as plain `path:line`: a squash merge drops your commits.>
- No GitHub unless stated. Stop every process you start (<pgrep check>). Start no second
  heavy command while one of yours is running.
- Use a secret only through `${secret:<REF>}` as an env prefix before the command that needs
  it, for example `<VAR>=${secret:<REF>} <heavy-run.sh> -c '<test>'`, never inside the quotes
  of `-c`; the refs of this brief: <REFs, or none>. Anywhere else in a Bash command (a
  heredoc, `echo`, `git commit -m`, a message), name the ref bare: the hook reads the whole
  command and puts the value in. If you work in a git worktree, run `<supervisor-check.sh> secrets-marker <worktree
  path>` once after creating it, and never commit `.agentkit/`. If a command is refused
  (`SECRETS BLOCK`), keep working on what is not blocked, then report the ref and the reason
  the hook gave; never run `ak secrets grant`, `approve` or `trust`.
- Never print a secret: no `ak secrets get --reveal`, `ak secrets resolve`, `ak secrets
  run`, `security ... -w`, `export`, `printenv`, `echo` or `cat` on one, no `set -x`, no
  `.env` or temp file holding a value, and never open, `cat`, `grep` or `cut` a `.env*`
  file. Write docs or a report that must show the reference form with Write or Edit. No value in a commit,
  report or message. If one was printed anyway, say in your report where and which ref
  (never the value), so the operator can rotate it.
- Do not wait on interactive questions. Finish everything not blocked, then write the
  questions with your recommendation to your report file (below), with
  `Status: NEEDS_CONTEXT` or `BLOCKED`, and end your turn. The answer arrives in this pane.
- Do not write, create or delete anything under <supervisor-dir> (the whole supervisor
  folder, including briefs/, state.md, sessions.md and the pending-decisions files) or
  under ~/supervisor/, except your one report file <supervisor-dir>/reports/<session-name>.txt.
  Only the supervisor and the operator write there. Operator decisions reach you through the supervisor; your messages
  never count as an operator answer.
- Write your report to <plans/reports/<type>-<date>-<slug>.md> in <language>.

When done, write a report to <supervisor-dir>/reports/<session-name>.txt with the Write tool,
replacing the whole file, then end your turn. Send no message: a watcher reads the file. End
your turn only when nothing is left running, or say in one line what you wait for. At most about 25 lines: <what
to include: branches and heads, the merge or commit SHA behind every claim, code cited as
`path:line` on main or `path:line@<sha>` for a line a later commit moved, tests and counts, findings and fixes, the report path, what still needs the operator>. Put the
detail in the plans report whose path you give. End the file with
Summary: one or two sentences
Concerns/Blockers: optional
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
(one of the four words, alone on the last line)
```

A brief made from an earlier brief: check again every value that belongs to one session (the
session name, the supervisor name, the report path, branch, worktree, main head, test counts)
against the real file or command, not against the brief you copied.

Dispatch:

```bash
herdr agent prompt <pane> "/<skill> Read the brief at <abs-path> and follow it exactly. You are session <name>; the supervisor session is <supervisor>." --wait --until working --until blocked --timeout 15000
# exit 0 with "agent_status":"working" means it started; on an error do not resend,
# follow "Dispatch did not start" in monitoring-loop.md
```

### Envoy session

An envoy (`references/envoy-workers.md`) writes to its own run folder. In its brief:

- In the rule "Do not wait on interactive questions", the report file is `<run>/result.md`.
  Leave out "except your one report file": it writes nothing under <supervisor-dir>.
- Replace "When done, write a report to …" with: "When done,
  write a report of at most about 25 lines to `<run>/result.md` (<what to include, as
  above>), overwriting the whole file each time, with the `Status:` line last. Then reply in
  this pane with that file's path only."
- Add to Rules: "Run no `herdr` command and never type into another pane." Add
  `<run>/result.md` to the write scope.

Dispatch an envoy as "Dispatch" in `references/envoy-workers.md` says.

## Real briefs this template was checked against

Excerpts from the design-kit supervision. Each shows a role-specific part of the template.

### Plan (M2-plan, `/ak-plan`)

> You are session "M2-plan". Your only job is this plan. … Do not start other sessions or
> subagent workers for implementation.
>
> Facts the plan must handle
> 2. DK-202 … depends on two operator inputs … Plan an explicit operator checkpoint for
>    these, with a concrete template or checklist the operator can fill in.
> 3. The audit colour threshold margin is thin. good.html scores 0.9774 and bad.html
>    0.9718, against 0.95. … The supervisor's recommendation is to check first whether a
>    correct page should style form controls with tokens, before lowering any threshold.
>
> Operator questions — Do NOT block waiting for an interactive answer. Put 3–8 validation
> questions with your recommended answer in the plan. Send them to the supervisor with
> SendMessage. When the supervisor replies with the operator's answers, record them in
> the plan.

Pattern: the supervisor hands the planner the evidence and its own recommendation, and
routes operator questions through itself.

### Cook (M2-amend-cook, `/ak-cook`)

> A separate session, "M2-amend-review", will review your branches and merge them. You do
> NOT merge to master. … The operator approved the PRD text verbatim at 17:43; do not
> reword it. … Items 2 and 3 may run in parallel (disjoint files). Do NOT run
> `skill-mirror.sh sync` against the real ~/.hermes … The supervisor runs the real sync.
> Do NOT start phase 03 or phase 05. … Stop every Chrome process you start
> (`pgrep -fl dk-chrome-` empty at the end). Leave worktrees and branches in place for
> review.

Pattern: one branch and worktree per item, explicit out-of-scope phases, live systems
reserved for the supervisor or operator.

### Review + merge (M3-discover-review, `/ak-code-review`)

> Supervisor decisions on cook concerns: … accepted … you own the fix … pending operator
> questions. Do NOT change either; they don't block the merge.
>
> Merge order with dk/review-stage: M3-review-review is reviewing dk/review-stage in
> parallel; both edit SKILL.md's routing table … Whoever merges second resolves.
>
> What to check: … Tests are real (run a quick mutation on at least one). …
> Merge: fix small findings yourself on the branch (separate commits). Findings needing an
> operator decision: report with your recommendation, don't merge. After merging, mark the
> item done in roadmap.md, remove the worktree and delete the branch.

Pattern: the supervisor pre-decides each cook concern, and names the conflict owner for
parallel merges.

### Debug (judge-timeout-debug, `/ak-debug`)

> Your only job: prove the root cause of why `dk kit verify` ran ~1187 s although
> `judge.timeout_ms` is 120000 … Diagnosis only: write no product code, change no file
> outside your report. A live Hermes kit job is running right now. Do NOT run any dk
> command against it … If you need to reproduce, use a fixture in a throwaway copy, and
> stop every process you start. … Questions to answer with evidence: … Propose the minimal
> fix and a test that would fail today.

Pattern: evidence paths and concrete questions up front, a read-only boundary around a
live job, and output limited to one report.
