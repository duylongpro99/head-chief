# Supervisor state

## Config

- Source: /Users/onedayin20902/personal/head-chief/plans/261129-0902-roadmap-supervisor-blog-series/plan.md (shape: plan of phases, 4 phases, sequential)
- Supervisor session: rs-blog-supervisor
- Main branch: main (head at start 02571ae)
- Test command: `for t in skills/roadmap-supervisor/scripts/tests/test-*.sh tests/test-install.sh; do bash "$t" || exit 1; done` — baseline 229 passed (42+87+9+36+55) on 02571ae
- Operator language: Vietnamese; timezone Asia/Saigon
- pending-watch.sh=/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/pending-watch.sh
- supervisor-check.sh=/Users/onedayin20902/personal/head-chief/skills/roadmap-supervisor/scripts/supervisor-check.sh
- create-session.sh=/Users/onedayin20902/personal/head-chief/skills/managed-session/scripts/create-session.sh
- stop-session.sh=/Users/onedayin20902/personal/head-chief/skills/managed-session/scripts/stop-session.sh
- Session dir: /Users/onedayin20902/personal/head-chief
- Worker models: strongest=fable, default=opus, cheaper=sonnet (D1)
- Max parallel sessions: 3 (D2)
- Post-merge steps: none; no push, the operator pushes (D3)
- External dependency: cris-blog MCP at http://localhost:8787/mcp (wrangler dev from ~/personal/agent/cris_blog); answered 401 (alive) at 2026-11-29 16:20
- Loop prompt: Sử dụng chính skill roadmap supervisor để run ak cook plans/261129-0902-roadmap-supervisor-blog-series. Supervisor folder: /Users/onedayin20902/personal/head-chief/plans/261129-1605-rs-blog-series-supervisor. Follow the Resume section of the roadmap-supervisor skill: read /Users/onedayin20902/personal/head-chief/plans/261129-1605-rs-blog-series-supervisor/state.md and rebuild state before acting.
- loop: finished 2026-11-29 17:36 (stopped; ledger closed)

## Items

| Item | Phase | Depends on | Gate | Status | Done commit |
|---|---|---|---|---|---|
| p01 | Source pack and anonymization map | — | D1, D2, D3 | done; failed rounds: 0 | b0fe822 |
| p02 | Series and part 1 (create_post + newSeries, opens cris_blog PR) | p01 | sends off machine: covered by plan decision (open all PRs) | done (cris_blog PR #16 open); failed rounds: 0 | a3b2eb8 |
| p03 | Parts 2 to 9 (8 PRs) | p02 | same as p02 | done (cris_blog PRs #17–#24 open, CI green); failed rounds: 0 | a706e4c (+ e1e22c5) |
| p04 | Verify PRs and track | p03 | — | done (merge list in drafts/prs.md); failed rounds: 0 | 13f5510 |

## Decisions

- 2026-11-29 16:15 · operator (plan.md, 2026-11-29) · 9 posts by problem; hide other repo names; post date = event date; open all 9 PRs in one pass. Covers the off-machine gate for create_post/update_post PRs on cris_blog (no merging).
- 2026-11-29 16:20 · supervisor · Role for p01–p04 is `-cook` with /ak-cook; no `-review` session: no product code changes, outputs are plan-folder docs plus cris_blog PRs that the blog owner reviews; supervisor verifies drafts, PR URLs and privacy greps itself.
- 2026-11-29 16:20 · supervisor · Phases run one at a time in order (each consumes the previous phase's output).
- 2026-11-29 16:28 · operator D1 (dialog + file 'A') · worker models strongest=fable, default=opus, cheaper=sonnet.
- 2026-11-29 16:28 · operator D2 (dialog + file 'A') · parallel cap 3.
- 2026-11-29 16:28 · operator D3 (dialog + file 'A') · p01 commits the blog-series plan folder + its journal (not .mcp.json) with the source pack to main as docs; each phase commits its drafts and phase status to main; no post-merge step, no push.
- 2026-11-29 16:22 · supervisor · Part 7 keeps date 2026-11-27 (PR #15, where the work started) although PR #17 merged 2026-11-29; the post body states both dates. Covers p03.
- 2026-11-29 16:22 · supervisor · Use the exact 13,935 bytes (02571ae) instead of "~13,900"; anonymization map additions from the source pack (creels, general-cc-kit, Hermes, design-kit) apply to every post.
- 2026-11-29 16:32 · supervisor · drafts/prs.md may hold the cris_blog PR URLs (owner name is already public in this repo's README); the privacy rules apply to post bodies. Covers p03, p04.
- 2026-11-29 16:32 · supervisor · Parts 2–9 run in one session, not two in parallel: both would commit to main in the same checkout and share drafts/prs.md.
- 2026-11-29 16:40 · supervisor · p03 worker must not call upsert_series (would duplicate PR #16); merging PR #16 asked as D4.
- 2026-11-29 16:45 · supervisor · p03 BLOCKED is not a failed round (external precondition). Resume session rs-blog-p03-cook-2 opens PRs from committed drafts after D4; its accept uses --also e1e22c5.
- 2026-11-29 16:47 · operator D4 (dialog) · "I merge PR #16 (Recommended)": the operator merges cris_blog PR #16 and replies "D4: merged"; then rs-blog-p03-cook-2 opens PRs for parts 2–9.
- 2026-11-29 17:36 · supervisor · Finish: all 4 phases accepted; permission-suggest proposed nothing; ledger closed to pending-decisions.final.md.
