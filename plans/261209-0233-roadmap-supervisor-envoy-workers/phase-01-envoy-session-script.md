---
phase: 1
title: "Script envoy-session.sh"
status: completed
priority: P1
effort: 4h
dependencies: []
---

# Phase 1: script `envoy-session.sh`

## Mục tiêu

Một script gói năm thao tác trên phiên envoy, để giám sát viên chạy một lệnh cho mỗi thao
tác và không phải nhớ trình tự script của `envoy-peer`.

## Bối cảnh

Theo sổ bài học, lớp 1 ("đổi lệnh để lỗi không thể xảy ra") đứng trước lớp 4 ("viết ở
bước"). Ba lỗi dễ gặp nếu gọi thẳng script `envoy-peer`, và script này loại cả ba:

- `prompt-wait.sh` thoát mã 3 sau tối đa 9,5 phút. Chạy nền trực tiếp thì giám sát viên bị
  đánh thức mỗi 9,5 phút mà không có gì mới. `wait` tự lặp qua mã 3.
- Gửi khi agent đang `working` thì dòng chữ chen vào lượt đang chạy. `prompt-wait.sh` đã
  từ chối (mã 8); `send` giữ nguyên hành vi đó.
- Pane có nhãn `envoy <kind> <slug>` thay vì tên phiên. `start` đổi nhãn thành `<name>`,
  để pane, dòng `sessions.md` và brief cùng một tên.

## File được tạo

- `skills/roadmap-supervisor/scripts/envoy-session.sh`
- `skills/roadmap-supervisor/scripts/tests/test-envoy-session.sh`

Không sửa file nào trong `skills/envoy-peer/`.

## Các bước

1. Tìm thư mục `envoy-peer` theo thứ tự: `$ENVOY_PEER_DIR`, thư mục `envoy-peer` nằm cạnh
   thư mục thật của skill này (`pwd -P`, đúng cho bản link từ checkout), rồi
   `<thư mục hiện tại>/.claude/skills/envoy-peer`, `~/.claude/skills/envoy-peer`,
   `~/.agents/skills/envoy-peer`. Không thấy: in một dòng lỗi và thoát 1.
2. `kinds`: gọi `probe.sh list` và in nguyên kết quả.
3. `start <name> --kind K [--model M] [--timeout-min N]`:
   - `new-run.sh <name> --kind K --placement tab --max-rounds 1 --timeout-min <N, mặc định
     480> --cwd "$PWD" [--model M]`; in `run=<thư mục run>` ngay khi có, trước mọi bước có
     thể lỗi, để giám sát viên ghi được vào `sessions.md`.
   - `start.sh --run <run> --role envoy`; mã 4, 10, 11 được trả nguyên.
   - `herdr pane rename <pane> <name>`; lỗi đổi nhãn chỉ là cảnh báo.
   - Prompt thử: `prompt-wait.sh --run <run> --role envoy --no-read --expect <run>/smoke.txt
     --match '^READY$' --text "Write the single word READY to <run>/smoke.txt and reply only
     with that path."`. Mã khác 0 được trả nguyên.
   - Thành công: in `pane=<pane ID>`.
   - `start --run <run>` chạy lại từ bước `start.sh` cho một run đã có (sau khi người vận
     hành đăng nhập xong); `start.sh` vốn an toàn khi chạy lại.
4. `send <run> "<dòng>"`: từ chối dòng có xuống dòng. Gọi `prompt-wait.sh --run <run> --role
   envoy --text "<dòng>" --wait-ms 15000 --expect <run>/result.md --match '^Status:
   (DONE|DONE_WITH_CONCERNS|BLOCKED|NEEDS_CONTEXT)$'`. Mã 3 (agent đang làm) được đổi thành
   mã 0 kèm dòng `sent: working`. Mã 0 thật (lượt xong trong 15 giây) in dòng `Status:`.
   Các mã khác được trả nguyên.
5. `wait <run>`: lặp `prompt-wait.sh --run <run> --role envoy --expect <run>/result.md
   --match <mẫu Status ở bước 4>` cho tới khi mã thoát khác 3, rồi trả mã đó và dòng in của
   lần gọi cuối. Không có `--text`.
6. `stop <run>`: `cleanup.sh --run <run>`; trả nguyên mã thoát và dòng in (gồm các tiến
   trình còn sống mà nó báo).
7. Không có đối số: in cách dùng lấy từ phần chú thích đầu file, như `supervisor-check.sh`.
8. Test, theo cách `test-supervisor-check.sh` giả lập công cụ bằng thư mục `bin` trên
   `PATH`: một thư mục `envoy-peer` giả qua `ENVOY_PEER_DIR`, mỗi script giả ghi đối số vào
   một file và thoát theo kịch bản. Các ca:
   - `start` gọi `new-run.sh` với `--placement tab` và `--cwd` là thư mục hiện tại;
   - `start` in `run=` trước khi `start.sh` lỗi mã 4;
   - `start` trả mã 6 của prompt thử;
   - `send` đổi mã 3 thành 0 và từ chối dòng có xuống dòng;
   - `wait` gọi lại sau mã 3 và dừng ở mã 0, 4, 7, 10;
   - `wait` không bao giờ truyền `--text`;
   - `stop` trả mã của `cleanup.sh`;
   - thiếu `envoy-peer` thì thoát 1 với một dòng lỗi.

## Kiểm tra

- `bash skills/roadmap-supervisor/scripts/tests/test-envoy-session.sh` qua mọi ca.
- `shellcheck -S warning skills/roadmap-supervisor/scripts/envoy-session.sh` sạch.
- `bash -n` qua với bash 3.2 (`/bin/bash` của macOS).
- `git status --short skills/envoy-peer skills/managed-session` rỗng.

## Rủi ro và quay lui

Phase chỉ thêm hai file mới; quay lui là xoá chúng. Rủi ro duy nhất là hợp đồng mã thoát
của `prompt-wait.sh` đổi về sau; test giả lập không bắt được điều đó, phase 5 bắt.
