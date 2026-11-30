# Báo cáo: phần 2–9 của series roadmap-supervisor

Phiên: rs-blog-p03-cook, 2026-11-29. Trạng thái: bị chặn, phase 3 để ở "In progress".

## Kết quả

Tám bản nháp `drafts/rs-02.mdx` … `rs-09.mdx` đã viết xong và commit trên `main` tại `e1e22c5` (không push). Chưa mở PR nào: `create_post` cho phần 2 bị từ chối vì series `roadmap-supervisor` chưa có trên `main` của cris_blog (series nằm trong PR #16, chưa merge). Theo brief, phiên dừng mở PR ngay sau lần từ chối đầu, không thử phần 3–9 và không gọi `upsert_series`.

Lỗi nguyên văn, đã ghi trong `drafts/prs.md`:

```json
{"issues":[{"field":"series","message":"series \"roadmap-supervisor\" chưa có trên main. Tạo nó cùng bài bằng newSeries, hoặc dùng upsert_series trước."}]}
```

Giám sát viên đã được báo ngay và đồng ý: không gọi `upsert_series`, việc merge PR #16 là quyết định của người vận hành.

## Bản nháp

Mọi bản theo khung Đọc nhanh → Vấn đề → Vì sao → Cách giải quyết → Kiểm chứng → Bài học, mở đầu từ một khoảnh khắc cụ thể, kết bằng một dòng dẫn sang phần sau (phần 9 kết bằng bảng việc còn mở).

| Phần | Slug | Hình | Số chính |
|---|---|---|---|
| 2 | `rs-02-so-quyet-dinh-cua-nguoi-van-hanh` | Stepper vòng đời mục, SelfCheck hộp thoại, bảng thử thật | poll 5 s, nhắc 30 phút, 13:34:45 / 13:35:24, 9 s / 54 s / 13 s, test 7/7 → 10/10 |
| 3 | `rs-03-bon-loi-cua-watcher` | Bảng 4 lỗi, bảng số test | 10 phát hiện, test 7 → 10 → 11 |
| 4 | `rs-04-thong-bao-bam-duoc` | Bảng Herdr vs terminal-notifier, bảng kiểm chứng | 13/13, macOS 26, terminal-notifier 3.1.0 |
| 5 | `rs-05-so-dung-chung-va-ghi-cas` | Stepper ghi CAS, bảng 4 đường mất dữ liệu, bảng test | 30 → 35 → 36; install 46 → 55; thử thật 9/9 |
| 6 | `rs-06-cong-nghiem-thu-bang-script` | Bảng Gotchas → nơi sống, Stepper setup → confirm, bảng kiểm chứng | 7 dòng Gotchas, 38/38, 24/24, 7/7, eval 3/3 ×2, SKILL.md 15,571 → 16,603 byte |
| 7 | `rs-07-hoc-luat-cho-phep-tu-hop-thoai` | Stepper prompt → allow, SelfCheck lệnh ghép, bảng kiểm chứng | ≥3 lần, 31/31 → 73/73, 16,863 byte; `date` 2026-11-27, thân bài ghi PR #17 merge 2026-11-29 |
| 8 | `rs-08-viec-tay-va-mat-khau-bi-in` | ScenarioTabs bước tay / secret, bảng kiểm chứng | 41/41, 28/28, 31/31, 7/7 |
| 9 | `rs-09-kiem-dinh-skill` | Bảng triệu chứng, bảng phát hiện → sửa, hai bảng bằng chứng, bảng việc còn mở | 411 transcript, 8 phát hiện, 169/169, SKILL.md 16,741 → 13,935 byte, supervisor-check 36/36 (số git, không dùng 35/35 của thân PR) |

## Kiểm tra

- Self-check của writing guide: mỗi bài đúng một Callout "Đọc nhanh", tối đa 1 SelfCheck (giới hạn 2), không Playground, description 198–211 ký tự, `title` khớp nguyên văn `upcoming` của series; không còn thẻ lạ hay `{…}` ngoài code; mọi class trong `show` có trong sơ đồ. Những mục `##` có ≥3 số đều có bảng hoặc hình.
- Privacy grep trên 8 bản: không in gì.
- `secret-scan.sh` trên 8 bản: không hit, thoát 0.
- Phần 8 không nêu hệ thống, loại cơ sở dữ liệu, Keychain item hay giá trị (grep thêm keychain/postgres/mysql/redis/mongo/sqlite/supabase: không có).
- `get_post`: chưa chạy vì chưa có PR.
- `git show --stat HEAD`: chỉ 11 đường dẫn của phiên; `.mcp.json` vẫn untracked.

## Fact bỏ ra

- Phần 5: quan sát `record D1 file "A, Postgres"` được viết thành "kèm một đoạn text", để không nêu loại cơ sở dữ liệu trong loạt bài.
- Phần 4: không nêu việc thông báo Herdr có thay thế thông báo cũ hay không (pack ghi "không nêu trong nguồn").

## Cách tiếp tục

Sau khi PR #16 merge: gọi `create_post` cho phần 2 → 9 theo thứ tự, frontmatter và body lấy từ `drafts/rs-0N.mdx`, không gửi `newSeries`; `get_post` từng slug để so body; điền PR URL vào `drafts/prs.md`; rồi mới đánh dấu phase 3 Done.

## Câu hỏi còn mở

- Người vận hành có merge PR #16 trước để mở tiếp phần 2–9 không (giám sát viên đã hỏi).
