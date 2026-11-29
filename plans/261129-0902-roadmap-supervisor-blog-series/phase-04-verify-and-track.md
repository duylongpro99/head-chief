---
title: "Phase 4: Verify PRs and track"
status: done
---

# Phase 4: Verify PRs and track

## Overview

Check that every PR built, read the previews, and leave a clear state for the blog owner.

## Requirements

- For each PR in `drafts/prs.md`: CI passed and posted a preview link.
- Read each preview end to end (browser or `get_post` on the PR ref): figures render, a no-JS read still makes sense, series navigation shows 9 parts in order.
- Final privacy pass on the published bodies (from `get_post`), not only on the drafts.

## Implementation Steps

1. `get_post` each slug; confirm `ref` is the PR branch and the body matches the draft.
2. Open each preview link; note rendering issues. Fix with `get_post` → `update_post` (with `sha`) on the same PR.
3. Grep each returned body for the real names in the anonymization map, `/Users/`, `@`-emails and `secret-scan.sh` hits.
4. Update `drafts/prs.md` with status per part and hand the list to the user for merge, part 1 first.

## Todo

- [x] CI and preview for 9 PRs
- [x] Rendering fixes applied
- [x] Privacy pass on returned bodies
- [x] Merge list handed to the user

## Success Criteria

All 9 PRs green with previews read, no privacy hits, and the user has the merge order.

## Risk Assessment

- Merging parts before part 1 can break the series link. Mitigation: the hand-off states that part 1 merges first.
