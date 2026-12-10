---
title: "roadmap-supervisor: quản lý API key và mật khẩu bằng ak secrets"
description: "Giám sát viên và worker Claude chỉ dùng secret qua ${secret:REF} của ak secrets; người vận hành grant một lần lúc Start, preflight chặn khi thiếu hook, pin hoặc ref."
status: completed
priority: P2
effort: 8h
branch: feat/roadmap-supervisor-ak-secrets
tags: [skill, shell, secrets, security, agentkit]
blockedBy: []
blocks: []
created: 2026-12-09
---

# roadmap-supervisor: quản lý API key và mật khẩu bằng ak secrets

## Tổng quan

Hiện giám sát viên và worker đọc secret bằng tay. Họ lấy giá trị từ Keychain bằng
`security find-generic-password` vào một biến tạm, hoặc dùng `.env` rải trong từng project
và worktree. Plan này chuyển skill `roadmap-supervisor` sang `ak secrets` làm nguồn duy nhất:

- model chỉ viết `${secret:REF}` trong lệnh Bash, và hook `secrets-inject.cjs` thay giá trị
  trong bộ nhớ;
- người vận hành tự chạy một script grant lúc Start, dùng `--repo` và `--ttl`;
- `ak secrets audit` ghi lại mọi lượt dùng.

Plan chỉ sửa skill trong repo head-chief. Không sửa `ak`, và không sửa project đích.
Lời khuyên dẫn tới plan này được chốt trong phiên `/ak:advise` ngày 2026-12-09.

## Quyết định đã chốt với người vận hành

| Ngày | Quyết định | Ảnh hưởng |
|---|---|---|
| 2026-12-09 | Mục tiêu gồm cả ba: worker không kẹt vì thiếu key, model không thấy giá trị, bỏ `.env` rải rác | Toàn plan |
| 2026-12-09 | Duyệt một lần lúc Start: grant `--repo --ttl <độ dài roadmap>`, người vận hành tự chạy | Phase 2, 3 |
| 2026-12-09 | Worker dùng `${secret:REF}` trong lệnh Bash; không dùng `ak secrets run`, không sinh `.env` tạm | Phase 3 |
| 2026-12-09 | Với `.env` có sẵn: khuyên một lần và hỏi người vận hành có thay bằng vault không | Phase 3 |
| 2026-12-09 | Tên ref có tiền tố project (`CREELS_DATABASE_URL`); giám sát viên dùng cùng cơ chế | Phase 2, 3 |
| 2026-12-09 | Preflight chỉ FAIL khi gọi với `--secrets '<REF>...'`; không có cờ này thì chỉ in `Secrets:` và WARN | Phase 2 |
| 2026-12-09 | Worker envoy (codex, grok, agy, omp) hoàn toàn ngoài phạm vi | Toàn plan |
| 2026-12-09 | Làm song song với plan `261209-0233-roadmap-supervisor-envoy-workers`, mỗi plan một worktree; plan merge sau tự giải xung đột | Ràng buộc |
| 2026-12-09 | Chạy thử trên một repo git tạm, không đụng project thật | Phase 4 |
| 2026-12-09 | Spike: worktree không có `.agentkit/ownership.json` rơi vào slot `default`, nên grant `--repo` không phủ nó. Chọn chép marker vào worktree: subcommand `secrets-marker`, preflight `--secrets` FAIL khi thiếu marker | Phase 2, 3 |
| 2026-12-09 | Trial: hook hỏi quyền trước mỗi lệnh có secret, trừ khi `AGENTKIT_SECRETS_INJECT_AUTO_ALLOW=1`, kể cả với `--dangerously-skip-permissions`. Preflight in `auto-allow`, WARN khi có `--secrets`; người vận hành tự chọn bật biến hay trả lời prompt | Phase 2, 3 |

## Thiết kế

