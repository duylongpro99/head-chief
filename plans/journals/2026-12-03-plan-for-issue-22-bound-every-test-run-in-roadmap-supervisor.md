---
title: "Plan for issue 22: bound every test run in roadmap-supervisor"
date: 2026-12-03
summary: "Planned a test-run guard hook, a preflight sandbox check and swap/reboot awareness in resume after a cook's unbounded jest run exhausted swap twice."
---

# Plan for issue 22: bound every test run in roadmap-supervisor

## What happened
Issue #22: the project sandbox blocked `heavy-run.sh` in worker sessions (exit 126). The supervisor replaced the full suite with an unlimited "targeted" run, and a cook started jest through `node -e "require('jest').run(...)"`, which dropped the project's `--runInBand` and heap cap. Swap ran out and the machine was rebooted twice. All six root causes in the issue hold against the current skill code.

## Decision
- A `PreToolUse` guard (`scripts/test-run-guard.py`) in the supervised project's `.claude/settings.local.json`. It covers every common test runner and launcher, refuses inline-code bypasses, and requires a concurrency limit on workspace fan-out. Script runners (npm, pnpm, yarn, bun, make, just, ...) pass. Max 2 workers.
- `preflight` reads the sandbox settings statically and fails when workers cannot read the skill scripts or the test command's program.
- `resume` marks HIGH at 80 percent swap used and flags a reboot since the last wake-up.
- Brief template: exit 126 or "operation not permitted" means report and stop; the worker limit goes on every runner call; exit 124 means check memory, not retry.

## Next steps
Phase 1 first checks whether a hook stored under `~/` runs inside the project sandbox. Then implement with `/ak:cook plans/261203-1445-roadmap-supervisor-unbounded-test-runs/plan.md`.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
