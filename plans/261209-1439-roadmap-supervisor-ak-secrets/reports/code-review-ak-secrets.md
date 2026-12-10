# Code review: roadmap-supervisor ak secrets integration

Date: 2026-12-09 (Asia/Saigon). Scope: uncommitted diff in worktree `head-chief-ak-secrets`
(branch `feat/roadmap-supervisor-ak-secrets`, base `main`), 8 files, +424/-47.

## Scope and method

- Files: `scripts/supervisor-check.sh`, `scripts/tests/test-supervisor-check.sh`,
  `references/{start,operator-gate,brief-template,monitoring-loop}.md`, `SKILL.md`,
  `docs/roadmap-supervisor-lessons.md`.
- Ran all six test suites: every one passes (supervisor-check 61/61).
- Ran `preflight` live on head-chief with and without `--secrets` (real `ak`, real pin): the
  Secrets block is right, and without `--secrets` it never FAILs.
- Checked `ak secrets trust|list|grant|revoke|import-env|resolve --help` against what the script
  and the skill text assume. Reproduced `git worktree remove`, the bare-repo layout and `cut`
  behaviour in the scratchpad.

## Hard constraints

| Constraint | Result |
|---|---|
| Scripts never print or write a secret value | Pass for the scripts themselves. `secrets_check` reads only `trust --json` (show mode, read-only per `ak` help: `--refresh/--add/--remove` need a TTY) and `list --json` (the index only), and prints ref names, never hints. `grant-secrets.sh` holds ref names and the repo path only. **But the skill text tells the supervisor to run commands that can leak values: see H1 and H2.** |
| The skill never tells supervisor or worker to run `ak secrets grant/approve/trust` | Pass. Every such line is addressed to the operator. The brief and operator-gate forbid them explicitly. |
| `preflight` without `--secrets` never FAILs on secrets | Pass. Verified live and by test: a missing ak, an unpinned claude or a python crash all give a WARN or a skip and exit 0. |
| Step references after the renumbering | Pass. Checked every `step N` / `steps N to M` in SKILL.md, references/*.md, `supervisor-check.sh` (lines 381, 577), `docs/roadmap-supervisor-lessons.md` L10/L13 and `tests/roadmap-supervisor-evals` (only "Start steps 2 and 3", unchanged). The references inside start.md (4→10/9, 6→15, 9→15/16, 14/15, 19, 17→18/19, 20→7) are consistent. |
| SKILL.md at most 17000 bytes | Pass: 15549 bytes. |

## Findings, ranked

### High

**H1. Start step 7 tells the supervisor to run `cut -d= -f1` on `.env` files. That prints secret material.**
`references/start.md:13`. `cut` prints the **whole line** when a line has no `=`, and the part
before the first `=` when it does. A multi-line quoted value (PEM key, JSON service-account
credential) or a base64 line ending in `=` padding therefore goes into the supervisor's
transcript. Reproduced with harmless data: for `PEM="-----BEGIN…` followed by body lines,
`cut -d= -f1` printed `MIIBfakebodyline` and `ZmFrZQ` (the base64 body without its padding).
This is the L7 incident class (a value printed to a terminal) brought back by the skill's own
instruction.
Fix: list names with an extract that only matches key lines, e.g.
`sed -nE 's/^(export[[:space:]]+)?([A-Za-z_][A-Za-z0-9_]*)=.*/\2/p' <file>`. Better, use only
`ak secrets import-env <project path> --dry-run`, which already prints names without values.
Drop the `cut` advice.