```mermaid
flowchart TD
  P[preflight: dòng Secrets, WARN] --> S6[Start bước 6: tìm key project cần]
  S6 --> E{có .env?}
  E -->|có| A[mục ledger: khuyên một lần, hỏi thay .env] -->|đồng ý| I[import-env --dry-run rồi import, đổi tên theo tiền tố]
  E -->|không| G
  A -->|không| G
  I --> G[grant-script sinh grant-secrets.sh, chỉ chứa tên ref]
  G --> O[operator action: chạy grant-secrets.sh]
  O --> P2[preflight --secrets: FAIL nếu thiếu hook, pin hoặc ref]
  P2 --> W[worker: VAR=$&#123;secret:REF&#125; heavy-run.sh -c ...]
  W -->|bị từ chối sau khi Claude Code cập nhật| U[một mục operator-gate: trust --refresh rồi chạy lại grant-secrets.sh]
```

| Thành phần | Thay đổi |
|---|---|
| `scripts/supervisor-check.sh` | `preflight` in dòng `Secrets:` (hook, pin `claude`); thêm `--secrets '<REF>...'` để FAIL khi thiếu; subcommand mới `grant-script` sinh `<dir>/grant-secrets.sh` |
| `scripts/tests/test-supervisor-check.sh` | Stub `ak` trên PATH; test cho dòng `Secrets:`, `--secrets` và `grant-script` |
| `references/start.md` | Bước mới sau bước 6: tìm key, khuyên chuyển `.env`, grant script, chạy lại preflight với `--secrets` |
| `references/operator-gate.md` | Viết lại mục Secrets theo `ak secrets`; bỏ hướng dẫn đọc Keychain bằng `security` |
| `references/brief-template.md` | Thay quy tắc secret bằng `${secret:REF}` |
| `references/monitoring-loop.md` | Lệnh bị từ chối vì grant sau khi Claude Code cập nhật thì gộp thành một mục operator-gate |
| `SKILL.md` | Một câu trỏ về mục Secrets mới; giữ dưới 17000 byte |

## Các phase

| # | Phase | Trạng thái | Phụ thuộc | Công sức |
|---|---|---|---|---|
| 1 | [Spike: xác nhận hành vi ak secrets](phase-01-spike-ak-secrets-behaviour.md) | completed | — | 1h |
| 2 | [Preflight và grant-script](phase-02-preflight-and-grant-script.md) | completed | 1 | 2.5h |
| 3 | [Text của skill](phase-03-skill-text.md) | completed | 1, 2 | 2.5h |
| 4 | [Chạy thử trên repo tạm](phase-04-trial-on-throwaway-repo.md) | completed | 2, 3 | 2h |

## Ràng buộc chính

- **Làm trong worktree** `feat/roadmap-supervisor-ak-secrets` (dùng `/ak:worktree`). Plan
  envoy cũng sửa `supervisor-check.sh` preflight, `brief-template.md` và `SKILL.md`. Plan nào
  merge sau thì tự giải xung đột, và chạy lại toàn bộ `scripts/tests` sau khi giải.
- Chỉ người vận hành chạy `ak secrets grant`, `approve` và `trust`. Script và text của skill
  không bao giờ tự chạy các lệnh này.
- Không có giá trị secret nào trong brief, ledger, `state.md`, báo cáo, commit hay chat.
  `secret-scan.sh` giữ nguyên.
- `SKILL.md` ≤ 17000 byte (`test-skill-limits.sh`); `resume-rules.txt` ≤ 8 quy tắc.

## Tiêu chí hoàn thành

1. `grep -rn "find-generic-password" .claude/skills/roadmap-supervisor` không còn dòng nào
   hướng dẫn đọc giá trị.
2. `supervisor-check.sh preflight <p>` in dòng `Secrets:` và không FAIL vì secret khi không
   có `--secrets`.
3. `supervisor-check.sh preflight <p> --secrets 'X_A X_B'` FAIL, và nêu tên từng lỗi, khi:
   - project đích thiếu `.claude/hooks/secrets-inject.cjs`, hoặc hook chưa được nối trong
     `settings.json` / `settings.local.json`;
   - `claude` chưa được ghim, hoặc bản ghim không khớp binary hiện tại;
   - một ref không có trong `ak secrets list`.
   
   Nó PASS khi cả ba đều ổn.
