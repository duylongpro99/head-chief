# Báo cáo: kiểm 9 bài roadmap-supervisor trên cris_blog (phase 4)

Phiên: `rs-blog-p04-cook`, ngày 2026-11-29. Giám sát viên: `rs-blog-supervisor`.

## Kết quả

Cả 9 bài đã được kiểm trên body trả về và trên preview. Tìm thấy một lỗi render ở phần 7 và đã sửa trên PR #22. Không có vấn đề quyền riêng tư nào. Phần 1 (đã merge) không có vấn đề. Không PR nào bị merge hay đóng bởi phiên này.

| Phần | PR | CI | Preview đã đọc | Vấn đề |
|---|---|---|---|---|
| 1 | #16 (merged) | (đã merge) | Có, preview PR #17 | Không có |
| 2 | #17 | Xanh | Có | Không có |
| 3 | #18 | Xanh | Có | Không có |
| 4 | #19 | Xanh | Có | Không có |
| 5 | #20 | Xanh | Có | Không có |
| 6 | #21 | Xanh | Có | Không có |
| 7 | #22 | Xanh sau khi sửa | Có | Câu hỏi `<SelfCheck>` hiện dấu backtick thô; đã sửa |
| 8 | #23 | Xanh | Có | Không có |
| 9 | #24 | Xanh | Có | Không có |

## Cách kiểm

1. `get_post` từng slug: phần 1 trả `ref: main`, phần 2 → 9 trả đúng nhánh `agent/post/<slug>` và `openPr` #17 → #24. Body được lưu vào scratchpad bằng file thô của chính nhánh đó (GitHub contents API), và so với draft: body khớp draft ở cả 9 phần; chỉ khác cách viết frontmatter (dấu ngoặc kép), là do MCP chuẩn hoá.
2. Privacy grep theo brief trên 9 body trả về: không in dòng nào (grep exit 1). `secret-scan.sh` trên 9 body: không hit, exit 0. Để chắc máy quét có chạy, tôi thử nó trên một file mồi có mật khẩu giả dạng URL: nó báo `password in URL` và exit 1, rồi xoá file mồi.
3. Preview: tải bằng curl trang `/ban-ve/<slug>` của từng `pr-<n>-cris...workers.dev` và trang `/loat-bai/roadmap-supervisor`. So số thành phần trong nguồn với HTML: Callout, Stepper và số Step, SelfCheck, ScenarioTabs (2 panel), bảng và sơ đồ SVG đều khớp ở cả 9 bài. Không có thẻ MDX thô nào lộ ra trong văn bản. Đọc tiêu đề mục, chú thích hình và đoạn kết của từng bài: mỗi phần kết bằng vấn đề của phần sau, phần 9 kết bằng bảng "Điều còn mở". Nội dung Stepper, SelfCheck và ScenarioTabs đều nằm trong HTML tĩnh, nên đọc không có JS vẫn hiểu. Không mở trình duyệt.
4. Điều hướng series: trên preview PR #17, PR #24 và trang chính, trang series liệt kê đủ RS-01 → RS-09 theo thứ tự `partNo` (cũng là thứ tự ngày). Phần đã có trên nhánh thì có ngày đăng; phần chưa merge chỉ hiện tiêu đề.

Lần tải preview đầu tiên trả 404 cho phần lớn trang. Nguyên nhân là lỗi của tôi: mảng zsh đánh chỉ số từ 1 nên slug bị lệch một vị trí. Tải lại với slug đúng thì cả 9 trang trả 200. Việc lưu body ở bước 1 dùng mảng không có phần tử đệm nên không bị lệch, và đã được xác nhận bằng phép so với draft.

## Sửa ở phần 7

Thuộc tính `question` của `<SelfCheck>` là chuỗi thường, nên Markdown trong đó không được render: preview hiện nguyên văn `` `./scripts/x.sh && echo ok` `` và `` `x.sh` `` có dấu backtick. Câu hỏi được đổi thành `Vì sao “./scripts/x.sh && echo ok” vẫn hiện hộp thoại dù x.sh đã được duyệt?`. Ngoài dòng này, bài giữ nguyên.

- `get_post` → `update_post` với `sha` `c040fc1…` lên PR #22.
- Thay đổi tương tự được chép vào `drafts/rs-07.mdx`; body trên nhánh sau khi sửa khớp draft. Grep và secret-scan trên body mới vẫn sạch.
- `gh pr checks 22 --watch` kết thúc với exit 0 trên head mới `42f3b6b`: build, deploy, verify pass, cleanup skipping. Check `notify` không có trong danh sách của head mới (các PR khác có `notify` pass), nhưng comment preview đã cập nhật sang commit `42f3b6b`, và preview hiện câu hỏi mới không còn backtick.

Không có thuộc tính nào khác trong 9 bài chứa cú pháp Markdown (đã grep `question|title|result|caption|label`).

## Thứ tự merge cho người vận hành

Phần 1 (PR #16) đã merge. Sau đó merge theo `partNo`: #17 → #18 → #19 → #20 → #21 → #22 → #23 → #24. Thứ tự này cũng được ghi trong `drafts/prs.md`.

## Thay đổi trong repo

Commit `13f5510` lên `main` (không push), loại docs, chỉ các đường dẫn sau:

- `plans/261129-0902-roadmap-supervisor-blog-series/drafts/prs.md`: thêm cột preview và vấn đề đã sửa, kết quả kiểm cuối, mục thứ tự merge.
- `plans/261129-0902-roadmap-supervisor-blog-series/drafts/rs-07.mdx`: chép lần sửa SelfCheck.
- `plans/261129-0902-roadmap-supervisor-blog-series/phase-04-verify-and-track.md`: `status: done`, tick cả 4 mục Todo.
- `plans/261129-0902-roadmap-supervisor-blog-series/plan.md`: phase 4 "Done", `status: completed` (phase 1 → 4 đều Done).

Báo cáo này không được commit. `.mcp.json` vẫn untracked.

## Kiểm tra

- `gh pr list -R duylongpro99/cris_blog --state open`: vẫn liệt kê #17 → #24.
- Không có process nào còn chạy do phiên này mở: lần watch CI chạy nền đã tự kết thúc; không mở trình duyệt.
- Không có secret nào bị in ra trong phiên.

## Câu hỏi còn mở

Không có.
