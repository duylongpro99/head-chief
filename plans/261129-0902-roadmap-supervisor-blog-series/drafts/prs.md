# PR của loạt bài

| Phần | Slug | PR URL | Nhánh | Trạng thái |
|---|---|---|---|---|
| 1 (kèm series `roadmap-supervisor`) | `rs-01-vi-sao-can-giam-sat-vien` | https://github.com/duylongpro99/cris_blog/pull/16 | `agent/post/rs-01-vi-sao-can-giam-sat-vien` | Open, chưa merge |
| 2 | `rs-02-so-quyet-dinh-cua-nguoi-van-hanh` | chưa có | chưa tạo | Bị từ chối (2026-11-29), xem bên dưới |
| 3 | `rs-03-bon-loi-cua-watcher` | chưa có | chưa tạo | Chưa gửi: cùng lý do, dừng sau phần 2 |
| 4 | `rs-04-thong-bao-bam-duoc` | chưa có | chưa tạo | Chưa gửi: cùng lý do, dừng sau phần 2 |
| 5 | `rs-05-so-dung-chung-va-ghi-cas` | chưa có | chưa tạo | Chưa gửi: cùng lý do, dừng sau phần 2 |
| 6 | `rs-06-cong-nghiem-thu-bang-script` | chưa có | chưa tạo | Chưa gửi: cùng lý do, dừng sau phần 2 |
| 7 | `rs-07-hoc-luat-cho-phep-tu-hop-thoai` | chưa có | chưa tạo | Chưa gửi: cùng lý do, dừng sau phần 2 |
| 8 | `rs-08-viec-tay-va-mat-khau-bi-in` | chưa có | chưa tạo | Chưa gửi: cùng lý do, dừng sau phần 2 |
| 9 | `rs-09-kiem-dinh-skill` | chưa có | chưa tạo | Chưa gửi: cùng lý do, dừng sau phần 2 |

## Phần 2–9 bị chặn

`create_post` cho phần 2 (không có `newSeries`) trả về, nguyên văn:

```json
{"issues":[{"field":"series","message":"series \"roadmap-supervisor\" chưa có trên main. Tạo nó cùng bài bằng newSeries, hoặc dùng upsert_series trước."}]}
```

Không nhánh nào được tạo. Phần 3–9 không được gửi vì cùng điều kiện chặn.

Cách tiếp tục: sau khi PR #16 (phần 1 và series) được merge, gọi lại `create_post` cho phần 2 → 9 theo thứ tự, lấy frontmatter và body từ `drafts/rs-0N.mdx`, không gửi `newSeries`; rồi điền PR URL vào bảng trên.
