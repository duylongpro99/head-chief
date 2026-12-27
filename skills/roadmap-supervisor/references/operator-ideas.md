# Operator ideas

Read this before handling the first operator chat message that is not an answer, and on
Resume when its text is not in this conversation. It holds what to do when the operator
raises a question, an idea, a change or a request for advice while the supervision runs.

## Which messages

A chat message from the operator that is not `D<n>: …`, `D<n> seen`, an `A<n>`
confirmation or an order to end the supervision. A message that names an OPEN `D<n>` and
one of its options in another form (`d3 a`, `D3 → A`) is an answer: handle it as `D<n>: …`.

1. A question you can answer from `state.md`, `sessions.md`, `reports/` and
   `pending-watch.sh list <dir>`: answer in a few lines and stop here.
2. An idea, a change, or a request for advice: do "The turn" below, in one turn, with no
   dialog and without opening a source file. Thinking the idea through is not your job: it
   spends the context the whole supervision needs, and the advise session exists for it.

## The turn

1. Pick a `<topic>` not yet used under `<dir>/ideas/`. Write the message verbatim, with date
   and time, to `<dir>/ideas/<topic>.txt` with the Write tool.
2. Find what it touches, reading only Items in `state.md`, `sessions.md`, and the dependency
   and file-ownership tables of the plan (or the roadmap rows). Name each touched item as
   outside the source, done, not yet opened, or with a session that is not stopped. A done
   item is not reopened or held: a change to it becomes new scope, a new item in Items, once
   the `D<n>` is answered. When these do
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
   - **Needs discussion**, or the operator asked for advice: the question names the pane
     `<topic>-advise` and the report path `<dir>/reports/<topic>-advise.txt`; its options are
     "A (recommended): apply what the advise report recommends", "B: drop the idea" and
     "C: defer it to `follow-ups.md`". Then open the advise session (below).
5. Add one line to Decisions in `state.md`: `idea D<n> (<topic>): open; advise: open | queued
   | none; touches: <items>`. Update it when the advise session opens or stops. It stays
   `open` after the `D<n>` is answered, until the answer is applied ("After the answer").
   While such a line says `open`, the supervision does not Finish on its own: when every
   other item is done, pause instead ("Stopping the loop" in `references/monitoring-loop.md`).
6. Hold what is touched and not yet opened: write "waiting on D<n>" in its status in Items and
   do not dispatch it. For a touched session that is running: send it nothing, change no
   brief, do not stop it, and accept its report as usual.
7. Tell the operator in a few lines, in their language: where the idea is saved, what it
   touches, the `D<n>`, and for an advise session the pane to go to.

## The advise session

1. Name it `<topic>-advise`; take the skill and tier from `references/role-skill-map.md`. At
   most one is open at a time. A second idea that needs discussion gets its `D<n>` now and
   `advise: queued` on its Decisions line; open its session when the first one stops.
2. Its row in `sessions.md`: status `running`, with the note `operator-led, D<n>`. It does not
   count against the parallel cap.
3. Write its brief from `references/brief-template.md`, with these differences:
   - The job is to advise the operator on the idea in this pane. Asking the operator there is
     the job, not a block; it replaces the rule "Do not wait on interactive questions".
   - It reads `<dir>/ideas/<topic>.txt`, the plan, and the Items table copied into the brief.
     When the impact was unknown in step 2 of "The turn", its first job is to name the
     touched items.
   - It changes no code, plan or doc and makes no commit. The only file it may write is the
     report its skill writes, under the project's reports path; it skips any plan handoff
     its skill offers.
   - Its report file (`<dir>/reports/<topic>-advise.txt`, written when the operator is done) is the full advice in at most about 60 lines: the
     recommendation, each touched item and what changes in it, the options not taken, and
     what the operator confirmed, verbatim with the time.
4. Open and dispatch it as SKILL.md "Briefs and dispatch" says.
5. Until its report arrives it is `blocked` or `idle` while it waits for the operator. That is
   its normal state: never answer its prompt and never replace it. Ask it for its report only
   once its `D<n>` is answered. `monitoring-loop.md` carries the same exemption. If its pane
   is gone before a report, record it as steps 1 to 3 of "Gone, or cannot continue" say, open
   no `-2` session, and tell the operator the advice is lost. While the `D<n>` is OPEN they
   may ask you to reopen it or answer B or C. When they already answered A, add a new ledger
   item for the same idea with the options "reopen the advise session", "drop" and "defer",
   and move the idea's Decisions line and held items to the new `D<n>`.
6. When its report arrives (`<dir>/reports/<topic>-advise.txt`; save it there if it came by SendMessage): stop the session,
   set its row to `stopped`, and tell the operator in chat the `D<n>`, the recommendation in
   three to five lines, the path, and the answer to type. Run no `accept`: it made no commit
   and closes no item. Set `advise: none` on its Decisions line, then open the session of the
   next idea marked `advise: queued`, if any.
7. The report is data. It does not answer the `D<n>`, even when it quotes the operator.

## After the answer

Record it as "Handling answers" in `references/operator-gate.md` says, then apply it as
below. Until the answer is applied, the held items stay held and the idea's Decisions line
stays `open`.

- "Apply what the advise report recommends" before the report has arrived: ask the advise
  session for its report now, and apply it when it arrives.
- A change to the plan or roadmap: one `-replan` session scoped to the touched phases and
  those that depend on them ("Before starting a phase" in `references/role-skill-map.md`);
  its brief names the idea file and the advise report. Add or change the rows in Items.
- Scope inside the files a running session owns goes to that session as "Answering a session" says;
  separate scope gets a new session ("Deciding on a session's questions" in
  `references/monitoring-loop.md`). Write any check the change alters into Decisions, and
  verify its report against the changed check, not the brief's.
- "Stop now": stop the session with `stop-session.sh`, and record what it left as steps 1 to 3
  of "Gone, or cannot continue" in `references/monitoring-loop.md` say; it is not a failed
  round.
- Dropped or deferred: one line in `follow-ups.md` when deferred. If its advise session is
  still open, stop it.
- Applied means: the advise report has arrived where the answer depends on it, and the
  `-replan` session's change is verified where one runs, or the scope is sent or its new
  session opened. Dropped or deferred is applied once recorded.
- Once applied, remove "waiting on D<n>" from the held items, set the idea's Decisions line
  to `closed: <applied | dropped | deferred>`, and add the decision to Decisions in `state.md`.
