---
title: "Bound every test run in roadmap-supervisor (issue 22)"
date: 2026-12-03
summary: "Built a test-run guard hook, a preflight sandbox check and restart-aware resume; real sandboxed sessions settled how hooks and read rules behave."
---

# Bound every test run in roadmap-supervisor (issue 22)

## What happened
I built the plan on branch `fix/roadmap-supervisor-unbounded-test-runs`, in a separate worktree so the operator's uncommitted `.gitignore` work on main stayed where it was.

The first question was whether a hook stored under `~/` would still run when the project sandbox denies `~/`. I asked a real sandboxed session. The same script failed with exit 126 as a Bash command but ran as a hook on every call. So the guard can stay in the skill folder, which is exactly where `heavy-run.sh` could not be reached.

## Surprises
- On this Mac, swap read 84 percent used while two thirds of memory was free. macOS grows its swap only as it needs it, so "swap above 80 percent" alone would have marked every wake-up HIGH. The operator chose to count swap only when free memory is also below 25 percent.
- The code review found a handful of ways past the guard that I had not tried: `npx jest@29`, a subpath or a static `import` inside `node -e`, code piped through a heredoc, and `xargs -P 8`. It also found that a bare `--test` made preflight loop forever. All of them are fixed now, each with a test.
- My docs reading said `additionalDirectories` reopens reads inside the sandbox. A real session said no: only `allowRead` does, and a narrower deny beats a wider allow. Preflight now follows what the session showed.
- The first eval runs failed for reasons on my side. The fixture had left `package.json` on the cook's branch only, and the grader asked for more than the rule says. Both models had done the right thing.

## Result
All six test scripts pass, and the three eval scenarios pass on opus and sonnet. The guard only protects a project where the operator installs it. A parallel setting inside a project's own test config is still invisible to it.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
