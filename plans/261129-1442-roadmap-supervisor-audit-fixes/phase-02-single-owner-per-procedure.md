---
phase: 2
title: "Mỗi quy trình một chủ"
status: done
priority: P1
effort: 4h
dependencies: [1]
---

# Phase 2: mỗi quy trình một chủ

## Bối cảnh

Phát hiện 5, 6 và phần dọn dẹp của 8.

- Danh sách Finish có hai bản lệch nhau: `SKILL.md:165-170` có bước permission trước `close`
  và ghi `skill-feedback.md` trước post-merge; reference ("Stopping the loop", Finish 1–6)
  thiếu bước permission và đảo thứ tự.
- `SKILL.md` là 16 741 byte trên trần 17 000 (`test-skill-limits.sh`). Các đoạn có hai bản:
  bước Operator gate (`SKILL.md:138-144` và reference), danh sách quyết định thuộc người vận
  hành, dòng dispatch (3 nơi), Pause/Finish, định dạng `state.md` (`SKILL.md:76-82` và `start.md` bước 8).
- `references/monitoring-and-operator-gate.md` dài 390 dòng (ngưỡng 300).

Nguyên tắc: `SKILL.md` giữ bất biến, cổng và đường dẫn tới chủ; reference giữ các bước đánh số.

## File được sửa

- `skills/roadmap-supervisor/SKILL.md`
- `skills/roadmap-supervisor/references/monitoring-and-operator-gate.md` → tách thành
  `references/monitoring-loop.md` và `references/operator-gate.md` (xoá file cũ)
- `skills/roadmap-supervisor/references/start.md`, `brief-template.md`, `pending-decisions-format.md`,
  `permission-suggestions.md` (đường dẫn; chú thích lint)
- `skills/roadmap-supervisor/scripts/supervisor-check.sh` (đường dẫn trong output `resume`, nếu có)
- `skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh`
- `README.md` (đường dẫn, nếu nhắc tên file cũ)
- `docs/roadmap-supervisor-lessons.md`

## Các bước

1. Tách reference theo thời điểm dùng:
   - `monitoring-loop.md`: Loop cadence, On each wake-up or message, Sessions that do not report
     (gồm "Dispatch did not start" đã sửa ở phase 1), Verify before accepting, Round limit,
     Deciding on a session's questions, Reporting to the operator, Stopping the loop.
   - `operator-gate.md`: Operator gate, Operator actions, Secrets, Handling answers.
   Mỗi file mở đầu bằng một câu nói khi nào đọc nó. Cả hai ≤ 300 dòng.
2. Viết một danh sách Finish duy nhất trong `monitoring-loop.md`, thứ tự:
   1. dừng loop; 2. chạy bước permission (`references/permission-suggestions.md`, "When to run it");
   3. dừng mọi phiên còn mở; 4. `pending-watch.sh close <dir>`; 5. `pgrep` kiểm không còn watcher
   và process mồ côi; 6. chạy post-merge từ Config; 7. viết `skill-feedback.md` (sau post-merge để
   ghi được cả lỗi của bước đó); 8. tin nhắn cuối (giữ nguyên nội dung bước 6 cũ).
   Kiểm tra lại với `permission-suggestions.md` "When to run it" rằng thứ tự khớp.
3. `SKILL.md` "Stopping and cleanup": chỉ còn điều kiện Pause, điều kiện Finish, câu "Never call the
   roadmap or plan done while an item is not done", và trỏ sang "Stopping the loop". Xoá câu
   "For design-kit, that means syncing the skill mirror to Hermes…".
4. `SKILL.md` "Operator gate": giữ danh sách loại quyết định thuộc người vận hành (đây là bất biến)
   và hai luật cứng (sổ chỉ ghi qua script; không mở hộp thoại khi còn phiên chưa `stopped`), bỏ
   các bước 1–5 đánh số, trỏ sang `operator-gate.md`. Trong `operator-gate.md` bỏ bản sao danh sách
   loại quyết định, trỏ ngược về `SKILL.md`.
5. Định dạng `state.md`: giữ một chủ là `start.md` bước 8; `SKILL.md` chỉ còn một câu nói
   `state.md` là thứ để dựng lại và có ba phần Config/Items/Decisions.
6. Dòng dispatch: giữ ở `SKILL.md` và `brief-template.md` (test "the dispatch line waits for the
   working state" cần ≥ 2 file); reference chỉ nhắc tên lệnh, không chép lại cả dòng.
7. Cập nhật mọi chỗ nhắc tên file cũ: `grep -rn monitoring-and-operator-gate --exclude-dir=plans .`
   phải rỗng. Mục "Resources" và Resume bước 3 của `SKILL.md` nêu cả hai file mới và khi nào đọc
   từng file ("read in full" giữ nguyên cho cả hai sau compaction).
8. `permission-suggestions.md:9` và `:132`: diễn đạt lại để lint không còn `threat-language`, hoặc
   thêm chú thích miễn trừ theo cú pháp `lint_cruft.py` hỗ trợ, kèm lý do. Đọc `lint_cruft.py`
   trước để biết cú pháp; không đổi nghĩa câu.
9. `test-skill-limits.sh`: thêm hai kiểm tra
   - "the Finish list names the permission step": khối Finish trong `monitoring-loop.md` chứa
     `permission-suggestions.md`;
   - "SKILL.md has no numbered Finish list": `SKILL.md` không chứa `pending-watch.sh close` trong
     mục "Stopping and cleanup".
10. Sổ bài học: thêm dòng L7 (hai bản danh sách Finish lệch nhau, bước permission bị bỏ), lớp 4,
    proof `test:the Finish list names the permission step`.

## Kiểm tra

```bash
cd <worktree>/skills/roadmap-supervisor
for t in scripts/tests/test-*.sh; do bash "$t" || echo "FAILED $t"; done
wc -c SKILL.md                      # ≤ 15500
wc -l references/*.md               # mỗi file ≤ 300
python3 <skill-creator>/scripts/quick_validate.py .
python3 <skill-creator>/scripts/lint_cruft.py --routing .
grep -rn monitoring-and-operator-gate --exclude-dir=plans <worktree>   # rỗng
```

## Rủi ro và hoàn tác

- Bỏ bước Operator gate khỏi `SKILL.md` có thể làm model hỏi bằng hộp thoại mà không qua sổ nếu
  chưa đọc `operator-gate.md`. Giảm thiểu: hai luật cứng vẫn ở `SKILL.md`, rule 5 của
  `resume-rules.txt` vẫn in mỗi lần thức dậy, và Resume bước 3 bắt đọc reference sau compaction.
- Hoàn tác: revert commit; tên file cũ không được dùng trong state nào trên đĩa của các lần giám sát.
