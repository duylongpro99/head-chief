---
title: Plan roadmap-supervisor dùng ak secrets
date: 2026-12-09
summary: "Lập plan chuyển roadmap-supervisor sang ak secrets: tham chiếu secret trong Bash, grant --repo một lần lúc Start, preflight --secrets, grant-script"
---

# Plan roadmap-supervisor dùng ak secrets

## What happened
Người vận hành muốn roadmap-supervisor dùng "ak vault" để quản lý API key và mật khẩu của
project. Không có lệnh `ak vault`; lệnh thật là `ak secrets`. Nó lưu giá trị trong Keychain
(hoặc file vault mã hoá bằng age), và có grant theo fingerprint binary, inbox duyệt
(`ak secrets approve`) và ledger audit. Head-chief đã nối hook `secrets-inject.cjs` cho
Bash/WebFetch, nên model có thể viết `${secret:REF}` mà không thấy giá trị.

Các phát hiện khi scout:
- vault đang trống (0 ref);
- `ak secrets trust claude` trả `pinned: false`, nên chưa thể grant cho `claude`;
- creels, project mà supervisor đang chạy, không có hook inject; 18/22 AK project có hook,
  và 10 project có `.env*`;
- grant khoá theo hash của binary `claude`, nên mỗi lần Claude Code tự cập nhật, mọi grant
  mất hiệu lực giữa lúc chạy;
- hai git worktree là hai project slot khác nhau, nên cần grant `--repo`.

Khi ghi journal này bằng một heredoc Bash, hook inject chặn lệnh với "SECRETS BLOCK", vì
text trong heredoc chứa một tham chiếu `${secret:...}` ở dạng chữ. Hook quét toàn bộ lệnh
Bash, không chỉ phần lệnh chạy. Đã thêm rủi ro này vào plan: brief và docs nhắc tới cú
pháp này phải được ghi bằng Write/Edit, không bằng Bash.

## Decision
Plan `plans/261209-1439-roadmap-supervisor-ak-secrets/` gồm 4 phase: spike hành vi `ak`,
preflight `--secrets` cùng subcommand `grant-script`, text của skill, và chạy thử trên repo
tạm.

Người vận hành chốt:
- duyệt một lần lúc Start bằng grant `--repo --ttl`;
- worker dùng `${secret:REF}` trong Bash;
- với `.env` có sẵn, khuyên một lần rồi hỏi;
- preflight chỉ FAIL khi có `--secrets`;
- worker envoy ngoài phạm vi;
- làm song song với plan envoy, mỗi plan một worktree;
- chạy thử trên repo tạm.

## Next steps
Người vận hành chạy `ak secrets trust claude --refresh`, rồi chạy `/ak:cook` với `plan.md`
trong worktree `feat/roadmap-supervisor-ak-secrets`. Phase 1 phải xác nhận định dạng
`--ttl` và purpose trước khi viết code.

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
