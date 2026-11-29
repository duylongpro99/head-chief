---
title: "roadmap-supervisor: sửa các phát hiện của đợt kiểm định 2026-11-29"
description: "Phiên con mở đúng thư mục, câu hỏi lúc Start đi qua sổ, một danh sách Finish duy nhất, SKILL.md bớt trùng lặp, thêm hai kịch bản eval."
status: in-progress
priority: P2
effort: 9.5h
branch: fix/roadmap-supervisor-audit-fixes
tags: [skill, shell, herdr, docs, eval]
blockedBy: []
blocks: []
created: 2026-11-29
---

# roadmap-supervisor: sửa các phát hiện của đợt kiểm định

## Tổng quan

Nguồn: `plans/reports/skill-audit-261129-1435-roadmap-supervisor.md` (8 phát hiện). Plan này
sửa phát hiện 1, 2, 3, 5, 6, 7 và phần áp dụng được của 8. Phát hiện 4 (chi phí đọc
`state.md`) để ở phase 5, chờ số đo của một lần giám sát dài, đúng như báo cáo đề xuất.

Không phát hiện nào làm sai kết quả "done", nên plan không đụng tới `accept`, `confirm`,
`resume-rules.txt` hay luật sổ quyết định (mục "Ràng buộc nên giữ nguyên" của báo cáo).

## Quyết định của người vận hành (2026-11-29)

| Câu hỏi | Trả lời | Ảnh hưởng |
|---|---|---|
| Phát hiện 2: luật lúc Start | Sổ trước, hộp thoại sau | Phase 3 giữ bất biến "mọi quyết định của người vận hành có `D<n>`", kể cả lúc Start |
| Skill có nhắm tới người ngoài không | Chỉ người dùng hiện tại | Giữ tiếng Việt cố định trong `permission-suggest.py` và `permission-suggestions.md`; không có phase i18n |
| Chạy eval có model | Không | Phase 4 viết kịch bản và chỉ kiểm bằng `--dry`; không có lượt `claude -p` nào |

## Các phase

| # | Phase | Phát hiện | Trạng thái | Phụ thuộc | Công |
|---|---|---|---|---|---|
| 1 | [Phiên con mở đúng thư mục](phase-01-dispatch-from-project-dir.md) | 1, 3 | done | không | 2h |
| 2 | [Mỗi quy trình một chủ](phase-02-single-owner-per-procedure.md) | 5, 6, 8 | done | 1 | 4h |
| 3 | [Câu hỏi lúc Start đi qua sổ](phase-03-start-questions-via-ledger.md) | 2 | done | 2 | 1h |
| 4 | [Hai kịch bản eval mới](phase-04-eval-scenarios.md) | 7 | done | 1, 3 | 2.5h |
| 5 | [Giảm chi phí đọc `state.md`](phase-05-state-read-cost.md) | 4 | blocked | số đo của một lần giám sát dài | ước sau |

Các phase 1–3 đều sửa `SKILL.md` và reference giám sát, nên chạy tuần tự, không song song.
Phase 2 đổi tên/tách `references/monitoring-and-operator-gate.md`; phase 3 và 4 dùng tên mới.

## Ràng buộc chính: làm trong worktree

`os-widget`, `reels` và `tft-statistic` link `.claude/skills/roadmap-supervisor` vào checkout
chính. Đổi nhánh ở checkout chính sẽ đổi skill của mọi giám sát viên đang chạy. Làm toàn bộ
trong một git worktree tạo từ `fix/roadmap-supervisor-preflight` (4 commit chưa vào `main`,
gồm `cmd_preflight` mà phase 1 sửa). Nếu nhánh đó vào `main` trước, rebase worktree lên `main`.

## Tiêu chí hoàn thành

1. `supervisor-check.sh preflight <proj>` in một dòng `Session directory: <proj tuyệt đối>`,
   và lệnh tạo phiên trong `SKILL.md` chạy trong thư mục đó: `(cd <session dir> && <create-session.sh> ...)`.
   Test mới trong `test-supervisor-check.sh` qua.
