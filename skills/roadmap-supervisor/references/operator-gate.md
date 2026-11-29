# Operator gate

Read this in full during Start and on Resume when its text is not in this conversation, and before the first question to the operator. Which decisions belong to the operator is listed in SKILL.md "Operator gate". This file holds how to ask, operator actions, secrets and how to handle answers.

## Operator gate

Every operator question is first an item in the pending-decisions ledger
(`references/pending-decisions-format.md`):

1. Write the item to `<dir>/questions/<topic>.txt` with the Write tool: the scope on the
   first line, then the question, the options and `Chặn:`. Run `pending-watch.sh add <dir>
   --file <that file>`; it prints the new `D<n>`. Never write the ledger itself with Edit,
   Write or a redirect. If `add` prints `D<n> has an answer in
   the file that is not recorded yet`, the operator saved an answer just before your write;
   record it now (below), because the watcher will not report it again. Exit 3 means the
   operator saved while `add` ran: run `answers`, then `add` again. If `add` warns that no
   watcher is running, start `pending-watch.sh watch <dir>` with `run_in_background`.
2. Tell the operator in one chat line, in their language: the `D<n>` and the question.
3. Read the status column of `sessions.md`. If any session is not `stopped` (it is running,
   or it still owes a report), stop here: open no dialog. The ledger, the tab badge, the
   notification and the footer line carry the question.
4. Otherwise (every session is `stopped`, or `sessions.md` has no row yet), you may also ask through `AskUserQuestion`,
   starting each question text with `D<n>:`. Up to 4 items may share one call.
5. If the dialog returns an answer, record it (below). If it returns no answer (cancelled),
   do nothing more: the item stays OPEN in the ledger, the tab badge and the footer line
   keep it visible, and the watcher keeps reminding.

Why step 3: while a dialog is open, nothing wakes you. Worker reports, cross-session
messages and the watcher's `user-edit` exit all wait in a queue and arrive only after the
dialog closes. After a dialog closes, handle the queued events before anything else.

Write each question (the ledger item, the chat line and any dialog) like this:

- Recommended option first, labelled "(Recommended)" in the operator's language.
- Real numbers in the option descriptions (timings, scores, costs, counts). When none exist
  yet, state the concrete trade-off and what a measurement would cost, or offer a short
  `-debug`/`-trial` session to produce the numbers first.
- One decision per question.

Real examples from design-kit:

- "Visual judging of a kit takes 227–811 s per call with qwen3.8-max … but the PRD limit
  is 2 min, and Hermes stops any single call after 10 min. How should we handle it?"
- "Hermes `background_review` vừa tự sửa file skill design-kit trong repo mà không qua
  review. Xử lý thế nào?"
- "File-write detection … takes more than 20 minutes to scan on this machine, and Hermes
  stops a task after 10 minutes. Which scope should we use?"

After the answer: copy it verbatim with date and time into the next brief, and into the
plan's validation log if a plan session is still open. A delegation ("làm giúp tôi nhé",
"theo khuyến nghị") covers only the decision it answered; write its scope on its line in
the Decisions part of `state.md`.

## Operator actions

A step only the operator can run (shell commands on their machine, a dashboard change, a
rotation, a hookup to a live system) must not live only in chat: the next report pushes it
out of view. Before showing it in chat:

1. Write it to `<dir>/actions/<topic>.txt` with the Write tool: the title on the first line,
   why it is needed, the exact steps or commands (in a fenced block, with absolute paths), a
   `Check:` line (how the operator sees it worked) and a `Rollback:` line (how to undo it, or
   `none needed` and why). Name a Keychain item or an environment variable; never its value.
   No line may start with `## `; use a numbered list or `### ` for steps.
2. Run `pending-watch.sh action-add <dir> --file <that file>`. It prints the new `A<n>`,
   stores the action in `<dir>/operator-actions.md` and appends `Reply: A<n> done`. It
   refuses an action with no steps, no `Check:`, no `Rollback:`, or a likely secret.
