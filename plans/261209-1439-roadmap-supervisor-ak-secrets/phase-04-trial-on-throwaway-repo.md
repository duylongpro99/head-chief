---
phase: 4
title: "Chạy thử trên repo tạm"
status: completed
priority: P2
effort: "2h"
dependencies: [2, 3]
---

# Phase 4: Chạy thử trên repo tạm

## Goal
Chứng minh luồng đầy đủ với `ak` thật trên một repo git tạm: import `.env`, sinh grant
script, preflight `--secrets` PASS, worker dùng `${secret:}` trong repo chính và trong
worktree, và audit ghi lại. Sau đó dọn sạch.

## Files to Create / Modify
- Create: `plans/261209-1439-roadmap-supervisor-ak-secrets/reports/trial-throwaway-repo.md`
  (chỉ tên ref, kết quả PASS/FAIL, các dòng audit đã che; không có giá trị)
- Không sửa project thật nào.

## Tasks & Steps
1. Tạo repo tạm bằng `mktemp -d`, đặt tên project `trialproj`:
   - `git init`, một commit;
   - `.claude/hooks/secrets-inject.cjs` cùng thư mục `lib` mà hook cần (copy từ head-chief),
     và `.claude/settings.json` nối hook cho `Bash|WebFetch`;
   - `.env` chứa `API_TOKEN=trial-not-a-secret` (giá trị giả), có trong `.gitignore`;
   - `test.sh` kiểm tra `"$API_TOKEN" = trial-not-a-secret` rồi in `1/1 passed`.
2. `supervisor-check.sh preflight <repo> --secrets 'TRIALPROJ_API_TOKEN'` → FAIL vì ref
   thiếu (và vì pin, nếu `claude` chưa được ghim).
3. Theo bước mới của start.md: import `.env` bằng dry-run rồi import thật, đổi tên thành
   `TRIALPROJ_API_TOKEN`, kiểm tra `.env` vẫn còn nguyên.
4. `supervisor-check.sh grant-script <tmpdir> --ttl <ttl ngắn, ví dụ 1h> TRIALPROJ_API_TOKEN`.
   Người vận hành chạy `grant-secrets.sh`.
5. Preflight `--secrets` → PASS.
6. Trong repo chính, chạy
   `API_TOKEN=${secret:TRIALPROJ_API_TOKEN} sh test.sh` → `1/1 passed`. Tạo
   `git worktree add`, rồi chạy cùng lệnh trong worktree → `1/1 passed` mà không phải duyệt
   lại.
7. `ak secrets audit --json`: có 2 lượt release cho `TRIALPROJ_API_TOKEN`. Ghi vào báo cáo
   số lượt và tên trường, không ghi giá trị.
8. Chạy `secret-scan.sh` trên báo cáo trial và transcript của các lệnh: không có hit.
9. Dọn dẹp: `ak secrets revoke TRIALPROJ_API_TOKEN`, `ak secrets delete TRIALPROJ_API_TOKEN`,
   xoá worktree và repo tạm. Kiểm tra `ak secrets list --json` và `ak secrets grants --json`
   không còn ref thử.

## Verification
- Báo cáo trial có PASS cho các bước 2 (FAIL đúng như dự kiến), 5, 6 (cả hai nơi) và 7.
- `ak secrets list --json | python3 -c '...'` không còn `TRIALPROJ_*`.
- `git -C /Users/onedayin20902/personal/head-chief status` chỉ có các file mà plan dự kiến sửa.

## Stop condition
Nếu bước 6 trong worktree đòi duyệt lại, dừng lại và hỏi người vận hành. Khi đó grant
`--repo` không đủ cho quyết định "duyệt một lần".
