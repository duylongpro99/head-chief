---
phase: 3
title: "Câu hỏi lúc Start đi qua sổ"
status: done
priority: P2
effort: 1h
dependencies: [2]
---

# Phase 3: câu hỏi lúc Start đi qua sổ

## Bối cảnh

Phát hiện 2; người vận hành chọn "sổ trước, hộp thoại sau" (2026-11-29). Phiên creels hỏi model
và số phiên song song bằng `AskUserQuestion` lúc 14:26, trước `pending-watch.sh init` lúc 14:27;
`state.md` ghi "operator (dialog, pre-ledger)", hai quyết định không có `D<n>`. `start.md` bước 14
dài hơn 1 100 ký tự và gói bốn câu hỏi cùng luật tạm dừng; `SKILL.md` mục Start liệt kê "ask the
operator for worker models" như một việc độc lập.

## File được sửa

- `skills/roadmap-supervisor/references/start.md` (bước 9, 14 và đánh số lại các bước sau)
- `skills/roadmap-supervisor/SKILL.md` (mục Start; Resume bước 4 nhắc "steps 14 to 17")
- `docs/roadmap-supervisor-lessons.md`

## Các bước

1. Bước 9, thêm một câu có lý do: "Ask the operator nothing before this step, not even the Start
   questions: an answer given before the ledger exists has no `D<n>` and never reaches the archive."
2. Tách bước 14 thành ba bước ngắn:
   - 14: thêm một mục sổ cho mỗi quyết định còn thiếu (model mỗi tầng; số phiên song song, khuyến
     nghị 3; post-merge nếu bước 13 không thấy; lệnh test nếu bước 6 không thấy), bỏ qua quyết định
     đã có mục OPEN; hỏi theo Operator gate (sổ, rồi hộp thoại nếu được phép).
   - 15: ghi mỗi câu trả lời vào Config ngay lượt nó đến (`record` trước); khi có lệnh test thì
     chạy lại `supervisor-check.sh setup … --test`.
   - 16: nếu còn câu trả lời chưa đến: báo thứ tự chạy, viết loop prompt, ghi "loop: paused", kết thúc
     lượt. Không mở phiên khi model hoặc cap còn `TBD`; không chạy `close`.
   Đánh số lại các bước còn lại (tổng 19 bước) và sửa mọi chỗ nhắc số bước: `SKILL.md` Start ("17
   steps"), Resume bước 4 ("steps 14 to 17"), Pause ("step 16 of `references/start.md`"), và
   `monitoring-loop.md` chỗ nhắc "step 16". Tìm bằng `grep -rn 'step 1[4-9]\|steps 1[4-9]\|17 steps'`.
3. `SKILL.md` mục Start: viết lại câu tóm tắt để việc hỏi người vận hành đứng sau "start the ledger
   and its watcher" và nói rõ nó đi qua sổ.
4. Sổ bài học: thêm dòng L6 (hỏi lúc Start bằng hộp thoại trước khi có sổ), lớp 4 và 5, proof
   `eval:start-asks-before-ledger` (phase 4 tạo kịch bản).

## Kiểm tra

```bash
cd <worktree>/skills/roadmap-supervisor
bash scripts/tests/test-skill-limits.sh
grep -rn 'step 1[4-9]\|steps 1[4-9]\|17 steps' SKILL.md references/   # mọi số bước khớp start.md mới
wc -c SKILL.md                                                        # vẫn ≤ 15500
```

Đọc lại `start.md` từ đầu tới cuối một lượt: mỗi bước một việc, không bước nào dài quá ~400 ký tự.

## Rủi ro và hoàn tác

- Đổi số bước làm lệch tham chiếu chéo. Giảm thiểu: lệnh `grep` trên.
- Hoàn tác: revert commit.