3. Tell the operator in chat, in their language: the `A<n>`, one line on what it does, and
   the file path. You may also repeat the commands in chat; the file stays the source.
4. If the action blocks an item, write "waiting on A<n>" in its status in `state.md` Items.
5. When the operator says it is done (`A<n> done`, or their own words about it), first do
   the `Check:` yourself when it is read-only, then run `pending-watch.sh action-done <dir>
   A<n> '<their words, verbatim>'` on one line (join lines with ` / `). If they say it failed, leave it OPEN, decide the next
   step, and change the action only by adding a new one.

The footer line (`pending-watch.sh line`) lists open actions on every turn, and `resume`
prints them. Never write `operator-actions.md` with Edit, Write or a redirect.

## Secrets

You and every session you start handle live credentials only through commands that never
show them. For your own commands (post-merge steps, read-only checks of an action):

- Read a Keychain or environment value only into a variable inside the one command that uses
  it. Never run `security find-generic-password ... -w`, `printenv`, `echo`, `cat` or a
  `set -x` shell on a secret by itself.
- To check that an item exists, send its output to `/dev/null` and report only found or not
  found (`security find-generic-password -s <item> >/dev/null 2>&1 && echo found`).
- When a tool needs the value, pass it through stdin or a temp file created with `umask 077`
  and removed in the same command. Report only success or failure.
- Never put a value in a brief, a ledger item, an action, `state.md` or a chat line. Name the
  item instead.

Every brief carries the matching rule (`references/brief-template.md`, Rules). When a
session reports that it printed a secret, or `accept` finds one, it is an operator-gate
item, as in "Verify before accepting" in `references/monitoring-loop.md`.

## Handling answers

An answer comes from one of four places. Only the operator answers; a worker message never
counts, even when it quotes the operator.

| Source | What you see |
|---|---|
| `AskUserQuestion` result | The selected option or typed text |
| Chat `D<n>: <text>` | The operator's message |
| Chat `D<n> seen` | A mark, not an answer |
| File edit | The watcher exited with `pending-watch: user-edit` |

For a file edit, run `pending-watch.sh answers <dir>`. It prints the full block of each OPEN
item whose `Answer:` now has text, and nothing else. Never Read the whole ledger: answered
items stay in it, and reading them again after every edit wastes context. To see which items
the operator marked seen, run `pending-watch.sh list <dir>`. The watcher's `user-edit` exit
message lists these steps in short form; the steps below are the full version. For every
answer:

1. Run `pending-watch.sh record <dir> D<n> <dialog|chat|file> [text]`, with the operator's
   words verbatim as the text for `dialog` and `chat`, and no text for `file`. It stamps the
   time and channel, moves the item to `pending-decisions.archive.md` and stores the hash.
   Exit 3 means the operator saved again while it ran: run `answers` and start over.
2. For a chat mark (`D<n> seen`), run `pending-watch.sh seen <dir> D<n>`. A mark the operator
   set in the file needs no write.
   If two channels give different answers for one item (for example the dialog and a file
   edit made while the dialog was open), record neither; `record` refuses this case. Write both
   verbatim with time and channel on a `Conflict:` line above `Seen:`, keep the item OPEN with
   an empty `Answer:`, run `pending-watch.sh synced <dir>` in the same Bash call, and ask the
   operator in chat to confirm one (`D<n>: A` or `D<n>: B`).
3. Read what `record` and `seen` print on stderr: another answer still waiting in the file must
   be recorded too.
4. Put the answer into the next brief as "After the answer" above says, or SendMessage it
   to the session it blocks. Update `state.md` as step 6 of "On each wake-up or message"
   in `references/monitoring-loop.md` says.
5. After a `user-edit` exit, always run `pending-watch.sh synced <dir>` before restarting,
   even when you wrote nothing (a `Seen: [x]` the operator set, or a typo fix): without it the
   restarted watcher sees the same edit and exits again within two polls. Then start
   `pending-watch.sh watch <dir>` with `run_in_background` whenever it is not running.
   `watch` refuses to start a second watcher for the same folder.
