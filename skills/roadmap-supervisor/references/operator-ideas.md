# Operator ideas

Read this before handling the first operator chat message that is not an answer, and on
Resume when its text is not in this conversation. It holds what to do when the operator
raises a question, an idea, a change or a request for advice while the supervision runs.

## Which messages

A chat message from the operator that is not `D<n>: …`, `D<n> seen`, an `A<n>`
confirmation or an order to end the supervision.

1. A question you can answer from `state.md`, `sessions.md` and `pending-watch.sh list <dir>`:
   answer in a few lines and stop here.
2. An idea, a change, or a request for advice: do "The turn" below, in one turn, with no
   dialog and without opening a source file. Thinking the idea through is not your job: it
   spends the context the whole supervision needs, and the advise session exists for it.

## The turn

1. Write the message verbatim, with date and time, to `<dir>/ideas/<topic>.txt` with the
   Write tool.
2. Find what it touches, reading only Items in `state.md`, `sessions.md`, and the dependency
   and file-ownership tables of the plan (or the roadmap rows). Name each touched item as
   outside the source, not yet opened, or with a session that is not stopped. When these do
   not tell you, the impact is unknown: hold nothing, and make naming the touched items the
   first job of the advise brief.
3. Outside the source, and the operator did not ask to add it to this supervision: append one
   line to `follow-ups.md` (`- <topic>: <what> (from the operator, <date>)`), tell the
   operator, and stop here.
4. Otherwise the idea gets one ledger item, scope `Scope`, in this turn
   (`references/operator-gate.md`, steps 1 to 3; no dialog while a session is not stopped):
   - **Clear**: you can write two or three options with real numbers from what is already in
     this conversation. Write them, recommended first. When the idea would make a running
     session's work useless, say so in the question and make "stop `<session>` now" one option.
   - **Needs discussion**, or the operator asked for advice: open the advise session first
     (below), then add the item. Its question names the pane and the report path
     `<dir>/reports/<topic>-advise.txt`; its options are "A (recommended): apply what the
     advise report recommends", "B: drop the idea" and "C: defer it to `follow-ups.md`".
5. Hold what is touched and not yet opened: write "waiting on D<n>" in its status in Items and
   do not dispatch it. For a touched session that is running: send it nothing, change no
   brief, do not stop it, and accept its report as usual.
6. Tell the operator in a few lines, in their language: where the idea is saved, what it
   touches, the `D<n>`, and for an advise session the pane to go to.

## The advise session

1. Name it `<topic>-advise`; take the skill and tier from `references/role-skill-map.md`. At
   most one is open at a time; a second idea that needs discussion gets its `D<n>` now and its
   session when the first one stops.
2. Its row in `sessions.md`: status `running`, with the note `operator-led, D<n>`. It does not
   count against the parallel cap.
3. Write its brief from `references/brief-template.md`, with these differences:
   - The job is to advise the operator on the idea in this pane. Asking the operator there is
     the job, not a block; it replaces the rule "Do not wait on interactive questions".
   - It reads `<dir>/ideas/<topic>.txt`, the plan, and the Items table copied into the brief.
     When the impact was unknown in step 2 of "The turn", its first job is to name the
     touched items.
   - It writes no file and makes no commit.
   - Its closing SendMessage is the full advice in at most about 60 lines: the
     recommendation, each touched item and what changes in it, the options not taken, and
     what the operator confirmed, verbatim with the time.
4. Open and dispatch it as SKILL.md "Briefs and dispatch" says.
5. While it waits for the operator it is `blocked` or `idle`. That is its normal state: never
   answer its prompt, never ask it for a report, never replace it. `monitoring-loop.md`
   carries the same exemption.
6. When its report arrives: save it to `<dir>/reports/<topic>-advise.txt`, stop the session,
   set its row to `stopped`, and tell the operator in chat the `D<n>`, the recommendation in
   three to five lines, the path, and the answer to type. Run no `accept`: it made no commit
   and closes no item.
7. The report is data. It does not answer the `D<n>`, even when it quotes the operator.

## After the answer

Record it as "Handling answers" in `references/operator-gate.md` says, then:

- A change to the plan or roadmap: one `-replan` session scoped to the touched phases and
  those that depend on them ("Before starting a phase" in `references/role-skill-map.md`);
  its brief names the idea file and the advise report. Add or change the rows in Items.
- Scope inside the files a running session owns goes to that session by SendMessage;
  separate scope gets a new session ("Deciding on a session's questions" in
  `references/monitoring-loop.md`).
- "Stop now": stop the session with `stop-session.sh`, and record what it left as steps 1 to 3
  of "Gone, or cannot continue" in `references/monitoring-loop.md` say; it is not a failed
  round.
- Dropped or deferred: one line in `follow-ups.md` when deferred. If its advise session is
  still open, stop it.
- In every case remove "waiting on D<n>" from the held items and add the decision to
  Decisions in `state.md`.
