---
phase: 2
title: "Preflight và resume biết envoy"
status: completed
priority: P1
effort: 2.5h
dependencies: [1]
---

# Phase 2: preflight và resume biết envoy

## Mục tiêu

`supervisor-check.sh` báo lúc Start loại envoy nào dùng được, và báo ở mỗi lần thức dậy
phiên envoy nào đang chạy mà không có lệnh chờ.

## Bối cảnh

Worker Claude tự đánh thức giám sát viên bằng SendMessage. Envoy thì không: tín hiệu duy
nhất là lệnh `envoy-session.sh wait` chạy nền. Sau một lần compaction, khởi động lại máy
hoặc phiên giám sát bị đóng, lệnh đó mất và không ai biết envoy đã xong. Đây là luật không
thể chỉ viết ở một bước (lớp 4); `resume` phải in nó ra (lớp 2).

## File được sửa

- `skills/roadmap-supervisor/scripts/supervisor-check.sh` (`cmd_preflight`, `cmd_resume`, phần chú thích đầu file)
- `skills/roadmap-supervisor/scripts/tests/test-supervisor-check.sh`

## Các bước

1. `cmd_preflight`: thêm `envoy-session.sh` vào danh sách "Script paths" (nó nằm trong
   skill này nên luôn phải chạy được; không chạy được là `FAIL` như các script khác).
2. `cmd_preflight`: gọi `envoy-session.sh kinds`. Thành công: in
   `Envoy kinds: <các loại selectable, cách nhau bằng dấu cách>`. Thất bại vì thiếu
   `envoy-peer` hoặc không có loại nào: in
   `Envoy kinds: none (every worker tier must be a Claude model)`. Cả hai trường hợp đều
   không làm preflight `FAIL`.
3. `cmd_resume`: với mỗi dòng `sessions.md` đang `running` có chứa một đường dẫn
   `.envoy/runs/`, lấy đường dẫn đó làm thư mục run. Nếu
   `pgrep -f "envoy-session.sh wait <run>"` rỗng, thêm một dòng "DO now":
   `Start <envoy-session.sh> wait <run> with run_in_background: session <name> is an envoy and has no waiter.`
   Phần kiểm tra pane còn tồn tại đã có sẵn và áp dụng cho dòng envoy mà không cần sửa.
4. Cập nhật phần chú thích đầu file cho `preflight` và `resume`.
5. Test, thêm vào các nhóm hiện có:
   - "preflight prints the envoy kinds" với `ENVOY_PEER_DIR` trỏ tới bản giả;
   - "preflight does not fail without envoy-peer";
   - "resume asks for a waiter when an envoy row has none";
   - "resume asks for no waiter on a Claude row".

## Kiểm tra

- `bash skills/roadmap-supervisor/scripts/tests/test-supervisor-check.sh` qua, gồm bốn ca mới.
- `shellcheck -S warning skills/roadmap-supervisor/scripts/supervisor-check.sh` sạch.
- Chạy `preflight` thật trong repo này: có dòng `Envoy kinds:` với các loại `probe.sh list` trả.

## Rủi ro và quay lui

- `probe.sh list` cần `HERDR_PANE_ID` của một pane có agent. Preflight vốn đã yêu cầu
  `HERDR_ENV=1`; nếu `kinds` vẫn lỗi thì rơi vào nhánh `none`, không chặn Start.
- `resume` không được sửa gì ngoài in; quay lui là bỏ hai khối mới.
