---
phase: 3
title: "Text của skill"
status: completed
priority: P1
effort: "2.5h"
dependencies: [1, 2]
---

# Phase 3: Text của skill

## Goal
Text của skill dẫn giám sát viên và worker dùng `ak secrets` từ Start tới Finish, và không
còn hướng dẫn đọc giá trị qua `security find-generic-password`.

## Files to Create / Modify
- Modify: `.claude/skills/roadmap-supervisor/references/start.md`
- Modify: `.claude/skills/roadmap-supervisor/references/operator-gate.md` (mục `## Secrets`,
  dòng 79–96)
- Modify: `.claude/skills/roadmap-supervisor/references/brief-template.md` (quy tắc secret,
  dòng 65–69)
- Modify: `.claude/skills/roadmap-supervisor/references/monitoring-loop.md`
- Modify: `.claude/skills/roadmap-supervisor/SKILL.md` (đoạn Operator gate, dòng 130–143)

## Tasks & Steps
1. **start.md: bước mới ngay sau bước 6** (đánh lại số các bước sau, và sửa mọi tham chiếu
   "step N" trong start.md, SKILL.md, monitoring-loop.md):
   - Tìm key project cần, từ `.env.example`, `.env*` (chỉ đọc **tên key**, ví dụ
     `cut -d= -f1`, không bao giờ in giá trị) và docs. Đặt tên ref theo dạng
     `<PROJECT>_<KEY>` viết hoa.
   - Đối chiếu với `ak secrets list --json`. Ghi `Secrets: <REF> ...` (chỉ tên) vào Config
     của `state.md`, hoặc `Secrets: none`.
   - Nếu project có `.env`, thêm **một** mục ledger (ở bước 14, khi đã có ledger): khuyên
     thay `.env` bằng vault, kèm kết quả `ak secrets import-env <dir> --dry-run`, và hỏi
     người vận hành có muốn không. Nếu đồng ý, giám sát viên chạy import thật, rồi đổi tên
     ref theo tiền tố: `set` ref mới bằng giá trị đọc qua pipe từ ref cũ, rồi xoá ref cũ.
     Executor chọn cách không in giá trị dựa trên kết quả phase 1; nếu `ak` không có cách
     nào để làm việc đó, thì import bằng một file tạm `umask 077` với key đã đổi tên, và xoá
     file đó trong cùng lệnh. Không bao giờ xoá `.env`; đó là quyết định của người vận hành.
   - Chạy `supervisor-check.sh grant-script <dir> --ttl <độ dài roadmap> <REF>...`. Thêm một
     operator action (`pending-watch.sh action-add`): chạy `<dir>/grant-secrets.sh` trong
     thư mục project. `Check:` là `supervisor-check.sh preflight <project> --secrets '<REF>...'`
     in PASS. `Rollback:` là `ak secrets revoke <REF>` cho từng ref.
   - Bước 19 (mở session đầu tiên) chờ tới khi preflight với `--secrets` PASS, khi
     `Secrets` khác `none`.
2. **operator-gate.md, mục Secrets: viết lại.**
   - Nguồn duy nhất là `ak secrets`. Giám sát viên và worker dùng `${secret:REF}` trong lệnh
     Bash.
   - Kiểm tra một ref có tồn tại bằng `ak secrets list --json` (chỉ tên).
   - Cấm: `ak secrets get` có cờ hiện giá trị, `export`, `security find-generic-password -w`,
     `printenv`, `echo`, `cat` hoặc `set -x` trên một secret.
   - Chỉ người vận hành chạy `grant`, `approve`, `trust`. Giám sát viên không bao giờ tự chạy
     các lệnh này, kể cả khi có quyền chạy lệnh mà không bị hỏi.
   - Ref mới phát sinh giữa chừng thành một mục operator-gate gồm tên ref, lý do cần, và
     một dòng grant để chạy.
   - Giữ nguyên đoạn xử lý khi một session báo đã in secret.
3. **brief-template.md: thay quy tắc secret** bằng: "Dùng secret chỉ qua `${secret:<REF>}`
   trong lệnh Bash, ví dụ `<VAR>=${secret:<REF>} <heavy-run.sh> -c '<test>'`; các ref của
   brief này: `<REFs>`. Nếu một lệnh bị từ chối vì grant, gửi giám sát viên tên ref và lý
   do mà hook trả về, rồi tiếp tục việc không bị chặn." Giữ các cấm đoán cũ (in giá trị,
   `set -x`, đưa giá trị vào commit hoặc báo cáo). Thêm: "Hook quét toàn bộ lệnh Bash, nên
   text chứa cú pháp tham chiếu secret (brief, docs, báo cáo) phải được ghi bằng
   Write/Edit, không bằng `cat <<EOF` hay `echo`." Thêm câu tương tự vào bước mới của
   start.md, cho brief mà giám sát viên tự ghi.
4. **monitoring-loop.md.** Khi một worker báo lệnh bị từ chối vì grant với dấu hiệu
   fingerprint lệch (câu chữ lấy từ phase 1), hoặc khi preflight `--secrets` báo `stale`:
   thêm **một** mục operator-gate "Claude Code đã cập nhật: chạy
   `ak secrets trust claude --refresh` rồi chạy lại `<dir>/grant-secrets.sh`". Gộp mọi báo
   cáo cùng loại vào mục OPEN đó, không mở mục mới cho mỗi ref. Đặt đoạn này cạnh đoạn
   "possible secret" hiện có.
5. **SKILL.md.** Trong Operator gate, một câu: secrets chỉ qua `ak secrets` và
   `${secret:REF}`; người vận hành grant lúc Start, như mục Secrets của
   `references/operator-gate.md`. Kiểm tra `wc -c` ≤ 17000.
6. Chạy `grep -rn "find-generic-password\|security .*-w" .claude/skills/roadmap-supervisor`.
   Chỉ được còn dòng nằm trong danh sách cấm.

## Verification
- `bash .claude/skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh` pass (giới hạn
  byte, đường dẫn trong SKILL.md tồn tại).
- Grep ở bước 6 không còn hướng dẫn đọc giá trị.
- `grep -n "step [0-9]" .claude/skills/roadmap-supervisor/references/*.md .claude/skills/roadmap-supervisor/SKILL.md`:
  mọi số bước trỏ đúng bước sau khi đánh lại số.
- `secret-scan.sh` chạy trên mọi file đã sửa và không có hit.

## Risk / Rollback
- Đánh lại số bước của start.md có thể làm vỡ tham chiếu chéo. Bước verification có grep
  đúng việc này. Nếu cần rollback, revert commit.
