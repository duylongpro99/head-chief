---
phase: 1
title: "Phiên con mở đúng thư mục"
status: done
priority: P1
effort: 2h
dependencies: []
---

# Phase 1: phiên con mở đúng thư mục

## Bối cảnh

Phát hiện 1 và 3. Phiên creels chạy `create-session.sh` từ `creels/`, trong khi skill `ak-*`
nằm ở `reels/.claude/skills`. `create-session.sh` truyền `--cwd "$PWD"` cho herdr
(`skills/managed-session/scripts/create-session.sh:143,164,171`), nên phiên con không thấy
`/ak-cook`. Pane báo `Unknown command: /ak-cook`; lần đọc pane đầu dùng `tail -25` chỉ thấy
dòng trống, nên giám sát viên gửi lại theo bước 4 và pane nhận lệnh lỗi hai lần.

Theo sổ bài học, lớp 1 ("bỏ hẳn lỗi bằng cách đổi lệnh") đứng trước lớp 4 ("viết ở bước").
Vì thế lệnh tạo phiên tự `cd` vào thư mục đã preflight, thay vì chỉ thêm một câu nhắc.

## File được sửa

- `skills/roadmap-supervisor/scripts/supervisor-check.sh` (`cmd_preflight`)
- `skills/roadmap-supervisor/scripts/tests/test-supervisor-check.sh`
- `skills/roadmap-supervisor/SKILL.md` (mục "Sessions are started by `managed-session`", "Briefs and dispatch")
- `skills/roadmap-supervisor/references/start.md` (bước 1, 4, 8)
- `skills/roadmap-supervisor/references/monitoring-and-operator-gate.md` (mục "Dispatch did not start" và bước 4 của wake-up)
- `skills/roadmap-supervisor/references/brief-template.md` (dòng Dispatch, nếu nhắc timeout)
- `docs/roadmap-supervisor-lessons.md`

## Các bước

1. `cmd_preflight`: chuẩn hoá `<project path>` thành đường dẫn tuyệt đối (`cd && pwd -P`) và in
   ngay dưới "Script paths" một dòng `Session directory: <abs>  (run create-session.sh from here)`.
   Nếu thư mục không tồn tại, in `FAIL` như các lỗi khác.
2. Test: thêm một ca vào nhóm preflight hiện có (`test-supervisor-check.sh:264`), gọi preflight
   với đường dẫn tương đối và kiểm tra dòng `Session directory:` mang đường dẫn tuyệt đối.
   Đặt tên test mô tả hành vi, ví dụ "preflight prints the absolute session directory".
3. `start.md` bước 4: giữ thêm `Session directory` cùng bốn script path; bước 8: Config ghi
   `session dir`.
4. `SKILL.md` "Briefs and dispatch": đổi lệnh tạo phiên thành
   `(cd <session dir> && <create-session.sh> --p-name <name> --s-name <name> --model <model>)`,
   kèm một mệnh đề lý do: phiên con lấy thư mục hiện tại và chỉ thấy skill cài ở đó. Sửa câu
   tương ứng ở mục "Sessions are started by `managed-session`".
5. "Dispatch did not start", bước 3: thêm nhánh trước khi xét gửi lại:
   "Nếu pane hiện `Unknown command: /<skill>`: không gửi lại. Dừng phiên bằng `stop-session.sh`,
   kiểm tra `session dir` trong Config, mở lại phiên từ đó và dispatch một lần."
6. Đổi lệnh đọc pane ở mục đó (và bước 4 của "On each wake-up") thành dạng bỏ dòng trống:
   `herdr pane read <pane> --source recent-unwrapped | grep -v '^[[:space:]]*$' | tail -n 25`.
7. Ghi một câu ở mục "Dispatch did not start": herdr báo `agent_prompt_stalled` sau 5 giây cố
   định khi agent chưa sang `working` hoặc `blocked`; `--timeout` chỉ là trần phía trên. Không đổi
   lệnh dispatch (test "the dispatch line waits for the working state" vẫn phải qua).
8. Sổ bài học: thêm dòng L5 (phiên mở sai thư mục, lệnh `/ak-cook` không tồn tại, gửi lại hai
   lần), lớp 1 và 4, proof `test:preflight prints the absolute session directory` và
   `eval:dispatch-unknown-command` (phase 4 tạo kịch bản; nếu phase 4 chưa xong thì chỉ ghi proof test,
   phase 4 bổ sung).

## Kiểm tra

```bash
cd <worktree>/skills/roadmap-supervisor
bash scripts/tests/test-supervisor-check.sh
bash scripts/tests/test-skill-limits.sh
shellcheck -S warning scripts/*.sh
```

Tất cả qua; số test của `test-supervisor-check.sh` tăng ít nhất 1 (33 → 34+).

## Rủi ro và hoàn tác

- `create-session.sh` được gọi trong subshell `( … )` nên `cd` không đổi thư mục của giám sát viên.
- Hoàn tác: revert commit của phase; không có trạng thái lưu nào phụ thuộc dòng mới.
