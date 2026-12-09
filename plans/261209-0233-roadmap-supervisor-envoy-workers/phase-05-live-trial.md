---
phase: 5
title: "Chạy thử thật"
status: deferred
priority: P1
effort: 2.5h
dependencies: [1, 2, 3, 4]
---

# Phase 5: chạy thử thật

## Mục tiêu

Chứng minh trên Herdr thật rằng một giám sát viên mở, giao việc, nhận báo cáo, nghiệm thu
và dừng một phiên envoy mà không cần SendMessage.

## Việc của người vận hành trước khi phase bắt đầu

Phase bị chặn cho tới khi cả hai việc xong cho ít nhất một loại envoy:

1. **Đăng nhập CLI trong một pane Herdr.** Lần thử ngày 2026-12-09: codex 0.172.0 hiện
   "Finish signing in via your browser", grok 1.0.106 hiện "Approve in your browser", dù
   `codex login status` thoát 0.
2. **Cài skill `ak-*` cho loại đó.** Hôm nay `~/.codex/skills`, `~/.grok/skills`,
   `~/.omp/skills` và `~/.gemini/antigravity/skills` không có `ak-*`.

## File được tạo và sửa

- Tạo: `plans/261209-0233-roadmap-supervisor-envoy-workers/reports/live-trial.md`
- Sửa (chỉ khi chạy thử lộ lỗi): file của phase 1 đến 3, kèm test tương ứng
- Sửa (chỉ khi có lỗi phán đoán): `docs/roadmap-supervisor-lessons.md`

## Các bước

1. Ghi lại `herdr pane list` làm mốc. Tạo một repo git tạm trong scratchpad, có một file
   sai nhỏ, một script test đỏ và một commit; cài link `.claude/skills` cho
   `roadmap-supervisor`, `managed-session`, `envoy-peer` và các skill vai.
2. Chạy từng lệnh bằng tay trước, chưa qua giám sát viên:
   - `supervisor-check.sh preflight <repo>` in `Envoy kinds:` có loại đã đăng nhập;
   - `envoy-session.sh start trial-cook --kind <kind>`: mã 0, có `run=` và `pane=`, pane
     mang nhãn `trial-cook`;
   - viết một brief cook theo khối "Phiên envoy" của `brief-template.md`;
   - `send`, rồi `wait` với `run_in_background`; ghi thời điểm lệnh thoát và việc phiên này
     có được đánh thức không;
   - `result.md` có dòng `Status:` hợp lệ; envoy đã tạo branch, worktree và commit như brief;
   - `send` một yêu cầu sửa nhỏ, `wait` lại, `result.md` được ghi đè;
   - `stop`: pane đóng, danh sách pane bằng mốc.
3. Kiểm tra ba điểm chưa được chứng minh ở đâu khác:
   - envoy có kích hoạt skill `ak-cook` từ câu "Use your ak-cook skill" không (đọc
     `result.md`, không đọc transcript);
   - envoy gọi được `heavy-run.sh` cho lệnh test của brief;
   - một `wait` dài hơn 9,5 phút không đánh thức phiên giữa chừng (cho envoy một việc có
     `sleep 600` trong repo tạm).
4. Chạy một lần giám sát thật ngắn trên repo tạm: một plan hai phase, Config có
   `cheaper=<kind>:<model>`, phase 1 là việc cơ học để rơi vào tier `cheaper`. Để giám sát
   viên tự chạy Start, mở envoy, `accept`, `confirm`, mở `-review` Claude, rồi Finish.
5. Thử một đường lỗi: đóng pane envoy bằng tay giữa lượt. `wait` phải thoát 10 và giám sát
   viên phải đi vào "Gone, or cannot continue".
6. Sau Finish: `pgrep -f "envoy-session.sh wait"` rỗng, danh sách pane bằng mốc, không còn
   tiến trình của CLI envoy do lần thử này mở.
7. Viết `reports/live-trial.md`: mỗi tiêu chí một dòng với lệnh đã chạy và kết quả thật,
   những gì không chứng minh được và vì sao. Đọc `<dir>/skill-feedback.md` của lần giám sát
   ở bước 4.
8. Với mỗi lỗi tìm thấy: sửa ở lớp thấp nhất có thể theo `docs/roadmap-supervisor-lessons.md`,
   thêm test hoặc kịch bản, và thêm một dòng vào sổ bài học với `Proof` hợp lệ.
9. Cập nhật trạng thái các phase trong `plan.md`, rồi xoá repo tạm.

## Kiểm tra

- Tiêu chí 9 của `plan.md` có bằng chứng trong `reports/live-trial.md`.
- Mọi script test trong `skills/roadmap-supervisor/scripts/tests/` qua sau các sửa đổi của bước 8.
- `herdr pane list` sau cùng bằng mốc ở bước 1.

## Rủi ro và quay lui

- Envoy chạy không sandbox và không hỏi quyền. Giảm thiểu: chỉ chạy trong repo tạm, brief
  cấm ghi ngoài repo, không có remote.
- Nếu không loại envoy nào hoàn thành được việc (model không gọi được, không có `ak-*`),
  ghi rõ trong báo cáo, để phase ở trạng thái blocked, và không đưa phase 3 vào `main`:
  văn bản skill mô tả một đường chưa chạy được sẽ gây hại cho giám sát viên đang dùng.
