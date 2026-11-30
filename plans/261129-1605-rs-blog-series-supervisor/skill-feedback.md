# Skill feedback

- pending-watch.sh add: the scope must not contain " · ", but references/pending-decisions-format.md does not say so; my first three adds failed with "Start · worker models".
- Answers given in both the dialog and the ledger file ("fable/opus/sonnet (Recommended)" vs "A"; "I merge PR #16" vs "A D4: merged") were flagged as conflicts although they meant the same option. operator-gate.md could say that a file answer naming the same option letter is not a conflict, or the dialog option labels could carry the letter.
- accept for p02 failed on the p01 report file, which an earlier brief had told the worker to leave untracked; my mistake. The brief template could say: reports left untracked must be listed with --allow-dirty on every later accept (a glob like plans/reports/cook-<date>-<slug>-*.md works).
- supervisor-check.sh resume printed "loop: not recorded in state.md Config" because I wrote "- Loop:" with a capital L; start.md step 8 could give the exact line format.
- A worker turn ended by "API Error: Your computer went to sleep" is not covered by "Sessions that do not report"; nudging it to continue from where it stopped worked, rather than asking for a closing report.
