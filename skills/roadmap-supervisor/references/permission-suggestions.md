# Permission suggestions

Learn allow rules from the permission prompts the operator answered in this supervisor and
in every worker session. `scripts/permission-suggest.py` does the work without a model. You
run it and apply the answer.

## Setup (operator, once per machine)

The feature needs two hooks in `~/.claude/settings.json`. The operator installs them:
changing their settings is their decision, not the supervisor's. If they are missing, the log stays empty
and `suggest` prints nothing. Mention that once in the final report and show this snippet:

```json
"hooks": {
  "PermissionRequest": [{ "matcher": "*", "hooks": [{ "type": "command", "timeout": 5,
    "command": "python3 -I <skill-dir>/scripts/permission-suggest.py log" }] }],
  "SessionStart": [{ "matcher": "^(startup|resume|clear|compact)$", "hooks": [{ "type": "command", "timeout": 10,
    "command": "python3 -I <skill-dir>/scripts/permission-suggest.py seed" }] }]
}
```

- `log` records each permission prompt from every session on the machine, workers
  included, in `~/.claude/permission-log.jsonl`: time, cwd, Herdr pane, tool and command.
  It records that a prompt appeared, not whether the operator allowed it. The file is
  mode 600, but it keeps raw commands (up to 1,000 characters), so a token typed inline
  in a command ends up there too. It also answers "allow" for an approved shared script
  (see below); every other prompt gets no answer and the dialog shows as usual.
- `seed` copies the project rules from `~/.claude/project-local-allow.json` into the
  `.claude/settings.local.json` of each git project a session starts in.

## When to run it

1. After each milestone or phase merge, before the Reporting message.
2. At cleanup, before `pending-watch.sh close`, so the item reaches
   `pending-decisions.final.md`.

When the last item is merged, both points are the same moment: run it once, at cleanup.
Never run it on an ordinary wake-up.

## Steps

```bash
python3 -I <skill-dir>/scripts/permission-suggest.py suggest <dir>
```

- **Nothing printed:** no new rule reached the threshold (3 prompts since the supervision
  started). Do nothing more.
- **Output printed:** the script already added the ledger item through
  `pending-watch.sh add`. The first line is its `D<n>`. Tell the operator the `D<n>` in one
  chat line. The item blocks no work, so open no dialog for it. Pass on any stderr warning
  from `add`, such as no watcher running, as `add` itself would require.
- **Exit 1:** the ledger add failed and nothing was marked. The next run proposes the same
  rules again.

## What gets proposed

Only shapes on an allowlist, each still checked by the operator:

- `global` rules, written to `~/.claude/settings.json`:
  - commands that only read, used without a subcommand, such as `ls` or `jq`;
  - a subcommand with a read verb and no risky word, such as `herdr tab get`, `git status`
    or `gh pr view`. `test`, `build`, `vet` and `check` count as reads even though they run
    the project's own code;
  - MCP tools whose action starts with `get`, `list`, `read`, `search`, `find`, `describe`,
    `view` or `show`.
- Script rules: the absolute path of an existing script, resolved against the cwd it ran
  in, never in a temp or system folder. The script labels each one and gives the reason:
  - `shared`, for a script other repos can reuse: it belongs to a skill, the same path was
    prompted in two or more project folders, or git tracks it.
  - `project`, for this repo only: it is outside a git repo, sits in a scratch folder
    (`tmp`, `temp`, `scratch`, `plans`), names its own repo's absolute path, or is not
    committed.

  The label is a guess from those signs, not a reading of what the script does. The
  operator changes it in the answer with `P<n>:chung` or `P<n>:riêng`.

The script skips commands with substitution, redirection into a file or secret-looking
text, wrappers and inline code (`timeout`, `nohup`, `-c`, `run`, `dlx`), rules already
allowed or denied, and rules proposed before. The allowlist narrows what reaches the
operator. It does not make a rule safe, so the question asks them to read each line.

## Applying the answer

Record the answer as usual, then:

| Operator says | Run |
|---|---|
| some IDs, for example `P1 P3` | `apply <dir> P1 P3`, then `decline <dir> D<n>` |
| an ID with a scope, for example `P2:chung` | pass it as written: `apply <dir> P2:chung` |
| `tất cả`, all | `apply <dir> D<n>` |
| `không`, none | `decline <dir> D<n>` |

`D<n>` stands for every rule of that item that is still proposed. `apply` backs up
`~/.claude/settings.json` first and keeps the newest three backups. A rule takes effect in
sessions started after it is applied, so the next milestone's workers benefit. A declined
rule is never proposed again for this `<dir>`.

Where each scope is written:

- `global`: `~/.claude/settings.json`.
- `project`: `~/.claude/project-local-allow.json`, which `seed` copies into each project.
- `shared`: `~/.claude/shared-allow/` (`rules.json` and `files/<sha256>`). A rule is kept
  as a path from the project root, with a copy of the approved script. The folder is local
  to this machine and shared by every install of the skill. It sits outside every project,
  so a session that may edit files in a repo, this one included, cannot approve a script.
  `apply` also allows the script in the repo it came from.

## Shared script rules in another repo

With the `log` hook installed, nothing needs to run. When a session in any repo or git
worktree asks to run a shared script, the hook allows it without a dialog if all of these
hold:

- the Bash command is exactly one run of the script: `<interpreter> <script> [args]` or
  `<script path> [args]`, written only with letters, digits, spaces and `_ . / : = , @ + -`.
  Anything else gets the dialog as usual: a compound command, a pipe, any redirection
  (`2>/dev/null` included), `cd … &&`, a `VAR=…` prefix, and any quote, `#`, `$`, `\` or
  `~`, because the hook must never read a command differently from bash;
- the script's path from the git root of the session's cwd (a worktree root counts) and
  its interpreter match a stored shared rule, and its current content is one of the
  approved copies;
- no deny or ask rule in `~/.claude/settings.json` or the project's `.claude/settings.json`
  or `.claude/settings.local.json` covers it, whether the rule names the script by its
  absolute path or the way the command is typed. A bare `Bash` rule covers every command.

The hook writes no settings file. A script with other content gets the dialog; `sync`
below shows how to compare and approve it.

### `sync`, for a machine without the hook (operator)

The operator runs this in a repo before starting a session there. Do not run it for them
in a repo they did not name, and leave `--accept` to them: approving new script content
is their decision.

```bash
python3 -I <skill-dir>/scripts/permission-suggest.py sync [<project-dir>]
```

- For each shared script that exists at the same path with an approved content, `sync`
  adds its rule to `<project>/.claude/settings.local.json`.
- A script with other content is not allowed. `sync` prints the `diff` command against the
  approved copy and the `sync <project-dir> --accept <path>` command that approves it.
- A rule an earlier `sync` added is removed when its script changed or is gone. Rules the
  operator wrote stay.

When `suggest` prints on stderr that a repo has approved shared scripts that are not allowed
yet, pass that line on to the operator. With the hook installed the scripts are allowed anyway,
including in worktrees a session creates after it starts. Without it, a session in a new
worktree has another project path and needs its own `sync <worktree>` before it starts.

Tests: `scripts/tests/test-permission-suggest.sh`.
