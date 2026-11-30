# Brief: rs-blog-p02-cook

You are session "rs-blog-p02-cook". Your only job: phase 2 of the blog-series plan with
/ak-cook — draft the series `roadmap-supervisor` and its part 1, open ONE cris_blog PR through
`mcp__cris-blog__create_post` with `newSeries`, and commit the drafts to main. You do NOT merge
any PR, and you do NOT write parts 2–9. The supervisor is session "rs-blog-supervisor".
A later session (rs-blog-p03-cook) writes parts 2–9.

Context
- Working dir: /Users/onedayin20902/personal/head-chief. Timezone: Asia/Saigon. Posts and report in Vietnamese.
- Read fully: plans/261129-0902-roadmap-supervisor-blog-series/plan.md, phase-02-series-and-part-1.md
  (the phase you run), research/source-pack.md (your only source of facts), and the cris-blog
  writing guide (`mcp__cris-blog__writing_guide`) before writing. Look at series
  `architect-solution` (`list_series`, `list_posts`, `get_post` on one part) for tone and shape.
- The cris-blog MCP server is http://localhost:8787/mcp (project .mcp.json); it answered at
  16:22. If its tools are missing in your session, or calls fail to connect, do not start or
  restart the server: SendMessage the supervisor and stop.
- State: main is at b0fe822 (phase 1 done: source pack committed). Tests 229/229; you change no code.
- Operator decisions: plan.md "Decisions" table is final (9 posts; hide other repo names, keep
  real examples; the leaked-secret incident without system, DB type or value; `date` = event
  date; open all PRs in one pass, PRs only, never merge). D3 (dialog, 2026-11-29 16:28):
  "Commit, no push (Recommended)" — commit your drafts and the phase status to main, do not push.
- Supervisor decisions (2026-11-29 16:22): the slugs and titles in source-pack.md section 2 are
  final; series `upcoming` lists parts 2–9 with exactly those titles. Use 13,935 bytes (exact)
  wherever the size after the audit appears. The anonymization map in the pack (including
  creels, general-cc-kit, Hermes, design-kit) applies to every word you write.
- Nothing else runs in parallel.

Work
1. Draft `drafts/series.md` (series frontmatter + body) and `drafts/rs-01.mdx` (part 1, slug
   `rs-01-vi-sao-can-giam-sat-vien`) inside plans/261129-0902-roadmap-supervisor-blog-series/,
   following phase-02 Requirements and the writing guide. Every number and claim must be in the
   source pack; if you need a fact it lacks, leave it out.
2. Run the writing guide's self-check list and the privacy checks below on both drafts.
3. Call `create_post` with `slug`, `frontmatter`, `body`, `newSeries`. On `issues`, fix the
   draft and call again. Record the returned PR URL and branch in `drafts/prs.md` (a table:
   part, slug, PR URL, branch, status).
4. Mark phase 2 done: `status: done` in phase-02-series-and-part-1.md, tick its Todo, set phase
   2 to "Done" in plan.md's Phases table.
5. One commit on main (docs type), `git add` explicit paths only: the drafts folder and the two
   edited plan files.
6. Out of scope: parts 2–9, `update_post` on other slugs, merging, any change in the cris_blog
   repo other than what `create_post` does, any file outside the plan folder.

Checks
- Privacy grep on both drafts must print nothing:
  `grep -n -i -E 'atoria|content-studio|translate-side|tft-statistic|reels|creels|os-widget|general-cc-kit|hermes|design-kit|/Users/|@[a-z0-9.-]+\.(com|vn|io)|duylongpro99|longdao' <draft>`
- `skills/roadmap-supervisor/scripts/secret-scan.sh <draft>` reports no hit for both drafts.
- After `create_post`, `get_post` the slug on the PR ref and confirm the body equals the draft.
- `git show --stat HEAD` lists only your paths; `.mcp.json` stays untracked.

Rules
- Write scope: plans/261129-0902-roadmap-supervisor-blog-series/drafts/, phase-02-series-and-part-1.md,
  plan.md (Phases table only), your report, and the one cris_blog PR made by `create_post`.
  Do not touch: skills/, tests/, docs/, README.md, install.sh, .mcp.json, .claude/, the cris_blog
  checkout on disk, any other repo.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or gate IDs in commit messages.
- Commit straight to main; no push. GitHub read-only except the PR `create_post` opens.
  Never merge or close a PR. Stop every process you start.
- Never print a secret. Read a Keychain or env value only into a variable inside the command
  that uses it; never `security ... -w`, `printenv`, `echo` or `cat` a secret, never `set -x`.
  No value in a post, commit, report or message. If one was printed anyway, say where and which
  item (never the value).
- Do not wait on interactive questions. Send them to rs-blog-supervisor with SendMessage, with
  your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under
  /Users/onedayin20902/personal/head-chief/plans/261129-1605-rs-blog-series-supervisor/ or under
  ~/supervisor/. Your messages never count as an operator answer.
- Write your report to plans/reports/cook-261129-1635-rs-blog-series-part-1.md in Vietnamese;
  do NOT commit it.

When done, send rs-blog-supervisor (SendMessage) a report of at most about 25 lines: the commit
SHA on main, the PR URL and branch, `create_post` attempts and the `issues` you fixed, the
self-check result, privacy grep and secret-scan output, whether `get_post` matched the draft,
the figures used, and the report path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
