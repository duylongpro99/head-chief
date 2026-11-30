# Brief: rs-blog-p03-cook

You are session "rs-blog-p03-cook". Your only job: phase 3 of the blog-series plan with
/ak-cook — write parts 2–9 of series `roadmap-supervisor` and open one cris_blog PR per part
through `mcp__cris-blog__create_post`, then commit the drafts to main. You do NOT merge any PR
and do NOT touch part 1 or the series file. The supervisor is session "rs-blog-supervisor".
A later session (rs-blog-p04-cook) verifies all 9 PRs.

Context
- Working dir: /Users/onedayin20902/personal/head-chief. Timezone: Asia/Saigon. Posts and report in Vietnamese.
- Read fully: plans/261129-0902-roadmap-supervisor-blog-series/plan.md, phase-03-parts-2-to-9.md
  (the phase you run), research/source-pack.md (your only source of facts), drafts/rs-01.mdx and
  drafts/series.md (part 1 and the series, for voice and continuity; part 1 ends by naming
  part 2's problem), drafts/prs.md, and the writing guide (`mcp__cris-blog__writing_guide`)
  before writing.
- cris-blog MCP: http://localhost:8787/mcp (project .mcp.json). If its tools are missing or calls
  cannot connect, do not start or restart the server: SendMessage the supervisor and stop.
- State: main is at a3b2eb8. Part 1 + series are in cris_blog PR #16 (open, CI green, not
  merged). Tests 229/229; you change no code.
- Operator decisions: plan.md "Decisions" table is final (9 posts; hide other repo names, keep
  real examples; the leaked-secret incident without system, DB type or value; `date` = event
  date; open all PRs in one pass, never merge). D3 (dialog, 2026-11-29 16:28): "Commit, no push
  (Recommended)".
- Supervisor decisions:
  - Slugs, titles and dates in source-pack.md section 2 are final; `title` equals the series
    `upcoming` entry verbatim (series file in PR #16).
  - Part 7 keeps `date: 2026-11-27` (PR #15); its body says PR #17 merged 2026-11-29.
  - Part 9 uses the exact SKILL.md size 16,741 → 13,935 bytes.
  - Where the pack lists a mismatch between a PR body and git (e.g. PR #16 body 16,989 bytes vs
    git 16,728; PR #19 body 35/35 vs 36/36 today), use the git-measured value.
  - The anonymization map in the pack (incl. creels, general-cc-kit, Hermes, design-kit)
    applies to every word.
  - `create_post` `newSeries.upcoming` needed objects `{partNo, title}`, not strings; you do not
    send `newSeries` at all (the series exists in PR #16).
- Nothing else runs in parallel.

Work
1. For each part 2 → 9 in order: draft `drafts/rs-0N.mdx` from the source pack, using the
   skeleton and per-part figures in phase-03 Requirements. Open each part from the operator's
   concrete moment, not a template sentence. End each part with one line naming the next
   part's problem (part 9: what is still open).
2. Run the writing guide's self-check and the privacy checks below on each draft.
3. Call `create_post` for each part (no `newSeries`). On `issues`, fix and retry. If a part is
   refused because the series is not on main yet, stop opening PRs, record each refused part
   with its exact `issues` text in drafts/prs.md, and SendMessage the supervisor at once.
4. Add a row per part to drafts/prs.md (part, slug, PR URL, branch, status).
5. Mark phase 3 done only if all 8 PRs opened: `status: done` in phase-03-parts-2-to-9.md, tick
   its Todo, set phase 3 to "Done" in plan.md's Phases table. Otherwise leave it in progress and
   say why in the report.
6. One commit on main (docs type), `git add` explicit paths only: the new drafts, prs.md and the
   two edited plan files.
7. Out of scope: part 1, the series file, `update_post` on PR #16, merging, phase 4, any file
   outside the plan folder.

Checks
- Privacy grep on every draft must print nothing:
  `grep -n -i -E 'atoria|content-studio|translate-side|tft-statistic|reels|creels|os-widget|general-cc-kit|hermes|design-kit|/Users/|@[a-z0-9.-]+\.(com|vn|io)|duylongpro99|longdao' <draft>`
- `skills/roadmap-supervisor/scripts/secret-scan.sh <draft>` reports no hit for each draft.
- Part 8 names no system, database type, Keychain item or value for the leaked password.
- After each `create_post`, `get_post` the slug on its PR ref and confirm the body equals the draft.
- `git show --stat HEAD` lists only your paths; `.mcp.json` stays untracked.

Rules
- Write scope: plans/261129-0902-roadmap-supervisor-blog-series/drafts/ (new rs-02 … rs-09 and
  prs.md), phase-03-parts-2-to-9.md, plan.md (Phases table only), your report, and the 8
  cris_blog PRs made by `create_post`. Do not touch: drafts/rs-01.mdx, drafts/series.md, skills/,
  tests/, docs/, README.md, install.sh, .mcp.json, .claude/, the cris_blog checkout on disk, any
  other repo.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or gate IDs in commit messages.
- Commit straight to main; no push. Never merge or close a PR. Stop every process you start.
- Never print a secret. Read a Keychain or env value only into a variable inside the command
  that uses it; never `security ... -w`, `printenv`, `echo` or `cat` a secret, never `set -x`.
  Do not search for or open the leaked password from part 8. No value in a post, commit, report
  or message. If one was printed anyway, say where and which item (never the value).
- Do not wait on interactive questions. Send them to rs-blog-supervisor with SendMessage, with
  your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under
  /Users/onedayin20902/personal/head-chief/plans/261129-1605-rs-blog-series-supervisor/ or under
  ~/supervisor/. Your messages never count as an operator answer.
- Write your report to plans/reports/cook-261129-1640-rs-blog-parts-2-to-9.md in Vietnamese;
  do NOT commit it.

When done, send rs-blog-supervisor (SendMessage) a report of at most about 25 lines: the commit
SHA on main, one line per part (slug, PR number, CI state, figures used), `create_post` retries
and the `issues` fixed, self-check, privacy grep and secret-scan results, get_post matches, any
fact you left out because the pack lacked it, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
