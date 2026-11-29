---
title: "Phase 2: Series and part 1"
status: done
---

# Phase 2: Series and part 1

## Overview

Open the PR that creates series `roadmap-supervisor` and its part 1 in one commit, through
`mcp__cris-blog__create_post` with `newSeries`.

## Context Links

- `mcp__cris-blog__writing_guide` (re-read before writing; it is the authority on frontmatter, MDX and figures)
- `research/source-pack.md` from phase 1
- Existing series for tone and shape: `list_series` → `architect-solution`; `list_posts --series architect-solution`, `get_post` on one part

## Requirements

- Series frontmatter: `title` "Xây dựng roadmap-supervisor", `description` (≤240 chars), `topic` (e.g. `agent-skills`), `prefix` `RS`, `total` 9, `started` 2026-11-17, `upcoming` listing parts 2–9 by title. Series body: 2–3 short paragraphs on what the skill does and how the series is read (timeline, one problem per part).
- Part 1 frontmatter: `kind: blueprint`, `series: roadmap-supervisor`, `partNo: 1`, `date: 2026-11-17`, `title`, `description`, `tags` (`claude-code`, `agent-skills`, `roadmap-supervisor`, `herdr`). No `draft`.
- Part 1 body, in Vietnamese, short concrete sentences: why one operator needs a supervisor for many worker sessions; what the first version held (SKILL.md 158 lines, brief template, role→skill map, monitoring and operator gate); what it left unsolved (questions to the operator living only in chat), which leads to part 2.
- Figures: one `<Callout label="Đọc nhanh">` first; a `<Stepper>` of the supervise loop (brief → dispatch → monitor → accept → operator gate); a table of the first version's files and line counts.
- Body uses only allowed MDX: no `import`, `{…}`, HTML comments, autolinks or external images.

## Implementation Steps

1. Draft part 1 and the series body in `drafts/rs-01.mdx` and `drafts/series.md` inside this plan folder.
2. Run the guide's self-check list and the privacy grep from phase 1 on both.
3. Call `create_post` with `slug`, `frontmatter`, `body`, `newSeries`.
4. On `issues`, fix the draft and call again (no branch is created on failure). Record the returned PR URL in `drafts/prs.md`.

## Todo

- [x] Draft series and part 1
- [x] Self-check and privacy grep
- [x] `create_post` succeeds; PR URL recorded

## Success Criteria

A PR on `agent/post/<rs-01 slug>` exists that adds the series and part 1, and its CI comment links a preview.

## Risk Assessment

- `upcoming` titles drift from the final part titles. Mitigation: take them from the source pack and reuse them verbatim in phase 3.
