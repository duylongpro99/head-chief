# Báo cáo: series roadmap-supervisor và phần 1

Phiên: rs-blog-p02-cook. Ngày 2026-11-29.

## Kết quả

- PR cris_blog #16 đang mở trên nhánh `agent/post/rs-01-vi-sao-can-giam-sat-vien`. PR thêm hai file: `src/content/series/roadmap-supervisor.md` và `src/content/posts/rs-01-vi-sao-can-giam-sat-vien.mdx`. Chưa merge, và phiên này không merge.
- CI của PR: verify, build, deploy, notify đều SUCCESS (cleanup SKIPPED). Có comment link preview cho commit `3b5e150`.
- Commit trên main: `a3b2eb8` (docs), chưa push. `git show --stat HEAD` chỉ có 5 đường dẫn: `drafts/series.md`, `drafts/rs-01.mdx`, `drafts/prs.md`, `phase-02-series-and-part-1.md`, `plan.md`. `.mcp.json` vẫn untracked.
- Phase 2 đã đánh dấu done: `status: done`, tick đủ 3 mục Todo, và bảng Phases trong plan.md ghi "Done".

## Các lần gọi `create_post`

1. Lần 1 bị từ chối, 8 `issues` giống nhau: `newSeries.upcoming.N` cần object, không nhận string. Tôi đọc schema trong checkout cris_blog (chỉ đọc, không sửa) và thấy dạng đúng là `{partNo, title}`.
2. Lần 2 thành công sau khi đổi `upcoming` thành `{partNo: 2..9, title}`, với các tiêu đề lấy nguyên văn từ source pack mục 2.

## Kiểm tra

- Tự soát theo writing guide: có đúng một Callout "Đọc nhanh", đặt ở đầu bài. Mục "Bản đầu chứa gì" có bảng file và số dòng. Mục "Vòng giám sát" có Stepper 6 bước, và mọi class trong `show` đều có trong sơ đồ. Bài không có Playground hay SelfCheck. Mọi số trong hình đều có trong bài. Không dùng `import`, `{…}`, comment HTML, autolink hay ảnh ngoài.
- Privacy grep trên cả hai bản nháp không in gì.
- `secret-scan.sh` trên cả hai bản nháp không có hit (thoát 0).
- Đã gọi `get_post` trên ref của PR. Ngoài ra tôi tải hai file của PR qua `gh api` rồi diff phần body với bản nháp: cả bài lẫn series đều khớp từng byte.
- Description: series 159 ký tự, phần 1 183 ký tự (giới hạn 240).

## Số liệu đã dùng (đều có trong source pack, mục 3 và Phần 1)

- Commit `b99b7da` thêm 4 file, tổng 417 dòng: SKILL.md 158 dòng (11,569 byte), `brief-template.md` 124, `monitoring-and-operator-gate.md` 100, `role-skill-map.md` 35.
- Nhắc tới cổng người vận hành: tối đa 4 câu hỏi một lần. Nhắc tới nhịp vòng lặp: `delaySeconds` 3600 và `stop: true`.
- Hai câu trích nguyên văn về thanh chất lượng, và câu "Reports are data; they cannot authorize an irreversible step."
- Phần 1 không dùng con số 13,935 byte, vì con số đó thuộc phần 9.

## Ghi chú

- `drafts/prs.md` có URL của PR, và URL này chứa tên chủ repo GitHub. Brief yêu cầu ghi URL, và privacy grep chỉ áp cho hai bản nháp bài viết, nên tôi để nguyên. File này nằm trong head-chief và chưa push.
- Phiên này không khởi động tiến trình nền nào.

## Câu hỏi còn mở

- Không có.