**H2. A secret reference in the test command gets its value substituted, saved in `.check/conf`, printed by `resume`, and shown machine-wide by heavy-run.**
`references/start.md:12,19` (`--test`, baseline `<heavy-run.sh> -c '<test command>'`) and
`references/brief-template.md:66`, `references/operator-gate.md:84`, together with existing
code in `supervisor-check.sh:517` (conf), `:539` (`resume` echoes `test command: $TESTCMD`)
and `heavy-run.sh:137,44,153` (`cmd=` goes into the shared lock owner file, and every other
waiter sees `heavy-run: waiting for PID … (<cwd>: <cmd>)`).
Scenario: the project's tests need `DATABASE_URL`. The supervisor records a Config test
command such as `DATABASE_URL=${secret:P_DB} pnpm test` and runs `setup … --test '<that>'`
in Bash. The hook scans the whole command, single quotes included, and puts the value in.
The value now sits in `<dir>/.check/conf` and is printed on every `resume`. A worker that
follows the brief loosely and writes `<heavy-run.sh> -c 'DATABASE_URL=${secret:P_DB} …'`
(the ref inside `-c`, the same prefix style as `JEST_WORKERS=1` in test commands) puts the
value in `~/.local/state/roadmap-supervisor/heavy-run.lock/owner`. Every other session and
supervisor waiting on the lock then prints it.
The other way round: when the hook does not substitute (the reference reaches `accept` from
conf), `bash -c` reads `${secret:REF}` as substring expansion of an unset `$secret` and
expands it to an empty string. The tests then run with an empty variable and fail or pass
against a default, silently.
Fix: (a) say in start.md steps 6 and 9, the brief and operator-gate that a secret reference
never goes into `--test`, the Config test command, or the inside of `-c '…'`. It goes only as
an env prefix before the wrapper, as `<VAR>=${secret:<REF>} <heavy-run.sh> -c '<test>'`, and
for `accept` before `supervisor-check.sh accept …`, since the env is inherited down to
heavy-run's `bash -c`. (b) Defence in depth: have `setup`/`preflight --test` refuse a test
command that contains `${secret:` or that `secret-scan.sh` flags, and have heavy-run record
only the program name, or a redacted line, in `cmd=`.

### Medium

**M1. A ref name in the `${secret:…}` form inside any Bash command, not only `cat <<EOF`/`echo`, sends the value into ledger items, actions and commit messages.**
`references/operator-gate.md:111-113`, `references/brief-template.md:72-76`,
`references/start.md:17`. The rule covers only "brief, doc or report … with `cat <<EOF` or
`echo`". Ledger items and actions can only be written through Bash
(`pending-watch.sh add/action-add`), and workers commit with `git commit -m` in Bash.
Scenario: a worker reports a `SECRETS BLOCK` naming `${secret:P_DB}`. The supervisor quotes
that form in `pending-watch.sh add …`, the ref is granted, and the value lands in
`~/supervisor/<project>--<session>.md`. `secret-scan.sh` catches only value shapes it knows.
The same happens to a worker's `git commit -m "use ${secret:P_DB} for …"`, which puts the
value into history on main.
Fix: state the rule once, generally: "In any Bash command (ledger `add`/`action-add`,
`git commit -m`, `SendMessage` drafts written through Bash), name a ref bare (`P_DB`), never
in the `${secret:…}` form. Use that form only where you want the value." Put it in both
operator-gate and the brief.

**M2. The brief's never-list misses `ak secrets resolve` (and `ak secrets run` with a command that prints its env).**
`references/brief-template.md:72`, `references/operator-gate.md:89`. `ak secrets resolve
--help`: "Release a secret to the fingerprinted agent that spawned ak". Run by a worker under
a granted claude, it returns the value to stdout, into the transcript and pane. `ak secrets
grant --help` says the same: "the model can run the same binary that resolves
${secret:NAME}, so it can read any value it is granted."
Fix: add `ak secrets resolve` and `ak secrets run` to both never-lists.

