# PR của loạt bài

| Phần | Slug | PR URL | Nhánh | Trạng thái | Preview đã đọc | Vấn đề đã sửa |
|---|---|---|---|---|---|---|
| 1 (kèm series `roadmap-supervisor`) | `rs-01-vi-sao-can-giam-sat-vien` | https://github.com/duylongpro99/cris_blog/pull/16 | `agent/post/rs-01-vi-sao-can-giam-sat-vien` | Merged | Có (preview PR #17 và trang chính) | Không có |
| 2 | `rs-02-so-quyet-dinh-cua-nguoi-van-hanh` | https://github.com/duylongpro99/cris_blog/pull/17 | `agent/post/rs-02-so-quyet-dinh-cua-nguoi-van-hanh` | Open, CI xanh | Có | Không có |
| 3 | `rs-03-bon-loi-cua-watcher` | https://github.com/duylongpro99/cris_blog/pull/18 | `agent/post/rs-03-bon-loi-cua-watcher` | Open, CI xanh | Có | Không có |
| 4 | `rs-04-thong-bao-bam-duoc` | https://github.com/duylongpro99/cris_blog/pull/19 | `agent/post/rs-04-thong-bao-bam-duoc` | Open, CI xanh | Có | Không có |
| 5 | `rs-05-so-dung-chung-va-ghi-cas` | https://github.com/duylongpro99/cris_blog/pull/20 | `agent/post/rs-05-so-dung-chung-va-ghi-cas` | Open, CI xanh | Có | Không có |
| 6 | `rs-06-cong-nghiem-thu-bang-script` | https://github.com/duylongpro99/cris_blog/pull/21 | `agent/post/rs-06-cong-nghiem-thu-bang-script` | Open, CI xanh | Có | Không có |
| 7 | `rs-07-hoc-luat-cho-phep-tu-hop-thoai` | https://github.com/duylongpro99/cris_blog/pull/22 | `agent/post/rs-07-hoc-luat-cho-phep-tu-hop-thoai` | Open, CI xanh | Có | Câu hỏi SelfCheck hiện dấu backtick thô (thuộc tính là chuỗi thường, không render Markdown); đổi sang ngoặc kép, đã `update_post` lên PR #22 và chép vào `rs-07.mdx` |
| 8 | `rs-08-viec-tay-va-mat-khau-bi-in` | https://github.com/duylongpro99/cris_blog/pull/23 | `agent/post/rs-08-viec-tay-va-mat-khau-bi-in` | Open, CI xanh | Có | Không có |
| 9 | `rs-09-kiem-dinh-skill` | https://github.com/duylongpro99/cris_blog/pull/24 | `agent/post/rs-09-kiem-dinh-skill` | Open, CI xanh | Có | Không có |
| 10 | `rs-10-y-tuong-giua-chung` | https://github.com/duylongpro99/cris_blog/pull/28 | `agent/post/rs-10-y-tuong-giua-chung` | Open, CI xanh | Chưa | Không có |

CI xanh: build, deploy, verify, notify đều pass (kiểm lại 2026-11-29 sau lần sửa cuối). Chưa PR nào trong số #17 → #24 được merge.

Kiểm cuối (2026-11-29) trên body trả về từ `get_post` và preview của từng PR:

- Body trả về khớp draft ở cả 9 phần; `ref` của phần 2 → 9 là nhánh PR, phần 1 là `main`.
- Grep tên thật trong bảng ẩn danh, `/Users/`, email, tên chủ GitHub, loại cơ sở dữ liệu và Keychain: không dòng nào. `secret-scan.sh`: không hit ở cả 9 body.
- Preview: mọi Callout, Stepper (đủ bước ở dạng danh sách khi không có JS), SelfCheck, ScenarioTabs (hai tab xếp chồng) và bảng đều render, không lộ thẻ MDX thô.
- Trang series hiện đủ 9 phần RS-01 → RS-09 theo thứ tự; phần chưa merge hiện tiêu đề, chưa có ngày đăng.

## Thứ tự merge cho người vận hành

1. Phần 1 (PR #16): đã merge. Bản viết lại theo giọng kể chuyện nằm ở PR #25 (CI xanh), merge trước hoặc cùng lượt.
2. Sau đó merge theo `partNo`: PR #17 (phần 2) → #18 → #19 → #20 → #21 → #22 → #23 → #24 (phần 9).

Merge đúng thứ tự này để trang series và liên kết bài trước/bài sau luôn đi theo ngày.

## Lịch sử

- 2026-11-29: lần mở đầu tiên bị từ chối vì series `roadmap-supervisor` chưa có trên `main` của cris_blog (PR #16 chưa merge). Sau khi PR #16 merge, phần 2 → 9 được mở thành PR #17 → #24, không có `issues` nào.
- 2026-11-29 tối: viết lại cả 9 bài theo giọng kể chuyện ngôi "mình", bỏ commit id, số PR, giờ phút và số đo quá chi tiết. Phần 1 mở PR mới #25 từ main; phần 2 → 9 thêm commit vào PR #17 → #24. Body trên nhánh khớp draft cả 9 bài, CI xanh, privacy grep và secret-scan sạch.
- 2026-11-30: thêm phần 10 (ý tưởng của người vận hành giữa chừng) ở PR #28, và PR #29 nâng series lên `total: 10` kèm phần 10 trong `upcoming`. Merge #29 trước hoặc cùng lượt với #28. Draft ở `rs-10.mdx`.
