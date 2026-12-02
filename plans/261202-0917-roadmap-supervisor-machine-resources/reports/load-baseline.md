# Load baseline before fixing the high-load threshold

Measured on 2026-12-02, 09:43 to 09:53, on the operator's machine: 10 cores, 16 GB memory.
Commands: `sysctl -n vm.loadavg` (1-minute value), `memory_pressure | tail -n 1`,
`pgrep -x node`, `pgrep -f vitest`, one sample every 15 seconds.

## Result

The proposed load rule, "1-minute load above twice the cores" (above 20 here), is crossed
by normal work. The memory rule, "free memory below 10 percent", is not.

| State | 1-minute load | Load per core | Memory free | Note |
|---|---|---|---|---|
| One full test run of a real project, already limited to one package at a time | 18 to 52, mostly 27 to 48 | 1.8 to 5.2 | 31 to 54 % | creels worktree `cli-daemon`, `pnpm --recursive --workspace-concurrency=1 ... run test:queue`, 4 to 11 vitest processes, 15 to 31 node processes |
| The same, between two test files (no vitest process for a moment) | 36 | 3.6 | 53 % | The 1-minute value lags; it never fell below 18 in ten minutes |
| The incident of 09:01 to 09:05 (two full runs at once), from the creels `state.md` | about 76 | 7.6 | about 100 MB free, swap 9.6 of 10 GB | For comparison |
| 15-minute load at 09:52 | 30 | 3.0 | | The machine stayed above twice the cores for the whole window |

## What was running

Two supervisions (creels and os-widget) with four worker sessions between them, about
twenty Herdr panes in total, a virtual machine using about one core, Docker, and from 09:47 this plan's
own script tests. Only one project test run was going at any time.

## Not measured

- An idle machine, and a supervision whose sessions run no tests: the creels test run did
  not stop during the window, so neither state occurred.
- What `memory_pressure` printed during the incident. The 100 MB figure comes from another
  tool, so the memory rule is not confirmed against the incident either.

## Samples

```text
09:43:23 load=42.84 memfree=37% node=29 vitest=11
09:44:10 load=37.14 memfree=43% node=23 vitest=4
09:44:55 load=27.38 memfree=44% node=22 vitest=1
09:45:28 load=28.62 memfree=35% node=29 vitest=11
09:46:16 load=47.16 memfree=42% node=28 vitest=11
09:46:33 load=52.17 memfree=46% node=25 vitest=4
09:47:18 load=36.17 memfree=53% node=15 vitest=0
09:48:04 load=29.07 memfree=36% node=23 vitest=8
09:49:05 load=22.05 memfree=39% node=24 vitest=8
09:49:50 load=18.19 memfree=42% node=23 vitest=8
09:50:36 load=38.62 memfree=37% node=23 vitest=8
09:51:22 load=47.97 memfree=40% node=31 vitest=8
09:52:08 load=39.68 memfree=39% node=24 vitest=8
```

## Consequence

Plan.md, "Stop and ask only if", third case applied: the threshold went back to the
operator, who chose "1-minute load above six times the cores, or free memory below 10
percent" at 10:01. Six times sits between a single run's peak (5.2) and the incident (7.6);
the margin is narrow on both sides. The scripts keep both thresholds as two variables at the top of
`supervisor-check.sh` (`HIGH_LOAD_PER_CORE`, `LOW_MEMFREE_PCT`), so a later change is one
line and one test.
