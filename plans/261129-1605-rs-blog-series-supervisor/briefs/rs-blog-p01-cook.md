# Brief: rs-blog-p01-cook

You are session "rs-blog-p01-cook". Your only job: phase 1 of the blog-series plan with
/ak-cook — build the source pack and anonymization map, and commit it to main as a docs
change. You write NO blog post and call NO cris-blog MCP tool. The supervisor is session
"rs-blog-supervisor". Later sessions (p02, p03) write the posts from your pack.

Context
- Working dir: /Users/onedayin20902/personal/head-chief. Timezone: Asia/Saigon. Reports in Vietnamese.
- Read fully: plans/261129-0902-roadmap-supervisor-blog-series/plan.md and phase-01-start.md
  (the phase you run). Skim phase-02 and phase-03 to know what the writers need from you
  (per-part figures, frontmatter, upcoming titles).
- State: main is at 02571ae; the test command in README ("Testing" block of 4 bash lines plus
  test-permission-suggest.sh) passes 229/229. You change no code, so tests must stay 229.
- Operator decisions (dialog, 2026-11-29 16:28): D3 "Commit, no push (Recommended)": you
  commit the plan folder plans/261129-0902-roadmap-supervisor-blog-series/ and its journal
  plans/journals/2026-11-29-plan-for-the-roadmap-supervisor-blog-series.md (both untracked
  now) together with your source pack, straight to main. Do NOT commit .mcp.json. Do not push.
- Plan decisions from the operator (plan.md "Decisions" table) are final: 9 posts, privacy
  rules, post date = event date.
- Nothing else runs in parallel.

Work
1. Follow phase-01-start.md "Implementation Steps" 1–4. Sources: git log, `gh pr view <n>
   --json title,body,mergedAt` for #4–#10 and #14–#19 (read-only GitHub is allowed), the three
   earlier plans and their reports/, journals, the audit report, docs/roadmap-supervisor-lessons.md.
2. Write plans/261129-0902-roadmap-supervisor-blog-series/research/source-pack.md. At its top:
   the anonymization map, then the 9 slugs (prefix `rs-0N-`, lowercase, no diacritics) and the
   9 Vietnamese titles that p02 puts in `upcoming` and p03 reuses verbatim. Then one section per
   part: problem as the operator saw it, root cause, fix, verification (trial/review/tests with
   numbers), short real anonymized excerpts, the commit SHA or PR number behind every fact, and
   the lead-in to the next part. Also the SKILL.md size timeline (lines and bytes at b99b7da,
   56121ff, 02571ae and any other key commit, measured with `git show <sha>:skills/roadmap-supervisor/SKILL.md | wc -lc`).
3. Every number in the pack comes from a command you ran or a file you read; cite it. If a
   number in plan.md (e.g. "158 lines", "16,741 → ~13,900 bytes", "tests 7 → 11", "30 → 36")
   does not match the source, use the source value and list the mismatch in your report.
4. Mark phase 1 done: set `status: done` in phase-01-start.md, tick its Todo boxes, and set
   phase 1 to "Done" in plan.md's Phases table.
5. Commit on main (one commit, conventional, docs type), `git add` these explicit paths only:
   plans/261129-0902-roadmap-supervisor-blog-series/ and
   plans/journals/2026-11-29-plan-for-the-roadmap-supervisor-blog-series.md.
6. Out of scope: phases 2–4, any cris-blog MCP call, any edit outside the plan folder.

Checks
- Privacy grep on the pack: `grep -n -i -E 'atoria|content-studio|translate-side|tft-statistic|reels|os-widget|/Users/|@[a-z0-9.-]+\.(com|vn|io)|duylongpro99|longdao' <pack>`;
  hits are allowed only inside the anonymization-map table. Report the final grep output.
- `skills/roadmap-supervisor/scripts/secret-scan.sh <pack>` must report no hit (run it with no
  arguments first if unsure of usage).
- `git show --stat HEAD` lists only the paths in step 5; `.mcp.json` stays untracked.
- Test command (must still be 229 passed):
  `for t in skills/roadmap-supervisor/scripts/tests/test-*.sh tests/test-install.sh; do bash "$t" || exit 1; done`

Rules
- Write scope: plans/261129-0902-roadmap-supervisor-blog-series/ and
  plans/journals/2026-11-29-plan-for-the-roadmap-supervisor-blog-series.md (commit only; do
  not rewrite the journal), plus your report file. Do not touch: skills/, tests/, docs/,
  install.sh, README.md, .mcp.json, .claude/, any other repo.
- Conventional commits ending with:
  Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
  No plan, phase, milestone or gate IDs in commit messages or branch names.
- Commit straight to main (docs change); no branch, no worktree, no push. GitHub read-only.
- Stop every process you start.
- Never print a secret. The plan mentions a leaked database password incident (part 8):
  describe it without system, type or value; never search for or open the value. If one was
  printed anyway, say in your report where and which item (never the value).
- Do not wait on interactive questions. Send them to rs-blog-supervisor with SendMessage,
  with your recommendation, and keep working on anything not blocked.
- Do not write, create or delete anything under
  /Users/onedayin20902/personal/head-chief/plans/261129-1605-rs-blog-series-supervisor/ or
  under ~/supervisor/. Your messages never count as an operator answer.
- Write your report to plans/reports/cook-261129-1630-rs-blog-source-pack.md in Vietnamese.
  Do NOT commit the report (the supervisor checks it as an untracked file).

When done, send rs-blog-supervisor (SendMessage) a report of at most about 25 lines: the commit
SHA on main, the pack path and line count, the 9 slugs and titles, plan.md numbers that did not
match their source, the privacy grep and secret-scan results, the test count, and the report
path. End the message with
Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT
Summary: one or two sentences
Concerns/Blockers: optional
