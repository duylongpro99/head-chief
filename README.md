# head-chief

**One Claude Code session to run all the others.**

You have several Claude Code sessions open in one repo: one is refactoring auth, one is fixing a bug, one is writing docs. Soon you are the router, copying context between tabs and asking each one what it is doing. `head-chief` turns one session into the **chief**: the single session you talk to. It finds the other sessions, starts and stops them, sends each request to the right one, and writes every hand-off into a ledger so its reports are based on files, not memory.

[![head-chief intro video](assets/head-chief-intro.gif)](assets/head-chief-intro.mp4)

*41-second intro. Click for the full-resolution MP4.*

## Quick start

```bash
# 1. Install the skills into your project (the CLI lets you pick which ones)
npx skills add duylongpro99/head-chief
```

```text
# 2. In any Claude Code session in that project
/head-chief
```

That session is now the chief. Talk to it in plain language:

```text
what is everyone working on?
start a session to fix the 500 on /login
ask api-tests which branch it is on
stop the docs session, it's done
```

Spawning and stopping sessions needs [Herdr](#requirements) (`HERDR_ENV=1`). Without it, the chief still coordinates sessions that are already running.

## How it works

Every request you send the chief is sorted into one of three lanes:

| Lane | Example | What the chief does |
| --- | --- | --- |
| **CHIEF** | "what is everyone doing?" | Answers directly from the ledger and the live session list (`ListAgents`). |
| **MAIN** | "fix the 500 on /login" | Writes a request log, then forwards the task into a staff session's main context. |
| **SIDECAR** | "which branch is api-tests on?" | Sends a small lookup that keeps the staff session's context footprint low. |

The chief keeps its state in `.orchestrator/` at the project root, created on first run:

```text
.orchestrator/
├── system-prompt.md                  # chief persona, editable per project
├── tracks/
│   ├── INDEX.md                      # fleet board, regenerated on every track write
│   └── <session>/status.md           # mission and timeline of each staff session
└── logs/
    └── <session>/<YYYYMMDD>-<HHMM>Z-<slug>.md   # one file per chief → staff request
```

A staff session writes its answer into the log and ends it with `**STATUS:** DONE` or `BLOCKED`. The chief reports from that log body, and it checks before any action that touches shared state and cannot be undone.

**The chief never writes application code.** Coding always goes to a staff session; the chief only routes, tracks and reports.

## The skills

This repo ships five skills that work together. Install only what you need.

| Skill | Use it when you want to… |
| --- | --- |
| **`head-chief`** | Make one session the orchestrator: session roster, routing, the `.orchestrator/` ledger, consolidated reports, and discussion mode. |
| **`managed-session`** | Start or stop a Claude Code session as a Herdr pane (default, needs `HERDR_ENV=1`) or a herdr core terminal (`--hc`, needs `hc`). Each session's auto-compact window defaults to 400k tokens (`--compact-window` to change it). The chief uses this to spawn staff. |
| **`pr-review-loop`** | Have a separate session review your GitHub PRs and loop review → verify/fix → re-review until approved. Cook mode (run by the implementer), reviewer mode (finds and wakes or restores the implementer session) and `--review-only`. |
| **`envoy-peer`** | Hand one task with acceptance criteria to a different agent CLI (codex, grok, omp, agy, …) in its own Herdr pane, have an independent reviewer pane check it, and loop fix → re-review until accepted. Only the status, a short summary and file paths come back. |
| **`roadmap-supervisor`** | Drive a roadmap of milestones, or one plan of phases, to completion through single-purpose worker sessions (plan, cook, review, debug), each with a brief file. Relays your decisions through a ledger in `~/supervisor` and closes every session it opened. Needs `managed-session`. |

The repo also holds four standalone skills outside the orchestration group: `ak-proposal-review` (review a proposal as a local HTML draft with per-section feedback), `ui-paper-pencil-design` (the paper-and-pencil page style used in the intro video) and `mac-app-leftovers` (find the files that uninstalled macOS apps left behind, with sizes per app, and move them to the Trash; it also runs without an agent through `uv run`, see [its README](skills/mac-app-leftovers/README.md)) and `mac-cleanup` (report what fills the disk with a ready-to-paste delete command per item, and clean it by group: package caches, unused Docker images and stale build artifacts by default, Docker volumes, simulator runtimes, the Claude Desktop VM and app caches on opt-in; also a plain `bash` script, `skills/mac-cleanup/scripts/mac-cleanup`).

## Usage

### Discussion mode

Convene a panel of peer sessions, each with a distinct lens, that argue in barriered rounds and converge on one consensus report:

```text
/head-chief --discussion "<topic>" [--lenses ...] [--roster N] [--scribe <vibe>] [--rounds 3] [--out ...]
```

### Hand a task to another agent kind

```text
/envoy-peer [--kind codex] [--reviewer claude] [--max-rounds 3] "<task>"
/envoy-peer --cleanup --all
```

The session writes a brief with acceptance criteria, opens the envoy in a Herdr pane next to it, and has a reviewer pane (by default the controller's own kind) check the result against that brief. The envoy runs with full permission in the same working tree, so do not edit the tree while a run is going. Each CLI keeps its own credentials: the skill never reads, stores or types them, and a login screen is left for you to finish in the pane. Runs live under `.envoy/runs/` at the git root; the folder ignores itself.

### Review PRs in a loop

```text
/pr-review-loop OWNER/REPO#12 OWNER/REPO#13
/pr-review-loop --review-only OWNER/REPO#12
```

### Supervise a roadmap

To install it into a project, follow [Set up `roadmap-supervisor` in a project, step by step](#set-up-roadmap-supervisor-in-a-project-step-by-step).

Ask a session to "supervise the roadmap" (or run `/roadmap-supervisor`). It shapes the work, opens one worker session per job, picks the skill for each role, and asks you only when a decision is genuinely yours.

Every question it asks you also lands in a ledger file in one shared folder, `~/supervisor/<project>--<session>.md`, so you can answer all running supervisors from one place: write after `Answer:` and save, or type `D3: A` in the supervisor's chat. The supervisor reads only the newly answered items, moves each recorded answer into the project's `pending-decisions.archive.md`, and on stopping moves the ledger back to the project as `pending-decisions.final.md`. The folder needs per-repo access, which `install.sh --project` grants (see [Install options](#install-options)). The ledger commands (`init`, `add`, `answers`, `record`, `seen`, `list`, `close`) are in [`pending-decisions-format.md`](skills/roadmap-supervisor/references/pending-decisions-format.md).

You can also raise an idea, a change or a request for advice in the supervisor's chat while it runs. It saves your message, tells you which items it touches, and adds a `D<n>` for it (an idea outside the supervised work goes to `follow-ups.md` instead, unless you ask to supervise it). Sessions already running carry on with their brief; only items not yet started wait. For an idea that needs discussion it opens a `<topic>-advise` session, and you talk to that session in its own pane; its advice comes back to the supervisor, which tells you the answer to type. Nothing changes until you answer the `D<n>`. A plain question about progress is answered directly. The steps are in [`operator-ideas.md`](skills/roadmap-supervisor/references/operator-ideas.md).

Worker sessions share your machine, so full test suites and other heavy commands take turns: every session runs them through [`heavy-run.sh`](skills/roadmap-supervisor/scripts/heavy-run.sh), one lock for all supervisors on the machine, and the others wait in a queue, first come first served. A run that takes longer than 60 minutes is stopped (`--max-run` changes the limit). The parallel cap the supervisor proposes at Start is computed from the machine's memory (one session per 8 GB, between 1 and 3), and it opens no new session on a wake-up where the load is high. The lock only makes runs wait for each other; a project should still limit the workers of its own local test run (for example pnpm's `--workspace-concurrency` or a vitest worker cap).

While workers run, the supervisor sleeps. [`worker-watch.sh`](skills/roadmap-supervisor/scripts/worker-watch.sh) looks at every worker every 15 seconds without calling a model, and wakes the supervisor only when one has written its report, stopped without one, was cut by a sleep of the machine or a usage limit, waits at a prompt, or is gone. Workers write their reports to files in the supervisor's folder, so renaming the supervisor's session does not lose them.

A Mac that is left alone goes to sleep, and the run stops until it wakes. To keep it going overnight, tell the supervisor in its chat, with a time: "run overnight until 07:00". It keeps the machine awake until then and first asks you the decisions the night will need. Plug the machine in and leave the lid open: with the lid closed on battery it sleeps anyway. Without such an order the supervisor never keeps the machine awake.

A worker tier can also run on another agent CLI. At Start the supervisor lists the envoy kinds it found (preflight's `Envoy kinds:` line); when you answer a tier as `<kind>:<model>`, for example `cheaper=codex:gpt-5.2`, its sessions open as envoy panes through `envoy-peer`'s scripts. Only the `default` and `cheaper` tiers may be envoys, and every review session stays a Claude session (on the strongest tier when it reviews an envoy's work). An envoy runs without a sandbox or permission prompts, and has no test-run guard hook, so install `envoy-peer` and sign the CLI in inside a Herdr pane beforehand; a sign-in screen becomes an operator action for you. The procedure is in [`envoy-workers.md`](skills/roadmap-supervisor/references/envoy-workers.md).

API keys and passwords come only from `ak secrets`: the supervisor and its workers write a reference to a stored secret in a Bash command, and the project's `secrets-inject` hook puts the value in without the model seeing it. At Start the supervisor lists the refs the work needs (named `<PROJECT>_<KEY>`), offers once to import an existing `.env` into the vault, and writes `grant-secrets.sh` into its folder. You run that script yourself, in your own terminal, because ak refuses a grant that an agent runs. It grants each ref to the pinned `claude` binary for the length of the roadmap, in every worktree of the repository. `supervisor-check.sh preflight <project> --secrets '<REF>...'` then has to pass before the first session opens. Unless you set `AGENTKIT_SECRETS_INJECT_AUTO_ALLOW=1` in the shell environment Herdr sessions start from, each command that uses a secret waits for your approval in its pane. When Claude Code updates, the old grants stop working: run `ak secrets trust claude --refresh`, then the script again. The details are in "Secrets" in [`operator-gate.md`](skills/roadmap-supervisor/references/operator-gate.md).

## Requirements

| Requirement | Needed for | Notes |
| --- | --- | --- |
| **Cross-session messaging** (`ListAgents` / `SendMessage`) | Everything | The feature `head-chief` is built on. Needs Claude Code ≥ 2.1.224 (macOS/Linux). If `ListAgents` is unavailable, the skill tells you and stops. |
| **Ledger** at `<project-root>/.orchestrator/` | State | Created automatically by `head-chief`'s `init_ledger.py` on first run (idempotent). |
| **Herdr** (`HERDR_ENV=1`) | Spawning / stopping sessions | Needed by `managed-session`, and so by `roadmap-supervisor`. Without it the chief still manages already-running sessions; it just can't create or stop them itself. |
| **Herdr**, `jq`, `git` | `envoy-peer`, and envoy tiers of `roadmap-supervisor` (optional) | Herdr ≥ 0.8.0 with `HERDR_ENV=1`; there is no fallback outside Herdr. Bash 3.2 or later. |
| **Agent CLIs** (codex, grok, omp, agy, claude) | `envoy-peer`, and envoy tiers of `roadmap-supervisor` | Install and log in to the kinds you want to use. Launch flags for each kind live in `skills/envoy-peer/references/kinds.json`; a kind without a verified row is not offered. |

## Install options

The skills are distributed as [Agent Skills](https://skills.sh), so the `skills` CLI installs them into Claude Code or any of the 70+ supported agents.

```bash
npx skills add duylongpro99/head-chief --all                         # everything, non-interactive
npx skills add duylongpro99/head-chief --skill head-chief            # just the orchestrator
npx skills add duylongpro99/head-chief --skill envoy-peer            # just the cross-kind envoy
npx skills add duylongpro99/head-chief --all -g -a claude-code       # global, Claude Code only
npx skills use duylongpro99/head-chief --skill head-chief | claude   # preview without installing
```

Installed skills live at `.claude/skills/<name>/` (project scope) or `~/.claude/skills/<name>/` (global, with `-g`).

### Set up `roadmap-supervisor` in a project, step by step

This walkthrough links the skill from a local clone of this repo, which is the method that also grants the shared `~/supervisor` folder. The commands assume the clone is at `~/personal/head-chief`; replace that path with yours. Run every command from the root of the project you want to supervise.

**1. Check what the supervisor needs.**

- Claude Code runs inside Herdr: `echo $HERDR_ENV` prints `1`.
- `jq` and `git` are on your `PATH`.
- AgentKit is installed in the project, with the skills the worker roles use: `ak-plan`, `ak-cook`, `ak-code-review`, `ak-debug`, `ak-advise`, `ak-brainstorm` and `ak-project-management` (the full map is in [`role-skill-map.md`](skills/roadmap-supervisor/references/role-skill-map.md)). They may live in the project's `.claude/skills` or in `~/.claude/skills`. Step 4 checks them for you.

**2. Make git ignore what the installer writes.** `install.sh` refuses to create a link or edit a settings file that git would commit. What to add to the project's `.gitignore` depends on whether the project commits its `.claude/` folder:

| The project… | Add to `.gitignore` |
| --- | --- |
| does not commit `.claude/` at all | `.claude/` |
| commits `.claude/` (for example the AgentKit skills, agents and rules) | only the paths below, so the files the project already commits stay tracked |

```gitignore
# local links to head-chief skills (install.sh --project)
.claude/skills/roadmap-supervisor
.claude/skills/managed-session
.claude/settings.local.json
.claude/settings.local.json.bak
```

`settings.local.json.bak` is the copy `install.sh` keeps of your previous settings whenever it changes them. Ignore it too, or it shows up as an untracked file next to your work. Avoid `--force` in a project that commits `.claude/`: the links point to absolute paths on your machine and would be committed.

Check before installing:

```bash
git check-ignore .claude/skills/roadmap-supervisor .claude/skills/managed-session \
  .claude/settings.local.json .claude/settings.local.json.bak   # prints all four paths
```

**3. Install.** Preview with `--dry-run` first if you like, then run it for real:

```bash
~/personal/head-chief/install.sh --project --skill roadmap-supervisor --dry-run
~/personal/head-chief/install.sh --project --skill roadmap-supervisor
```

This does four things:

- links `.claude/skills/roadmap-supervisor` and its dependency `.claude/skills/managed-session` to this checkout;
- grants the shared folder `~/supervisor` in `.claude/settings.local.json` (creating the folder if needed);
- adds the test-run guard hook to the same file;
- records the project in `~/supervisor/.installs`.

`envoy-peer` needs no separate link. When a worker tier runs on another agent CLI, the supervisor finds `envoy-peer` next to its own folder in this checkout.

**4. Verify.** Run the supervisor's own preflight. It checks Herdr, finds the `managed-session` scripts and every role skill, and proposes a parallel cap for the machine:

```bash
bash ~/personal/head-chief/skills/roadmap-supervisor/scripts/supervisor-check.sh preflight "$PWD"
```

It must end with `RESULT: PREFLIGHT PASS`. A line under `Role skills:` that does not start with `ok` names a skill to install. A `Secrets` warning matters only when the workers will need API keys or passwords (see "Supervise a roadmap" above).

**5. Start supervising.** Open a new Claude Code session for the supervisor from a shell inside Herdr, in the project:

```bash
~/personal/head-chief/skills/managed-session/scripts/create-session.sh --p-name myapp-supervisor --s-name myapp-supervisor --compact-window 200000
```

The supervisor runs for days and reads its whole context again each time it wakes, so it gets a smaller auto-compact window than the 400,000 tokens other sessions use; its state is in files and survives a compaction. A session that was already open does not see the new skills. In the new session, run `/roadmap-supervisor`, or ask it in plain words, for example "supervise the roadmap in docs/roadmap.md" or "supervise the plan plans/<plan-dir>". The supervisor starts its own `/loop`. If it cannot, it gives you the exact `/loop <prompt>` line to type.

**Later.**

| To… | Run |
| --- | --- |
| Get a newer version of the skill | `git -C ~/personal/head-chief pull`. Every linked project uses the new code at once; do it when no supervisor is mid-run. |
| Apply a setting a pull added (such as a new hook) | `~/personal/head-chief/install.sh --sync-settings` |
| Add items to a finished supervision | Ask the supervisor in a new session: "reopen the supervision in plans/<folder> and add …". What was accepted stays accepted. |
| Read what supervisors reported about the skill | `~/personal/head-chief/skills/roadmap-supervisor/scripts/collect-feedback.sh --scan ~/personal` |
| Remove it from the project | `~/personal/head-chief/install.sh --uninstall --project --skill roadmap-supervisor`. This removes the link, the grant, the hook and the registry line. It keeps `managed-session` and never deletes `~/supervisor`. |

### Install, update and uninstall across repos

There are three ways to install a skill into a project. Pick one per project and skill, because a symlink and a copy cannot share the same folder.

| Method | Install | How updates arrive | Update | Uninstall |
| --- | --- | --- | --- | --- |
| Symlink per project | From the consumer repo root: `~/personal/head-chief/install.sh --project --skill <name>` | The link follows the checkout's current HEAD | `git -C ~/personal/head-chief pull` updates every linked repo at once | `~/personal/head-chief/install.sh --uninstall --project --skill <name>` |
| Symlink global | `~/personal/head-chief/install.sh --skill <name>` (links into `~/.claude/skills`) | Same as above | Same as above | `~/personal/head-chief/install.sh --uninstall --skill <name>` |
| `npx skills` copy | `npx skills add duylongpro99/head-chief --skill <name>` (add `-g` for global) | Only after a push to the default branch on GitHub | `npx skills update <names>` | `npx skills remove <names>` |

- **Symlinks follow HEAD.** Never switch branches in `~/personal/head-chief` while a supervisor or another session uses a linked skill: it changes the skill under every running consumer. Develop in a worktree (`git worktree add ../head-chief-<topic> -b <branch> main`), and pull `main` only when no supervisor is mid-run.
- **Dependencies.** `roadmap-supervisor` needs `managed-session`. It declares this in its frontmatter (`metadata.requires`), and `install.sh` links the dependency too (`adding dependency managed-session (required by roadmap-supervisor)`). If the project already has `managed-session` in any form (a copy, or a link to another clone), it is left as is, even with `--force`; name it with `--skill managed-session` to relink it. `install.sh --uninstall` removes only the skills you name. `npx skills` does not read `requires`, so name both: `npx skills add duylongpro99/head-chief --skill roadmap-supervisor --skill managed-session`.
- **Find every consumer.** Symlinks into this checkout, or into any other clone whose path ends in `head-chief`:

  ```bash
  find ~ -maxdepth 6 -path '*/.claude/skills/*' -type l -lname '*head-chief/skills/*' \
    -exec sh -c 'printf "%s -> %s\n" "$1" "$(readlink "$1")"' _ {} \;
  ```

  `npx skills` copies are recorded in each project's `skills-lock.json`: run `grep -l head-chief **/skills-lock.json` (zsh, or bash with `shopt -s globstar`) from a parent folder.
- **Relink a link that points into another clone.** From the consumer repo root, run `~/personal/head-chief/install.sh --project --force --skill <name>`. `--force` replaces only symlinks, never a real folder.

### Access to the shared supervisor folder

Installing `roadmap-supervisor` with `--project` also lets that repo's Claude sessions use the shared folder `~/supervisor` (override with `SUPERVISOR_HOME=/abs/path`). It:

- creates the folder;
- adds it to `<repo>/.claude/settings.local.json` under `permissions.additionalDirectories`, keeping other keys and the file's mode, and saving the previous file as `settings.local.json.bak` when it changes;
- records the repo in `~/supervisor/.installs`;
- adds the test-run guard to the same file: a `PreToolUse` hook that refuses a test run without a worker limit ([`test-run-guard.md`](skills/roadmap-supervisor/references/test-run-guard.md)). Uninstall removes it and keeps any hook of your own.

This needs `jq`. Without it, `install.sh` exits 1 and prints the JSON to merge by hand. It refuses a repo where git does not ignore `.claude/settings.local.json` unless you pass `--force`. A folder with no git works too: its root is the folder that holds `.claude`. Only per-repo settings are written, never `~/.claude/settings.json`; a global or `--agents` install only prints a reminder. A Bash sandbox needs no extra entry, because it can write to every directory in `additionalDirectories`.

```bash
# from the consumer repo root
~/personal/head-chief/install.sh --project --skill roadmap-supervisor
# remove the grant and the registry line (the folder itself is never deleted)
~/personal/head-chief/install.sh --uninstall --project --skill roadmap-supervisor
# grant every registered repo again and install the test-run guard; a second run changes nothing
~/personal/head-chief/install.sh --sync-settings [--scan DIR ...] [--force] [--dry-run]
```

After `git -C ~/personal/head-chief pull`, the skill's code is already current in every linked repo. Run `install.sh --sync-settings` once after a pull that adds a setting, such as the test-run guard.

`--scan DIR` first registers every repo under `DIR` (up to 6 levels deep) whose `.claude/skills/roadmap-supervisor` links into this checkout. Repos that had the skill before this feature need one run:

```bash
~/personal/head-chief/install.sh --sync-settings --scan ~/personal
```

If a running session still cannot write the folder, run `/add-dir ~/supervisor` in it or restart it. An `npx skills` copy does not get this grant: run `/add-dir ~/supervisor` in the session, or link the skill with `install.sh --project` instead.

### Shared script rules across repos

`roadmap-supervisor` learns allow rules from the permission prompts you answered. A rule for a script can be stored as **shared**: a path from the project root plus a copy of the approved script, kept in `~/.claude/shared-allow/`. Every repo and git worktree on the machine then runs that script without a prompt, as long as its content still matches an approved copy.

This needs two hooks in `~/.claude/settings.json`, which you add once per machine (the skill never edits that file). The snippet and the full rules are in [`permission-suggestions.md`](skills/roadmap-supervisor/references/permission-suggestions.md):

- `permission-suggest.py log` (PermissionRequest) records prompts and allows an approved shared script, including in a worktree created mid-session;
- `permission-suggest.py seed` (SessionStart) copies project rules into each repo's `.claude/settings.local.json`.

With the hooks installed, a new or already-installed repo needs no extra step. On a machine without the `log` hook, run `sync` in a repo (or worktree) before starting a session there:

```bash
python3 -I ~/personal/head-chief/skills/roadmap-supervisor/scripts/permission-suggest.py sync [<project-dir>]
# a script whose content changed is not allowed; review the printed diff, then approve it yourself:
python3 -I ~/personal/head-chief/skills/roadmap-supervisor/scripts/permission-suggest.py sync <project-dir> --accept <path>
```

`sync` adds rules only to that repo's `settings.local.json`, and removes a rule it added earlier when its script changed or is gone. Rules you wrote by hand stay.

## Repository layout

Each skill lives under `skills/<name>/` with its own `SKILL.md`, so the `skills` CLI discovers each of them.

```text
skills.sh.json             # skills.sh grouping manifest
skills/
  head-chief/
    SKILL.md               # Orchestrator entry point + operating steps
    references/            # ledger-protocol.md, messaging-protocol.md, discussion-mode.md
    assets/                # Templates seeded into the ledger at runtime
    scripts/               # init_ledger.py, quick_validate.py, watch-peers.py
    evals/                 # Skill evaluation cases
  managed-session/
    SKILL.md               # Session lifecycle helper (Herdr)
    scripts/               # create-session.sh, stop-session.sh
  pr-review-loop/
    SKILL.md               # Cook / reviewer / review-only PR review loop
    references/messages.md # Messages exchanged between the two sessions
    scripts/               # session.sh (Herdr start/restore/compact/stop), find-implementer.py
  envoy-peer/
    SKILL.md               # Controller flow: pick kinds, brief, dispatch, review loop, cleanup
    references/            # run-contract.md, kinds.json, brief/result/review templates
    scripts/               # probe, state, new-run, start, prompt-wait, run-state, check-brief, stop, cleanup
    evals/                 # Skill evaluation cases
  roadmap-supervisor/
    SKILL.md               # Supervisor flow: shape, start, briefs, monitoring, operator gate, cleanup
    references/            # start, brief-template, role-skill-map, monitoring-loop, operator-gate, pending-decisions-format, permission-suggestions, envoy-workers
    scripts/               # pending-watch.sh (no-model ledger watcher and writer), worker-watch.sh
                           # (no-model watcher of the workers), supervisor-check.sh (setup, resume,
                           # accept/confirm gate), heavy-run.sh (one heavy command at a time),
                           # overnight.sh, collect-feedback.sh, envoy-session.sh (envoy workers), resume-rules.txt, and their tests
  ak-proposal-review/      # Standalone: local HTML proposal review
  ui-paper-pencil-design/  # Standalone: paper-and-pencil page style
  mac-app-leftovers/       # Standalone: find and clean leftovers of uninstalled macOS apps (also a uv script)
  mac-cleanup/             # Standalone: disk-usage report and safe cleanup (also a bash script)
assets/                    # README intro video (MP4 + GIF preview)
video/                     # Remotion source of the intro video
tests/                     # install.sh test; roadmap-supervisor-evals/ (behaviour scenarios, run against a model)
docs/                      # Maintainer notes: pending-watch internals, roadmap-supervisor lessons register
install.sh                 # Symlink skills from this checkout into a host's skill folder
```

## Development

```bash
cd skills/head-chief
python3 scripts/init_ledger.py --test   # self-test the bootstrap + clock
python3 scripts/quick_validate.py        # structural validation (ownership, resources, templates, secret hygiene)
```

```bash
bash skills/roadmap-supervisor/scripts/tests/test-pending-watch.sh   # ledger watcher, stubbed herdr and terminal-notifier
bash skills/roadmap-supervisor/scripts/tests/test-pending-close-items.sh # cancel and supersede in the ledger
bash skills/roadmap-supervisor/scripts/tests/test-worker-watch.sh    # worker events, stubbed herdr, process list and transcripts
bash skills/roadmap-supervisor/scripts/tests/test-collect-feedback.sh # feedback files of every project
bash skills/roadmap-supervisor/scripts/tests/test-heavy-run.sh       # the heavy-run lock, its queue and limits
bash skills/roadmap-supervisor/scripts/tests/test-overnight.sh       # overnight mode, stubbed caffeinate
bash skills/roadmap-supervisor/scripts/tests/test-supervisor-check.sh # the accept/confirm gate, on a temp git repo
bash skills/roadmap-supervisor/scripts/tests/test-supervisor-accept.sh # whose work is it, test counts, reused test runs
bash skills/roadmap-supervisor/scripts/tests/test-supervisor-preflight.sh # preflight, envoy rows and secrets commands
bash skills/roadmap-supervisor/scripts/tests/test-supervisor-resume.sh # what resume says after a wake-up
bash skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh    # SKILL.md size, resume rules, lessons register
bash skills/roadmap-supervisor/scripts/tests/test-envoy-session.sh   # envoy worker sessions, stubbed envoy-peer and herdr
bash tests/test-install.sh                                           # install.sh links and ~/supervisor grants, in a temp HOME
```

`tests/roadmap-supervisor-evals/run.sh all --model opus --model sonnet` replays past supervisor mistakes against a real model and grades what it leaves on disk. Each run starts a headless `claude -p` and spends tokens, so run it by hand after changing the skill; `docs/roadmap-supervisor-lessons.md` says where a new rule goes.

To try a skill from this checkout without publishing, link it into a host's skill folder:

```bash
./install.sh                    # ~/.claude/skills/envoy-peer -> skills/envoy-peer
./install.sh --project          # <git root>/.claude/skills (current folder without git); refused unless git ignores the link
./install.sh --uninstall        # remove only links that point into this checkout
./install.sh --help             # other destinations, --skill, --force, --dry-run
```

The links follow this checkout's current HEAD: switching branches here changes the skill everywhere it is linked.

### Rebuild the intro video

The video is a [Remotion](https://www.remotion.dev) project in `video/` (1920×1080, 30 fps).

```bash
cd video
npm install
npm run studio    # live preview in the browser
npm run render      # writes ../assets/head-chief-intro.mp4
npm run render:gif  # regenerates the README GIF from that MP4 (needs ffmpeg)
```

## Publishing updates

`npx skills` resolves from GitHub, so publishing an update is just pushing to the default branch. Consumers pull the latest with:

```bash
npx skills update head-chief managed-session pr-review-loop envoy-peer roadmap-supervisor
```
