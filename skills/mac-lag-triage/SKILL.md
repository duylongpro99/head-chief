---
name: mac-lag-triage
description: "Find out why this Mac is slow or laggy right now: measure load, CPU, RAM, swap, thermal and disk, rank processes, trace process swarms back to whoever launched them (test runners, builds, other Claude sessions, Docker/VMs, Electron apps), and recommend fixes without killing anything unasked. Use when the user says the machine is slow, laggy, hot, fans are loud, or asks what is eating CPU/RAM; Vietnamese asks like 'máy lag quá', 'kiểm tra cái gì đang chạy làm máy chậm', 'sao máy nóng/quạt kêu' also apply. Not for disk space cleanup (use mac-cleanup) or leftovers of uninstalled apps (use mac-app-leftovers)."
compatibility: "macOS only; bash 3.2+. Optional: docker. Deep-dive commands marked (sudo) must be run by the user."
---

# Mac Lag Triage

Goal: name the real culprit (the launcher, not just the hungry process), prove it with
numbers, and give the user fixes. **Investigate and report only; never kill, quit or
reconfigure anything without the user's explicit OK.** A process may belong to another
Claude session or to work in progress.

Answer in the user's language (often Vietnamese).

## Level 1: snapshot (always start here)

```bash
bash ~/.claude/skills/mac-lag-triage/scripts/snapshot.sh        # --top N for longer lists
```

Read it in this order:

1. **Is the machine actually overloaded?** Compare the 1-min load to the number of cores
   (load ≫ cores = CPU queueing). Check CPU idle %, PhysMem unused, swap used and
   `memory_pressure` free %. Swap near full = RAM starvation, which feels worse than CPU.
2. **Separate symptoms from causes.** `kernel_task` high CPU means thermal throttling
   (check THERMAL) or heavy swap/compression. `fseventsd`, `mds`, `mdworker` busy means
   something is churning lots of files. `WindowServer` high means display/GPU load. These are
   usually *effects*.
3. **Look at `etime`.** Many processes only seconds old = something keeps spawning them
   (test runner, build, watcher, crash-restart loop). PROCESS SWARMS shows the total cost.
4. **Trace ancestry.** A bare `node`/`python` says nothing. Follow PPID up to the
   launcher: e.g. vitest worker ← vitest ← `pnpm --recursive` ← `run-tests.mjs` ← zsh ←
   `claude --name X` ← terminal. Report *who* started it (the user, a named Claude session,
   an editor's language server, launchd).
5. **Allocated vs used.** A VM (Docker, Claude Desktop VM, OrbStack) can hold GBs while its
   containers use little. Compare the VM's RSS and limit to `docker stats`.
6. **Hints.** `replayd` = screen recording/sharing; long-running Electron apps (Teams,
   Slack, Chrome helpers) often grow.

## Level 2: root cause in code

When the culprit is a script or tool, read its config to explain *why* it is heavy. Example:
`pnpm --recursive run` (4 packages in parallel by default) × vitest (~cores−1 workers each)
= dozens of node processes. Count packages and cores and do the multiplication. Typical fixes:
`--workspace-concurrency=1` / `npm_config_workspace_concurrency=1`, vitest/jest
`maxWorkers`, `make -j`, Docker memory limit, Resource Saver.

If the launcher is another Claude session, offer to message it (ListAgents → SendMessage
to its name, or to its supervisor/coordinator session). Give the facts, cause, numbered fixes,
and say who sent it.

## Level 3: when Level 1 does not explain the lag

Pick by symptom. Run non-sudo commands yourself; for (sudo) ones, suggest the user run
`! sudo ...`.

| Symptom | Commands |
|---|---|
| Lag comes and goes | `top -l 0 -s 2 -o cpu -n 10 > file` for 5–10 min, then correlate; (sudo) `powermetrics --samplers tasks,cpu_power,gpu_power,thermal -i 1000 -n 10` |
| CPU idle but still slow (disk) | `iostat -w 1 -c 10`; (sudo) `fs_usage -w -f filesys` or `-f diskio`; check free space; Spotlight indexing `node_modules` |
| RAM gone but no big RSS | `vm_stat 1` (swapins/outs rate); (sudo) `footprint -a`; `heap <pid>`, `leaks <pid>`; high `wired` = kernel/driver |
| Processes too short-lived to catch | loop `ps` and count by command/parent; (sudo) `eslogger exec`; `launchctl list`, `~/Library/LaunchAgents`; `log show --last 10m --predicate 'process == "ReportCrash"'` |
| UI stutter, CPU fine | `powermetrics --samplers gpu_power` (sudo); external high-res displays; `replayd`; `sample <pid> 5`, (sudo) `spindump` for hung apps |
| One suspect, need detail | `sample <pid> 5`, `lsof -p <pid>`, `nettop -P -L 1`, Instruments (Time Profiler) |
| Still unclear | quit suspects one at a time and re-measure load; test in a fresh user or Safe Mode |
| Hardware | `pmset -g therm`, `system_profiler SPPowerDataType` (battery health/charger), kernel errors via `log show --last 1h --predicate 'sender == "kernel"' \| grep -i error` |

## Report format

1. Overall state with numbers (load vs cores, CPU idle, free RAM, swap).
2. Culprits ranked, each with: what it is, what it costs, **who launched it**, and the evidence.
3. Fixes per culprit: immediate (wait / quit / stop) and lasting (config limits).
4. Ask before any kill/quit; say plainly what you did not do and why.
5. After the user acts or the job ends, **re-measure** and confirm the numbers dropped.
