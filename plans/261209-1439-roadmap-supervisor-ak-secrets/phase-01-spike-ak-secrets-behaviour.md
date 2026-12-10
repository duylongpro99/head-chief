---
phase: 1
title: "Spike: xác nhận hành vi ak secrets"
status: completed
priority: P1
effort: "1h"
dependencies: []
---

# Phase 1: Spike — xác nhận hành vi ak secrets

## Goal
Xác nhận bằng chạy thật các hành vi của `ak secrets` mà phase 2–3 dựa vào, trước khi viết
dòng code nào.

## Context
- Hook: `.claude/hooks/secrets-inject.cjs`, được nối cho `Bash|WebFetch` trong
  `.claude/settings.json`. Theo grep, hook không truyền `--purpose`, và chạy resolve với
  `cwd` của lệnh.
- `ak secrets trust claude --json` hiện trả `"pinned": false`. Người vận hành phải chạy
  `ak secrets trust claude --refresh` trước bước 2.
- Theo `ak secrets grant --help`, hai git worktree là hai project khác nhau; `--repo` gộp
  chúng lại.

## Files to Create / Modify
- Create: `plans/261209-1439-roadmap-supervisor-ak-secrets/reports/spike-ak-secrets-behaviour.md`
  (chỉ tên ref, mã thoát và các trường JSON; không bao giờ ghi giá trị)

## Tasks & Steps
1. Tạo repo git tạm bằng `mktemp -d`, có một commit, và một worktree của nó.
2. Người vận hành (operator action): `ak secrets trust claude --refresh`, rồi
   `ak secrets set SPIKE_TOKEN` với một giá trị giả, ví dụ `spike-not-a-secret`.
3. Ghi lại hình dạng JSON của `ak secrets trust claude --json`, `ak secrets list --json`,
   `ak secrets grants --json` và `ak secrets audit --json` (chỉ tên trường).
4. Thử `--ttl 7d` và `--ttl 168h` với `ak secrets grant SPIKE_TOKEN --agent claude --repo`.
   Ghi lại định dạng nào được nhận; người vận hành chạy, vì đây là lệnh grant.
5. Trong repo chính và trong worktree, chạy lệnh Bash
   `test "${secret:SPIKE_TOKEN}" = spike-not-a-secret && echo match`. Ghi lại kết quả, và
   xác nhận grant `--repo` không có `--purpose` khớp ở cả hai nơi.
6. Chạy một ref chưa grant (`SPIKE_OTHER`). Ghi lại mã thoát, lý do mà hook trả cho model,
   và việc mục đó xuất hiện trong `ak secrets approve` (không duyệt nó).
7. Đọc nguồn hook, đoạn `resolveExecOptions` và phần mô tả lỗi, để biết lý do mà model thấy
   khi fingerprint không khớp. Đó là dấu hiệu monitoring-loop dùng để nhận ra trường hợp
   "Claude Code đã cập nhật".
8. Dọn dẹp: `ak secrets revoke SPIKE_TOKEN` (tất cả grant), `ak secrets delete SPIKE_TOKEN`,
   xoá repo tạm.

## Verification
- Báo cáo spike trả lời được 4 câu: định dạng `--ttl`; giá trị purpose khớp; grant `--repo`
  dùng được cả ở worktree; câu chữ hoặc mã thoát khi bị từ chối và khi fingerprint lệch.
- `ak secrets list --json` không còn `SPIKE_*`, và `ak secrets grants --json` không còn
  grant nào cho chúng.

## Stop condition
Nếu grant `--repo` không áp dụng cho worktree, hoặc hook không thay được `${secret:}` trong
Bash, dừng lại và hỏi người vận hành. Khi đó quyết định "duyệt một lần lúc Start" không còn
đúng.
