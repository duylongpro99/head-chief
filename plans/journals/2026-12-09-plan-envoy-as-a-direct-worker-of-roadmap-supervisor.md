---
title: "Plan: envoy as a direct worker of roadmap-supervisor"
date: 2026-12-09
summary: "Planned five phases to let a worker tier run on a non-Claude agent pane, with a file report and a background waiter as the return channel."
---

# Plan: envoy as a direct worker of roadmap-supervisor

## What happened

The integration of envoy-peer into roadmap-supervisor was researched and then planned in
`plans/261209-0233-roadmap-supervisor-envoy-workers/`.

The first proposal put a cheap Claude session between the supervisor and the envoy, because
a non-Claude CLI has no SendMessage. The operator pointed out that envoys will have the
`ak-*` skills and asked whether Herdr can carry the messages. It can: `herdr agent prompt`
works for every agent kind. The operator then chose the direct-worker design.

A short live trial on Herdr 0.9.5 showed that `start.sh` opens panes for codex 0.172.0 and
grok 1.0.106, but both stopped at a browser sign-in screen and dropped the prompt (exit 6),
although `probe.sh auth codex` printed `ready`. Both trial panes were closed with
`cleanup.sh` and the scratch repository was removed.

## Decision

- An envoy session is one envoy-peer run that uses only the envoy role. The envoy-peer
  review loop is not used; the supervisor's own `-review` session does that job.
- One new script, `envoy-session.sh` (`kinds`, `start`, `send`, `wait`, `stop`), is the only
  entry point. envoy-peer and managed-session are not changed.
- Supervisor to envoy: one line with paths only, sent when the agent is idle or done.
- Envoy to supervisor: the envoy writes `result.md` and ends its turn; a background
  `envoy-session.sh wait` exits and wakes the supervisor. The envoy must never type into the
  supervisor's pane, because that text would look like an operator message.
- A worker tier whose Config value is `<kind>:<model>` runs on an envoy. The kind and model
  are an operator decision that goes through the ledger.
- A pane at a sign-in, trust or approval screen becomes an operator action, never something
  the supervisor answers.

## Next steps

- The operator answers the three open questions in `plan.md`: which tiers may be an envoy,
  whether the two new eval scenarios run with a model, and whether a review of envoy work
  must be a Claude session.
- Before the live trial (phase 5), the operator signs in to at least one envoy CLI inside a
  Herdr pane and installs the `ak-*` skills for that kind.
- Implementation starts with phase 1, in a git worktree, because other projects link the
  skill from the main checkout.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
