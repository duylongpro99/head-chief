---
title: Cook roadmap-supervisor dùng ak secrets
date: 2026-12-09
summary: "Thực hiện 4 phase: spike, preflight --secrets cùng grant-script và secrets-marker, text của skill, trial trên repo tạm; spike và trial lộ ra hai điều mà plan chưa biết"
---

# Cook roadmap-supervisor dùng ak secrets

## What happened
Spike với ref giả cho thấy grant `--repo` chạy trong checkout chính, nhưng bị từ chối trong
một worktree anh em. Lý do: ak chọn project slot theo `.agentkit/ownership.json`, file mà
không AK project nào trên máy track. Người vận hành chọn chép marker vào worktree, nên có
thêm subcommand `secrets-marker`, và preflight `--secrets` FAIL khi thiếu marker.

Trial với `claude -p` thật cho thấy một điều thứ hai. Hook trả "ask" sau khi thay giá trị,
nên mỗi lệnh có secret đều dừng ở prompt quyền, kể cả với `--dangerously-skip-permissions`,
trừ khi người vận hành đặt `AGENTKIT_SECRETS_INJECT_AUTO_ALLOW=1` trong môi trường của mình.
Preflight giờ in `auto-allow`, và Start để người vận hành chọn.

Review độc lập tìm ra hai lỗ rò trong text của skill:
- `cut -d=` trên `.env` in ra phần thân base64 hoặc PEM;
- một tham chiếu nằm trong test command sẽ bị thay giá trị, rồi lưu vào conf và lock của
  heavy-run.

Cả hai đã được sửa, cùng 5 vấn đề mức trung bình (thứ tự các bước Start,
`Secrets check: TBD`, exclude `.agentkit/`, sinh lại grant-script...).

Lệnh Bash của chính phiên cook này đã bị hook chặn một lần, vì nó chứa cú pháp tham chiếu ở
dạng chữ. Đó đúng là rủi ro mà skill đang cảnh báo. Lần chặn đó chỉ tạo một yêu cầu duyệt
cho tên giả `X_A`.

## Decision
- Đổi `.agentkit/ownership.json` thành marker cho worktree, và thêm `info/exclude` cục bộ.
- Auto-allow là lựa chọn của người vận hành; skill không bao giờ tự đặt biến này.
- Test command không bao giờ chứa tham chiếu; secret đi qua `Test env`, đặt trước wrapper.

## Next steps
Commit trên `feat/roadmap-supervisor-ak-secrets`. Merge trước hoặc sau plan envoy, và chạy
lại `scripts/tests` sau khi giải xung đột ở `supervisor-check.sh`, `brief-template.md` và
`SKILL.md`. Người vận hành có thể từ chối các yêu cầu đang chờ trong `ak secrets approve`
(`SPIKE_*`, `X_A`).

> Historical work record — not durable authority. Prefer docs/specs/ADRs for current decisions.