**M3. Step 7 is ordered against itself. Read literally, "stay on this step" deadlocks Start, and nothing makes the secrets gate survive a compaction.**
`references/start.md:15-16,37`. Step 7 says "After step 10, run grant-script … add an
operator action", then "When the operator says it is done … stay on this step". The action
cannot exist before the ledger (step 10) and `setup` (step 9). An LLM that stays on step 7
never reaches them, and one that goes on has to come back later from memory. Config also has
no `TBD` for this gate. After a compaction, `resume` (which sends you back to steps 15–20
only on `TBD`, `supervisor-check.sh:577`) goes straight to the monitoring loop. Step 20's
"the `--secrets` preflight passes" gate is then never seen again, and sessions can open while
grants are missing.
Also, the `.env` import is decided in step 15, while the grant action is added "after step
10". The operator can run `grant-secrets.sh` before the refs are stored. Whether `ak secrets
grant` refuses an unknown ref is unverified. If it does, `set -e` stops the file at the first
line.
Fix: move the grant-script/action/check bullets to a step after 15/16, or state the order
plainly: import answered → refs stored → grant-script → action → Check. Write
`secrets check: TBD` into Config until the `Check:` passes, so the existing resume
TBD → steps 15–20 → step 20 path enforces it.

**M4. `secrets-marker` leaves an untracked `.agentkit/` that blocks `git worktree remove` and invites `git add -A`.**
`supervisor-check.sh:909-922`. The review role "removes the worktree and branch"
(`SKILL.md:86`). Reproduced: with an untracked `.agentkit/ownership.json`, `git worktree
remove ../w` fails with "contains modified or untracked files, use --force" (rc 128). The
reviewer then either stops or learns to use `--force`, which also throws away real untracked
work. In repos that do not ignore `.agentkit/` (head-chief does, through `.gitignore:15`;
others may not), the script only prints a warning that a worker may never read.
Fix: when `git status` shows `.agentkit`, append `/.agentkit/` to
`$(git rev-parse --git-common-dir)/info/exclude`. It is local and never committed, and one
line covers every worktree. Alternatively, tell the review role to delete
`.agentkit/ownership.json` before `git worktree remove`.

**M5. A ref added mid-run is missing from `grant-secrets.sh`, so it breaks again after the next Claude Code update.**
`references/operator-gate.md:106-109` against `references/monitoring-loop.md:189-193`.
Mid-run refs are granted by a one-off line and added to Config `Secrets`, but
`grant-secrets.sh` is not regenerated. The stale-pin recovery says "run `bash
<dir>/grant-secrets.sh`". After the re-pin, the mid-run ref has no grant for the new
fingerprint and blocks every worker again, with the same "needs approval" reason but a
different cause.
Fix: whenever Config `Secrets` changes, run `grant-script` again with the full list, and have
the operator-gate line point at the file instead of a hand-written `ak secrets grant`.

### Low

**L1. `secrets-marker` guesses the main checkout as `dirname(git-common-dir)`.**
`supervisor-check.sh:913`. This is wrong for a bare-repo-plus-worktrees layout. Reproduced:
it reports the parent of the bare repo "has no .agentkit/ownership.json; it is not an AK
project (operator: ak init)", which sends the operator to the wrong fix. It is also wrong for
`--separate-git-dir` and for submodules. It fails safe.
Fix: take the first non-bare entry of `git worktree list --porcelain`, or read `repo=` from a
supervisor `conf`.

**L2. The python crash path loses its own output.**
`supervisor-check.sh:291`. `os._exit(3)` skips the stdout flush, so a partial `Secrets:`
block disappears. With `--secrets`, the user sees "python3 failed or is missing" even when
python exists and only `sha256()` hit a PermissionError, or a non-string `path` came from a
future `ak` JSON shape.
Fix: flush first (`sys.stdout.flush()` in the hook), or catch around the pin block and report
`pin: unknown (<error type>)`.

**L3. `wired` is a substring test.**
`supervisor-check.sh:307`. A hook wired only for `WebFetch`, or one sitting in a disabled
block, counts as `ok`. A hook wired at user level (`~/.claude/settings.json`) counts as
missing, a false strict FAIL. Acceptable for a preflight, but the Fix text should then not
send the operator to `ak init`.

**L4. The skill tells the supervisor to run raw `ak secrets list --json`.**
`references/start.md:13,14`, `references/operator-gate.md:88`. The index is global, so this
puts every ref on the machine (all projects) and each value hint (a public prefix plus the
**last 4 characters**) into the transcript. That is not a value by ak's definition, but it is
more than the step needs.
Fix: check refs with `preflight --secrets '<REF>…'`, which prints only names and ok/MISSING,
or filter the JSON to `.ref`.

**L5. The import recipe's details.**
`references/start.md:14`:
- The `--dry-run` plan shown to the operator is a directory import, which covers `.env.local`,
  `.env.production` and so on, with unprefixed names. The command actually run imports only
  `.env`, with renamed keys. The operator approves a plan that differs from what runs.
- `--project` is documented as "Directory import" only. On a file import it may be ignored, so
  the recorded project becomes the mktemp directory.
- Lower-case keys become refs that `valid_ref` rejects.
- A kill between `mktemp` and `rm` leaves a plaintext copy in `$TMPDIR`. Add
  `trap 'rm -f "$t"' EXIT` inside a subshell.

**L6. Two wording points that confuse the LLM reading the skill.**
- `SKILL.md:144` says the operator grants "once at Start", but operator-gate and
  monitoring-loop require more grants mid-run and after re-pins. Say "at Start, and again when
  an operator-gate item asks".
- The auto-allow WARN (`supervisor-check.sh` WARN text, `start.md:15`) asks the operator to
  "restart Herdr". That likely kills the supervisor's own pane and any running workers (and
  other supervisors' workers). Say so, or check whether new panes read the shell profile
  without a restart. Also, preflight reads the supervisor's own environment, which is only a
  proxy for the workers'.

**L7. `grant-secrets.sh` is added to the run `.gitignore` only when that file is created.**
`supervisor-check.sh:515` writes it only when it is missing. Runs set up before this change
can commit `grant-secrets.sh`. It holds no value, only ref names and the repo path, so the
impact is low.

## Edge cases from scouting

- A worktree nested inside the main checkout works without the marker (ak walks up; trial 6b).
  `secrets-marker` still copies the marker, which switches that worktree to its own slot, still
  covered by `--repo`. Fine.
- head-chief ignores `.claude/` entirely, so a sibling worktree has no hook file and no
  settings. That works only because sessions start from the main checkout's session directory
  and keep its hooks. A worker session started with its cwd inside such a worktree would have
  no hook, and per H2 `${secret:REF}` would expand to an empty string.
- `--secrets 'A,B'` and an empty value are refused with exit 2 (tested).

## Test quality

The new tests prove real behaviour. They cover the exact strings, the exit codes, mode 700,
the file body, gitignore coverage, and each of the three marker states. Two gaps:
- No test asserts that the stub list's `hint` (`…abcd`) never appears in the preflight output.
  This is the one "never print" property the script itself owns.
- `secrets-marker` has no test for an untracked `.agentkit` warning, M4 or L1.

## Recommended actions

1. Replace the `cut` advice (H1).
2. Forbid `${secret:` in `--test`, Config test command, and inside `-c '…'`, and add a guard in
   `setup`/`preflight` (H2).
3. Generalise the "never the `${secret:}` form in Bash" rule; add `resolve`/`run` to the
   never-lists (M1, M2).
4. Reorder step 7 and add `secrets check: TBD` to Config (M3).
5. Exclude `.agentkit/` through `info/exclude` in `secrets-marker` (M4); regenerate
   `grant-secrets.sh` whenever Config `Secrets` changes (M5).

## Unresolved questions

- Does `ak secrets grant` refuse a ref that is not stored yet? This decides how serious the
  ordering part of M3 is.
- Do Herdr panes started by `create-session.sh` read the login shell profile? If they do, the
  "restart Herdr" advice is unnecessary and disruptive (L6).
- Does a worker session's hook still come from the main checkout's `.claude/settings.json`
  after it moves into a worktree with EnterWorktree? Trial 6d implies yes for a `cd`.

Status: DONE_WITH_CONCERNS
Summary: The scripts keep their own contracts (they print no value, the preflight stays
non-breaking, the step references and size limit are right, and all tests pass). But the
skill text tells the supervisor to print `.env` lines with `cut`, and it lets a secret
reference reach the test command, conf and heavy-run lock, where the value would be saved
and shown.
Concerns/Blockers: H1 and H2 should be fixed before merge; M1–M5 are workflow gaps that
will bite during a multi-day run.

## Resolution (cook, same day)

- H1: step 7 lists key names only through `ak secrets import-env --dry-run`; opening, `cat`,
  `grep` or `cut` on a `.env*` file is forbidden in start.md and the brief.
- H2: the test command never holds a reference; Config `Test env` is put before the wrapper or
  before `accept`. `setup` refuses a test command holding one (tested).
- M1, M2: one general rule (name refs bare in any Bash command); `ak secrets resolve` and
  `ak secrets run` added to both never-lists.
- M3: step 7 states the order (import, then grant-script, then Check); Config holds
  `Secrets check: TBD` until the Check passes; Resume and step 20 use it. `grant-script` now
  refuses a ref that `ak secrets list` lacks (tested).
- M4: `secrets-marker` adds `/.agentkit/` to the repository's local `info/exclude`; the test
  removes the worktree afterwards without `--force`.
- M5: a mid-run ref regenerates `grant-secrets.sh` with the full list.
- L1 (bare repo via `git worktree list`), L2 (flush before exit), L3 (user settings count),
  L4 (refs checked through preflight), L5 (trap, per-file import), L6 (wording, Herdr restart
  warning): fixed. L7 (old run folders' .gitignore): left; the file holds no value.
