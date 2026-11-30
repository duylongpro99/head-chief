# Brief: rs-blog-p04-cook

You are session "rs-blog-p04-cook". Your only job: phase 4 of the blog-series plan with
/ak-cook — verify the 9 posts as published in cris_blog (part 1 merged, parts 2–9 in open PRs),
fix rendering or privacy problems on the PR branches with `update_post`, and hand the operator a
merge list. You do NOT merge or close any PR. The supervisor is session "rs-blog-supervisor".

Context
- Working dir: /Users/onedayin20902/personal/head-chief. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: plans/261129-0902-roadmap-supervisor-blog-series/plan.md, phase-04-verify-and-track.md
  (the phase you run), drafts/prs.md, research/source-pack.md section 1 (anonymization map), and
  the writing guide (`mcp__cris-blog__writing_guide`).
- State: main is at a706e4c. cris_blog PR #16 (series + part 1) is MERGED by the operator (D4,
  2026-11-29 16:47). PRs #17–#24 (parts 2–9) are open, CI green, each with a preview link in a
  CI comment. Tests 229/229; you change no code.
- Operator decisions: plan.md "Decisions" table is final; never merge (the operator merges).
  D3: "Commit, no push (Recommended)".
- Nothing else runs in parallel.

Work
1. For part 1 (merged) and each PR #17–#24: `get_post` the slug (part 1 on main, others on the PR
   ref) and save the returned body to a temp file in your scratchpad.
2. Final privacy pass on the RETURNED bodies (not the drafts):
   `grep -n -i -E 'atoria|content-studio|translate-side|tft-statistic|reels|creels|os-widget|general-cc-kit|hermes|design-kit|/Users/|@[a-z0-9.-]+\.(com|vn|io)|duylongpro99|longdao|postgres|mysql|keychain' <body>`
   must print nothing, and `skills/roadmap-supervisor/scripts/secret-scan.sh <body>` must report no hit.
   If a grep hit is a legitimate public term, explain it in the report instead of changing it.
3. Read each preview end to end: find the preview URL in the PR's CI comment
   (`gh pr view <n> -R duylongpro99/cris_blog --comments`) and fetch the page (curl or WebFetch;
   use a browser only if needed, and close every tab/process you open). Check: every figure
   (Callout, Stepper, SelfCheck, ScenarioTabs, tables) renders; the text still makes sense without
   JS; series navigation shows 9 parts in date order. Note each problem with the part and section.
4. Fix rendering or privacy problems on the same PR with `get_post` → `update_post` (with `sha`),
   then mirror the same change into the draft in drafts/ so the repo matches. Part 1 is merged:
   do NOT edit it; report any problem in part 1 to the supervisor instead.
5. Update drafts/prs.md: final status per part (CI, preview read, problems fixed) and a merge
   order section for the operator (part 1 already merged; then 2 → 9 by partNo).
6. Mark phase 4 done: `status: done` in phase-04-verify-and-track.md, tick Todo (the "merge list
   handed to the user" item is done when prs.md has the merge order and your report states it),
   set phase 4 "Done" in plan.md's Phases table, and the plan's `status:` frontmatter to
   `completed` only if phases 1–4 are all Done.
7. One commit on main (docs type), explicit paths only. No push.
8. Out of scope: rewriting posts beyond a concrete rendering/privacy fix, merging, any change
   outside the plan folder and the 8 open PRs.

Checks
- Privacy grep and secret-scan output for all 9 returned bodies (step 2).
- For any `update_post`: `gh pr checks <n> -R duylongpro99/cris_blog --watch` ends green (stop
  every watch you start), and `get_post` matches the updated draft.
- `gh pr list -R duylongpro99/cris_blog --state open` still lists PRs #17–#24, none merged by you.
- `git show --stat HEAD` lists only your paths; `.mcp.json` stays untracked.

Rules
- Write scope: plans/261129-0902-roadmap-supervisor-blog-series/drafts/ (prs.md; rs-02 … rs-09
  only to mirror a fix), phase-04-verify-and-track.md, plan.md (Phases table and `status:`), your
  report, and `update_post` on PRs #17–#24. Do not touch: drafts/rs-01.mdx, drafts/series.md,
  the merged part 1 or series in cris_blog, skills/, tests/, docs/, README.md, install.sh,
  .mcp.json, .claude/, the cris_blog checkout on disk, any other repo.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or gate IDs in commit messages.
- Commit straight to main; no push. Never merge or close a PR. Stop every process you start
  (`pgrep -fl chrome` / browser tabs you opened, any `gh ... --watch`).
- Never print a secret. Read a Keychain or env value only into a variable inside the command
  that uses it; never `security ... -w`, `printenv`, `echo` or `cat` a secret, never `set -x`.
  No value in a post, commit, report or message. If one was printed anyway, say where and which
  item (never the value).
- Do not wait on interactive questions. Send them to rs-blog-supervisor with SendMessage, with
  your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under
  /Users/onedayin20902/personal/head-chief/plans/261129-1605-rs-blog-series-supervisor/ or under
  ~/supervisor/. Your messages never count as an operator answer.
- Write your report to plans/reports/cook-261129-1700-rs-blog-verify-prs.md in Vietnamese; do NOT
  commit it.

When done, send rs-blog-supervisor (SendMessage) a report of at most about 25 lines: the commit
SHA on main, one line per part (PR, CI, preview read, problems found/fixed), privacy grep and
secret-scan results on the returned bodies, series navigation result, any problem in part 1, the
merge order, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