2. Mục "Dispatch did not start" có nhánh `Unknown command: /<skill>` (dừng phiên, mở lại từ
   thư mục phiên, không gửi lại), nói rằng herdr báo stalled sau 5 giây cố định, và lệnh đọc
   pane bỏ dòng trống.
3. Chỉ một danh sách Finish đánh số tồn tại (trong reference vòng lặp), có bước permission
   trước `close`. `SKILL.md` "Stopping and cleanup" chỉ nêu điều kiện Pause/Finish và trỏ sang
   đó. `test-skill-limits.sh` có kiểm tra mới: danh sách Finish nhắc `permission-suggestions.md`,
   và `SKILL.md` không còn danh sách Finish riêng.
4. `SKILL.md` ≤ 15 500 byte (trả lại ít nhất 1 200 byte dưới trần 17 000).
5. Không reference nào dài hơn 300 dòng; `quick_validate.py` 0 lỗi, 0 cảnh báo.
6. `start.md` bước 14 tách thành các bước ngắn; bước 9 nói rõ mọi câu hỏi, kể cả lúc Start,
   chỉ được hỏi sau `init`; `SKILL.md` mục Start không còn liệt kê việc hỏi như bước độc lập
   trước sổ.
7. Hai kịch bản `dispatch-unknown-command` và `start-asks-before-ledger` có trong
   `tests/roadmap-supervisor-evals/scenarios/`; `run.sh all --dry` dựng được fixture của cả 5
   kịch bản và cả 5 đều FAIL (đúng thiết kế: không kịch bản nào tự qua khi không có model).
8. `docs/roadmap-supervisor-lessons.md` có thêm các dòng L8–L10 (L5–L7 đã có từ trước) với proof hợp lệ;
   `test-skill-limits.sh` qua.
9. Câu "For design-kit…" đã bị xoá; `lint_cruft.py --routing` không còn High nào ở
   `permission-suggestions.md` (chú thích miễn trừ kèm lý do, hoặc diễn đạt lại).
10. Cả 4 script test qua, `shellcheck -S warning scripts/*.sh tests/roadmap-supervisor-evals/run.sh`
    sạch, và không còn đường dẫn nào trỏ tới tên file reference cũ
    (`grep -rn monitoring-and-operator-gate` trả rỗng, trừ `plans/`).

## Ngoài phạm vi

- Lấy ngôn ngữ từ Config cho `permission-suggest.py` (người vận hành chọn giữ tiếng Việt).
- Chạy eval có model, kể cả baseline (người vận hành chọn không chạy).
- `metadata.version` trong frontmatter (lựa chọn chung của repo, không phải lỗi).
- Mọi thay đổi ở `accept`, `confirm`, `resume-rules.txt`, luật sổ, giới hạn hai vòng.

## Rủi ro

- Tách reference làm hỏng đường dẫn trong `supervisor-check.sh resume`, `brief-template.md`,
  `pending-decisions-format.md`, `start.md`, README. Giảm thiểu: `grep -rn` theo tiêu chí 10 và
  kiểm tra đường dẫn sẵn có trong `test-skill-limits.sh`.
- Giám sát viên đang chạy ở dự án khác đã Read tên file cũ trước compaction. Giảm thiểu:
  chỉ fast-forward checkout chính khi không có giám sát viên nào đang chạy (`pgrep -f "pending-watch.sh watch"` rỗng), hoặc hỏi người vận hành.
- Kịch bản Start chạy headless không có `AskUserQuestion`, nên chỉ đo được "câu hỏi nằm trong
  sổ và không phiên nào mở"; nó không tái hiện được việc model chọn hộp thoại. Ghi rõ giới hạn
  này trong `build.sh` của kịch bản và trong sổ bài học.

## Câu hỏi còn mở

Không còn câu hỏi chặn plan. Phase 5 cần một lần giám sát dài mới để đo lại trước khi ước công.
