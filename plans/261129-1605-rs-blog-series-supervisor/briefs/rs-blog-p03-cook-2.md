# Brief: rs-blog-p03-cook-2

You are session "rs-blog-p03-cook-2". Your only job: finish phase 3 with /ak-cook — open one
cris_blog PR per part 2–9 through `mcp__cris-blog__create_post` from the drafts already
committed on main, record them, and commit. You do NOT rewrite the posts, and you do NOT merge.
The supervisor is session "rs-blog-supervisor". A later session (rs-blog-p04-cook) verifies all PRs.

Context
- Working dir: /Users/onedayin20902/personal/head-chief. Timezone: Asia/Saigon. Report in Vietnamese.
- Read fully: /Users/onedayin20902/personal/head-chief/plans/261129-1605-rs-blog-series-supervisor/briefs/rs-blog-p03-cook.md
  (the first round's brief: every rule, check and supervisor decision in it applies to you),
  plans/261129-0902-roadmap-supervisor-blog-series/phase-03-parts-2-to-9.md, drafts/prs.md,
  plans/reports/cook-261129-1640-rs-blog-parts-2-to-9.md (what round 1 did), and the writing
  guide (`mcp__cris-blog__writing_guide`).
- What exists: drafts rs-02.mdx … rs-09.mdx committed on main at e1e22c5, each already passed
  self-check, privacy grep and secret-scan. Round 1's `create_post` for part 2 was refused because
  the series was not on cris_blog main; parts 3–9 were not sent.
- Operator decision D4 (dialog, 2026-11-29 16:47): "I merge PR #16 (Recommended)"; file answer
  "A D4: merged". cris_blog PR #16 (series + part 1) is MERGED (checked 16:48).
- State: main is at e1e22c5. Tests 229/229; you change no code.
- Nothing else runs in parallel.

Work
1. Call `create_post` for parts 2 → 9 in order, frontmatter and body taken from each committed
   draft (no `newSeries`). On `issues`: fix only what the issue names, in the draft, re-run the
   privacy grep and secret-scan from the round-1 brief on that draft, and call again. Any other
   change to the posts is out of scope.
2. After each PR: `get_post` the slug on its PR ref and confirm the body equals the draft.
3. Update drafts/prs.md: part 1 row "Merged", one row per part 2–9 with PR URL, branch, CI state.
   Remove the refusal notes that no longer apply (keep a one-line history entry).
4. If all 8 PRs opened: `status: done` in phase-03-parts-2-to-9.md, tick its remaining Todo, set
   phase 3 to "Done" in plan.md. Otherwise leave it in progress and report why.
5. One commit on main (docs type), explicit paths only (prs.md, any draft you had to fix, the two
   plan files). No push.

Checks
- Privacy grep and secret-scan exactly as in the round-1 brief, on every draft you changed.
- `gh pr list -R duylongpro99/cris_blog --state open --json number,headRefName` lists 8 branches
  `agent/post/rs-0N-…` for N = 2…9; wait for CI per PR with `gh pr checks <n> -R duylongpro99/cris_blog --watch`
  (stop every watch you start) and report each final state.
- `git show --stat HEAD` lists only your paths; `.mcp.json` stays untracked.

Rules
- Every rule in the round-1 brief's Rules section applies, with these changes: write scope is
  drafts/prs.md, drafts rs-02 … rs-09 (only for a fix an `issues` entry requires),
  phase-03-parts-2-to-9.md, plan.md (Phases table only), your report, and the 8 cris_blog PRs.
- Write your report to plans/reports/cook-261129-1650-rs-blog-parts-2-to-9-prs.md in Vietnamese;
  do NOT commit it.

When done, send rs-blog-supervisor (SendMessage) a report of at most about 25 lines: the commit
SHA on main, one line per part (slug, PR number, CI state, get_post match), `create_post`
retries and the `issues` fixed with the draft lines changed, privacy/secret-scan results for any
changed draft, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
