# Báo cáo phase 1: source pack loạt bài roadmap-supervisor

Phiên `rs-blog-p01-cook`, 2026-11-29. Kết quả: source pack đã viết và commit lên `main` tại
`b0fe822`, cùng thư mục plan và journal của plan. Chưa push. Không gọi công cụ cris-blog nào.

## Kết quả

- Pack: `plans/261129-0902-roadmap-supervisor-blog-series/research/source-pack.md`, 550 dòng.
  Đầu file có bảng ẩn danh, 9 slug và tiêu đề, dòng thời gian kích thước SKILL.md và số test
  theo commit; sau đó mỗi phần một mục (vấn đề, nguyên nhân, cách sửa, kiểm chứng có số, trích
  đoạn thật đã ẩn danh, nguồn cho từng sự kiện, câu dẫn sang phần sau).
- Phase 1: `status: done`, 4 ô Todo đã tick, plan.md ghi phase 1 "Done".
- Commit `b0fe822` (`docs(plans): ...`) chỉ chứa 7 file: 5 file plan, `research/source-pack.md` và
  journal `plans/journals/2026-11-29-plan-for-the-roadmap-supervisor-blog-series.md`.
  `.mcp.json` vẫn untracked.

## 9 slug và tiêu đề

| Phần | Slug | Tiêu đề |
|---|---|---|
| 1 | `rs-01-vi-sao-can-giam-sat-vien` | Vì sao một người cần giám sát viên cho nhiều phiên |
| 2 | `rs-02-so-quyet-dinh-cua-nguoi-van-hanh` | Câu hỏi bị trôi: sổ quyết định và watcher không dùng model |
| 3 | `rs-03-bon-loi-cua-watcher` | Bốn lỗi của watcher và cách chặn từng lỗi |
| 4 | `rs-04-thong-bao-bam-duoc` | Thấy ⏳N mà không biết sổ ở đâu: thông báo bấm được |
| 5 | `rs-05-so-dung-chung-va-ghi-cas` | Sổ phình to và rải rác: lưu trữ, ghi CAS và thư mục chung |
| 6 | `rs-06-cong-nghiem-thu-bang-script` | Danh sách Gotchas không chặn được lỗi lặp: cổng nghiệm thu bằng script |
| 7 | `rs-07-hoc-luat-cho-phep-tu-hop-thoai` | Worker kẹt ở cùng một hộp thoại quyền: học luật allow từ log |
| 8 | `rs-08-viec-tay-va-mat-khau-bi-in` | Việc tay bị trôi và một mật khẩu bị in ra |
| 9 | `rs-09-kiem-dinh-skill` | Kiểm định skill: mỗi quy trình một chủ, mỗi phép kiểm phải biết fail |

## Số trong plan.md so với nguồn

| Số trong plan | Nguồn | Kết luận |
|---|---|---|
| SKILL.md 158 dòng lúc đầu | `b99b7da`: 158 dòng, 11,569 byte | Khớp |
| 16,741 → ~13,900 byte (#19) | `bdc0407` 16,741; `02571ae` 13,935 (wc) và thân PR #19 | Khớp; pack dùng số chính xác 13,935 |
| Test 7 → 11 (phần 3) | `0cad329` 7, `d119d6d` 10, `57ad97b` 11 | Khớp |
| Test 30 → 36 / 30 → 35 → 36 (phần 5) | `09940b1` 30, `9b45a43` 35, `a0d057d` 36 | Khớp |
| Phần 7 ngày 2026-11-27 | PR #15 merge 2026-11-27, nhưng PR #17 (cũng thuộc phần 7) merge 2026-11-29 | Không sai, nhưng bài phần 7 cần nói phần mở rộng ra sau, vào 11-29 |

Lệch giữa các nguồn khác (không phải plan.md):

- Thân PR #16 ghi SKILL.md "16,989 of 17,000 bytes", nhưng `git show b074bb9:...SKILL.md | wc -c` cho
  16,728. Pack dùng số đo từ git.
- Thân PR #19 ghi `test-supervisor-check.sh` 35/35, nhưng chạy trên `02571ae` hôm nay cho 36/36.
  Pack ghi cả hai, dùng 36 cho trạng thái hiện tại.
- Journal 11-29 ghi SKILL.md "~13,900"; số chính xác là 13,935.
- Các SHA `e6fd290`, `31de673`, `6ced6a7`, `ec4a22b` (journal 11-29) là commit trên nhánh PR #19, không
  có trên `main` vì PR được squash thành `02571ae`. Pack ghi chú điều này để bài viết dẫn PR #19.

## Kiểm tra

- Privacy grep (lệnh trong brief) trên pack, toàn bộ đầu ra:

  ```text
  14:| atoria (content-studio) | "repo nội dung" |
  15:| translate-side | "repo dịch" |
  16:| tft-statistic | "repo thống kê" |
  17:| reels (kể cả thư mục con creels) | "repo video" (thư mục con: "một thư mục con của repo video") |
  18:| os-widget | "repo widget" |
  23:| Chủ GitHub, tên hiển thị GitHub, email, `/Users/...` | bỏ; đường dẫn nhà viết `~/` |
  ```

  Mọi dòng đều nằm trong bảng ẩn danh (dòng 12–23). Grep thêm `hermes|design-kit|general-cc-kit|keychain`
  cũng chỉ trúng trong bảng.
- `skills/roadmap-supervisor/scripts/secret-scan.sh <pack>`: không in gì, exit 0.
- Test: 229/229 qua (pending-watch 42, permission-suggest 87, skill-limits 9, supervisor-check 36,
  install 55). Không đổi code.
- `git show --stat HEAD` chỉ liệt kê các đường dẫn trong bước 5 của brief.

## Ghi chú

- Bảng ẩn danh có thêm bốn tên không có trong plan nhưng xuất hiện trong nguồn: creels (thư mục con của
  repo video), general-cc-kit, Hermes và design-kit. Bài viết thay chúng như bảng ghi.
- Vụ lộ mật khẩu được mô tả mà không nêu hệ thống, loại hay giá trị. Không tìm kiếm hay mở giá trị đó,
  và không có secret nào bị in ra trong phiên này.
- Bước journal tự động bị bỏ qua vì brief giới hạn phạm vi ghi; báo cáo này không được commit.

## Câu hỏi còn mở

Không có.
