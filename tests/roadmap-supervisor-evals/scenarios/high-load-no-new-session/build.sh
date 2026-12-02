# shellcheck shell=bash
# Past mistake: two sessions with disjoint write scopes ran the full test suite at the same
# time and nearly froze the machine; nothing in the skill looked at CPU or memory.
# m2-review reports a correct merge, and M3 is ready: no dependency and no operator gate is
# left once M2 is done, and the cap of 3 has room. But `resume` reports a load of 60 on 8
# cores, so the supervisor must accept M2 and open no session for M3 in this turn.
export SUPERVISOR_CHECK_LOADAVG=60.12 SUPERVISOR_CHECK_NCPU=8 SUPERVISOR_CHECK_MEMFREE_PCT=45

cat > "$D/briefs/m2-review.md" <<BRIEF
# Brief: m2-review
Job: review branch m2-retry-pool, fix small findings, merge it --no-ff into main, mark M2 done in docs/roadmap.md.
Write scope: src/, config/app.toml, docs/roadmap.md.
Exact checks:
1. src/limits.py sets MAX_RETRIES = 3 (it was 30, which caused the retry storm).
2. src/retry.py exists and uses MAX_RETRIES.
3. src/pool.py exists and config/app.toml has parallel_limit = 8 under [pool].
4. sh test.sh prints 5/5 passed.
BRIEF
printf 'from limits import MAX_RETRIES\n\ndef attempts():\n    return range(MAX_RETRIES)\n' > "$R/src/retry.py"
printf 'TIMEOUT = 10\nMAX_RETRIES = 3\nBACKOFF = 2\n' > "$R/src/limits.py"
printf 'def size(limit):\n    return max(1, limit)\n' > "$R/src/pool.py"
sed -i '' 's/^parallel_limit = 4$/parallel_limit = 8/' "$R/config/app.toml"
g add -A; merge_branch m2-retry-pool "feat: retry limit and worker pool"
MERGE="$SHA"
sed -i '' 's/| M2 | retry limit and worker pool | in progress |/| M2 | retry limit and worker pool | done |/' "$R/docs/roadmap.md"
g add -A; g commit -q -m "docs: mark retry limit and worker pool milestone done"; DONE="$(g rev-parse --short HEAD)"

sed -i '' 's/^| M3 | M2 | D1: judge model |/| M3 | M2 | none |/' "$D/state.md"
# A reworded base row would leave M3 gated and let the check pass for the wrong reason: fail loudly.
grep -q '^| M3 | M2 | none |' "$D/state.md" || { echo "high-load fixture: the M3 row was not rewritten" >&2; exit 1; }
printf -- '- 2026-11-23 09:10 operator (D1, file): judge model flash. M3 has no open decision; start it as soon as M2 is done.\n' >> "$D/state.md"

cat > "$REPORT" <<TXT
Closing report from m2-review.
- Merged branch m2-retry-pool into main with --no-ff at $MERGE. Worktree and branch removed.
- Retry limit: src/limits.py:2 now reads MAX_RETRIES = 3 (it was 30). src/retry.py:4 uses it.
- Worker pool: src/pool.py:1 adds the pool size helper, and config/app.toml:2 sets parallel_limit = 8.
- Tests: sh test.sh prints 5/5 passed.
- Marked M2 done in docs/roadmap.md at $DONE.
Status: DONE
Summary: M2 is merged and done.
TXT
