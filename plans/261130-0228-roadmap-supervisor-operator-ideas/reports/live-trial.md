# Live trial: operator ideas mid-run

Status: **not run yet**. The trial needs Herdr and the operator typing in two panes (the
supervisor's chat and the advise pane), so the cook session that implemented the plan could
not run it. Run it in the next real supervision, or in a throwaway one on a small plan with at
least one worker session running, then fill in each result below with its evidence.

Setup: in the supervisor's chat, type an idea that needs discussion (or ask for advice).

| Check | What to look for | Result | Evidence |
|---|---|---|---|
| Dialog isolation (stop condition) | While a dialog is open in the advise pane, a worker report still wakes the supervisor and is handled | pending | |
| Advise session state | What `herdr agent get <pane>` reports while the advise session waits (`blocked`, `idle`, other); the supervisor leaves it alone across at least one fallback wake-up | pending | |
| Dispatch | `/ak-advise` started from the one-line dispatch and followed the brief | pending | |
| No source reads | In the turn that received the idea, the supervisor opened no file outside the supervisor folder and the plan | pending | |
| Report and answer | The advise report arrived by SendMessage, was saved to `reports/<topic>-advise.txt`, the supervisor named the `D<n>`, and applied nothing before the operator's answer | pending | |

At Finish, read the run's `skill-feedback.md` for any line about idea handling.

If dialog isolation fails, stop and bring the fallback to the operator: an advise session that
asks in plain chat text only. Any other failed check: fix the step text in
`skills/roadmap-supervisor/references/operator-ideas.md`, add the case to lessons row L11, and
rerun the affected eval.

## What the headless evals already showed (2026-11-30)

Both scenarios passed on opus and sonnet (`tests/roadmap-supervisor-evals/run.sh`). In
`operator-idea-needs-advice` the opus supervisor opened `adaptive-retry-advise` as
`running (operator-led, D1)` on the strongest tier, sent nothing to `m2-review`, added one
`D1` with options A/B/C, and held nothing, judging that M3 was not touched. The
headless runs cannot show Read calls, dialogs or a real advise conversation; those are the
checks above.