4. `supervisor-check.sh grant-script <dir> --ttl 7d X_A X_B` ghi `<dir>/grant-secrets.sh`
   gồm một lệnh `ak secrets grant <REF> --agent claude --repo --ttl 7d` cho mỗi ref. Nó từ
   chối tên ref không hợp lệ, và file không chứa giá trị nào.
5. Mọi file trong `scripts/tests/` pass (`for t in .claude/skills/roadmap-supervisor/scripts/tests/test-*.sh; do bash "$t" || exit 1; done`).
6. Chạy thử trên repo tạm: sau khi grant một lần, một lệnh Bash dùng `${secret:REF}` chạy
   được trong cả repo chính lẫn một worktree của nó; `ak secrets audit` có lượt release đó;
   sau thử nghiệm, grant và ref thử đã bị xoá.

## Ngoài phạm vi

- Sửa `ak` hoặc hook `secrets-inject.cjs`.
- Bật sync `vault.agentkit.best`, CI bundle, `ak secrets remote`.
- `ak secrets run` (exec grant), sinh `.env` tạm, tự động xoá `.env`.
- Worker envoy (codex, grok, agy, omp).
- Cài hook vào project thật (creels hoặc project khác).

## Rủi ro

| Rủi ro | Xử lý |
|---|---|
| Hook không truyền `--purpose`, hoặc truyền một giá trị khác rỗng, nên grant không khớp | Phase 1 xác nhận trước; nếu khác, cập nhật `grant-script` theo giá trị thật |
| `--ttl` không nhận `7d` | Phase 1 xác nhận định dạng; `grant-script` kiểm tra `--ttl` theo định dạng đã xác nhận |
| Claude Code tự cập nhật giữa lúc chạy, khiến mọi grant mất hiệu lực | Phase 3: monitoring-loop gộp thành một mục operator-gate (re-pin, chạy lại script) |
| Giá trị nằm trong transcript của harness (theo ghi chú của hook) | Chấp nhận, đã ghi trong lời khuyên; mục Secrets nhắc rotate khi nghi lộ |
| Hook quét **toàn bộ** lệnh Bash, kể cả heredoc. Lệnh nào chứa tham chiếu secret ở dạng chữ, ví dụ khi giám sát viên ghi brief hoặc docs qua `cat <<EOF`, đều bị chặn với `SECRETS BLOCK` (đã gặp khi ghi journal của plan này) | Phase 3: start.md và brief-template ghi rõ brief, docs và báo cáo có nhắc cú pháp này thì phải ghi bằng Write/Edit, không bằng Bash. Test của phase 2 sinh `grant-secrets.sh` bằng script, và script đó không chứa cú pháp này |
| Xung đột merge với plan envoy | Worktree riêng; chạy lại toàn bộ test sau khi giải xung đột |

## Validation Log

### Câu hỏi đã hỏi người vận hành (trước khi viết phase)
- Thứ tự so với plan envoy: song song, mỗi plan một worktree.
- Worker envoy: ngoài phạm vi hoàn toàn.
- Khi nào preflight FAIL: chỉ khi có `--secrets`.
- Chạy thử ở đâu: repo git tạm.

### Verification Results
- Claims checked: 9
- Verified: 9 | Failed: 0 | Unverified: 0
- Tier: Standard
- Đã kiểm: `cmd_preflight` ở dòng 264 của `supervisor-check.sh`; `## Secrets` ở dòng 79 của
  `operator-gate.md`; quy tắc secret ở dòng 65 của `brief-template.md`; dòng 130 của
  `SKILL.md`; `SKILL.md` hiện 15384 byte (giới hạn 17000); `.claude/hooks/lib/ak-prefs-client.cjs`
  tồn tại; `ak secrets trust claude --json` trả `pinned: false`; `grant` nhận một ref mỗi
  lần và có `--repo`, `--ttl`; `ak plan validate` OK.

## Câu hỏi còn mở

- Không còn. Phase 1 sẽ xác nhận chi tiết hành vi của `ak` trước khi viết code.
