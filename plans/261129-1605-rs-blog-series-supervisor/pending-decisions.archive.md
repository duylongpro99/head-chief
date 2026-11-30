# Answered decisions

## D1 · Start · ANSWERED · 2026-11-29 16:10
Câu hỏi: Dùng model nào cho từng mức worker (mạnh nhất / mặc định / rẻ hơn)?
- A (đề xuất): mạnh nhất=fable, mặc định=opus, rẻ hơn=sonnet — viết 9 bài cần giọng văn và độ chính xác số liệu, nên phase 1–3 chạy opus; phase 4 (kiểm tra PR) có thể xuống sonnet
- B: tất cả opus — đơn giản, chi phí cao hơn B một chút ở phase 4
- C: mạnh nhất=opus, mặc định=sonnet, rẻ hơn=haiku — rẻ nhất, rủi ro bài viết kém hơn và bịa số
Chặn: mọi session worker (rs-blog-p01-cook trở đi)
Seen: [x]
Answer: 2026-11-29 16:12 (file) A

## D2 · Start · ANSWERED · 2026-11-29 16:10
Câu hỏi: Tối đa bao nhiêu session worker chạy song song?
- A (đề xuất): 3 — plan này 4 phase nối tiếp nhau (p2 cần source pack của p1, p3 cần series của p2), nên thực tế chỉ chạy 1 lúc; 3 chỉ là trần
- B: 1 — chặt nhất, kết quả như A với plan này
Chặn: mọi session worker
Seen: [x]
Answer: 2026-11-29 16:12 (file) A

## D3 · Start · ANSWERED · 2026-11-29 16:10
Câu hỏi: Thư mục plan blog-series và journal của nó đang untracked; supervisor chỉ chấp nhận phase khi có commit trên main. Cho phép commit chúng lên main, và bước sau khi xong là gì?
- A (đề xuất): worker p01 commit plan + journal (không commit .mcp.json) cùng source pack lên main như một thay đổi docs; mỗi phase commit drafts/ và trạng thái phase lên main; post-merge: không có (không đụng code skill, không push) — bạn tự push khi muốn
- B: như A, và sau khi xong supervisor chạy `git push origin main`
- C: không commit gì vào repo; chỉ mở PR trên cris_blog — supervisor sẽ kiểm tra bằng file nháp + PR URL thay vì commit (bỏ cổng accept/confirm)
Chặn: rs-blog-p01-cook
Seen: [x]
Answer: 2026-11-29 16:12 (file) A

## D4 · p03 · ANSWERED · 2026-11-29 16:39
Câu hỏi: cris_blog từ chối bài 2–9 vì series roadmap-supervisor chưa có trên main ("series chưa có trên main. Tạo nó cùng bài bằng newSeries, hoặc dùng upsert_series trước"). Bài 2–9 đã viết xong, qua self-check và privacy grep. Làm thế nào?
- A (đề xuất): bạn merge cris_blog PR #16 (bài 1 + series, CI xanh, có preview) khi đã đọc preview; trả lời "D4: merged" — supervisor mở session mới chạy create_post cho bài 2–9 từ bản nháp đã commit (khoảng 10–15 phút)
- B: supervisor merge PR #16 thay bạn (gh pr merge) rồi chạy tiếp bài 2–9 — nhanh hơn, nhưng bài 1 lên blog thật mà bạn chưa duyệt
- C: dừng ở đây; bài 2–9 giữ ở bản nháp trong repo, bạn tự mở PR sau
Chặn: p03 (8 PR bài 2–9), p04
Seen: [x]
Answer: 2026-11-29 16:40 (file) A D4: merged
