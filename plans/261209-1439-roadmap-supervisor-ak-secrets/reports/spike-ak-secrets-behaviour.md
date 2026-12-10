# Spike: hành vi ak secrets

Chạy ngày 2026-12-09 với ref giả `SPIKE_TOKEN` trên một repo git tạm có một worktree. Báo
cáo chỉ ghi tên ref, mã thoát và tên trường; không có giá trị.

## Trả lời bốn câu của phase 1

1. **Định dạng `--ttl`.** Người vận hành chạy `--ttl 168h` và `--ttl 7d`; cả hai exit 0.
   `ak secrets grants --json` cho thấy `expiresAt` cách `createdAt` đúng 7 ngày. Help của
   `grant` ghi ví dụ `12h, 30d, 2w`. `grant-script` nhận `<số><h|d|w>`.
2. **Purpose.** Hook không truyền `--purpose`; dòng audit có `purpose: ''`. Grant không có
   `--purpose` khớp. `grant-script` không thêm `--purpose`.
3. **Grant `--repo` và worktree.** Grant ghi vào slot `repo:<git dir>`, và repo chính được
   release (exit 0). Worktree thì **bị từ chối** (exit 8), vì `ak` chọn project slot theo
   file `.agentkit/ownership.json`. File này không được track trong cả 22 AK project của
   máy (phần lớn gitignore `.agentkit`), nên worktree rơi vào slot `default`. Khi chép
   `.agentkit/ownership.json` vào worktree, cùng grant đó khớp, và audit ghi dòng `allow`
   dưới đường dẫn của chính worktree. Người vận hành chọn cách **chép marker** vào mỗi
   worktree, và preflight `--secrets` FAIL khi thiếu marker.
4. **Câu chữ khi bị từ chối.**
   - Chưa có grant: `ak secrets resolve` exit 8 (`approval_pending`). Hook trả cho model
     `SECRETS BLOCK: "<REF>" needs approval that nobody has given yet ...`, và yêu cầu nằm
     trong inbox của `ak secrets approve`.
   - Ref không tồn tại: cũng exit 8, không phải 3. Vì vậy preflight phải kiểm tra ref có
     trong `ak secrets list --json`; lần chạy thật không nói ref bị thiếu.
   - Binary `claude` khác bản ghim (Claude Code đã cập nhật): `resolve` exit 6, và hook trả
     `SECRETS BLOCK: "<REF>" is refused for this agent: ... could not be identified as a
     trusted adapter ...`. `ak secrets trust claude` ghi lại caller bị từ chối. Đây là dấu
     hiệu monitoring-loop dùng, cùng với preflight báo `claude pin: stale`.

## Các phát hiện khác

- Hook resolve với `cwd` của **session Claude** (`payload.cwd`), không phải thư mục mà lệnh
  chạy. Slot đi theo nơi session đang đứng. Worker được mở trong thư mục project, rồi tự
  `cd` vào worktree, nên hook của checkout chính vẫn chạy; chỉ còn thiếu marker.
- `ak secrets grant` từ chối chạy khi có agent ở trên cây process (exit 6), kể cả lệnh `!`
  trong session. Người vận hành phải chạy grant ở terminal riêng.
- `ak secrets revoke <REF> --agent claude --repo` chạy được từ session agent; nó xoá grant
  slot repo.
- Hình dạng JSON (chỉ tên trường):
  - `trust claude --json`: `data.{adapter, pinned, path, fingerprint, versionHint, pinnedAt, binaries[{path, fingerprint, versionHint, pinnedAt}]}`;
  - `list --json`: `data[{ref, creator, createdAt, profile, hint, needsRotation}]`;
  - `grants --json`: `data[{ref, project, purpose, agentLabel, state, createdAt, expiresAt, createdBy, fingerprint}]`;
  - `audit --json`: `data.{grants, entries[{id, at, ref, project, short, agentLabel, purpose, decision, source, sessionId, errorCode, context}], hasMore, nextCursor, limit}`.

## Dọn dẹp

`SPIKE_TOKEN` đã bị revoke và xoá; repo tạm, worktree và mục registry tạm đã bị xoá.
`ak secrets list --json` trả `[]`, và `ak secrets grants --json` có 0 grant. Yêu cầu đang
chờ trong inbox `approve` cho `SPIKE_TOKEN`/`SPIKE_NOPE` vẫn còn; người vận hành có thể từ
chối chúng bằng `ak secrets approve`.
