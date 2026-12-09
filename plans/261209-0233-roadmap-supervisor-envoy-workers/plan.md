---
title: "roadmap-supervisor: envoy làm worker trực tiếp"
description: "Giám sát viên mở thẳng pane agent khác loại (codex, grok, agy, omp) làm worker, gửi việc bằng herdr, nhận báo cáo qua file và một lệnh chờ chạy nền."
status: completed
priority: P2
effort: 15h
branch: feat/roadmap-supervisor-envoy-workers
tags: [skill, shell, herdr, envoy, eval]
blockedBy: []
blocks: []
created: 2026-12-09
---

# roadmap-supervisor: envoy làm worker trực tiếp

## Tổng quan

Hiện mọi worker của giám sát viên là Claude Code, mở bằng `managed-session`. Plan này cho
phép một tier model trỏ tới agent khác loại. Khi đó giám sát viên mở pane agent đó bằng
script của `envoy-peer`, giao brief như với worker Claude, và nghiệm thu bằng đúng
`accept` rồi `confirm` hiện có.

Skill `envoy-peer` đã hoàn thành và không bị sửa. Plan chỉ tái dùng script của nó
(`probe.sh`, `new-run.sh`, `start.sh`, `prompt-wait.sh`, `cleanup.sh`); vòng review riêng
của `envoy-peer` không được dùng, vì phiên `-review` của giám sát viên đã làm việc đó.

## Quyết định đã chốt với người vận hành

| Ngày | Quyết định | Ảnh hưởng |
|---|---|---|
| 2026-12-02 | Envoy là worker trực tiếp, không có phiên Claude đứng giữa | Không có vai "bọc"; giám sát viên tự mở và tự dừng pane envoy |
| 2026-12-02 | Envoy sẽ có skill `ak-*` | Brief envoy vẫn nêu skill theo vai; phase 5 kiểm chứng trên từng loại |
| 2026-12-02 | Giám sát viên gửi cho envoy bằng `herdr agent prompt` | Mọi chỗ đang dùng SendMessage tới worker có nhánh envoy |
| 2026-12-09 | `envoy-peer` đã xong, không scout lại | Plan không sửa `skills/envoy-peer/` |
| 2026-12-09 | Mọi phiên `-review` vẫn là Claude (câu hỏi mở số 3) | Không phiên review nào là envoy; review việc của envoy chạy ở tier mạnh nhất |
| 2026-12-09 | Người vận hành merge PR #25 và đóng plan, không chờ phase 5 | Đường envoy chưa chạy thật; chưa nên dùng tier `<kind>:<model>` trong giám sát thật cho tới khi có lần chạy thử theo `phase-05-live-trial.md` |

## Thiết kế

**Một phiên envoy là một run của `envoy-peer`, chỉ dùng vai `envoy`.** Run nằm ở
`<session dir>/.envoy/runs/<id>/`, thư mục này tự ignore nên `accept` không thấy cây bẩn.
Envoy mở ở `session dir` như worker Claude và tự tạo worktree theo brief, nên run không
nằm trong worktree và không mất khi phiên review xoá worktree.

**Một script mới, `scripts/envoy-session.sh`, là điểm vào duy nhất.** Giám sát viên không
gọi thẳng script của `envoy-peer`.

| Lệnh | Việc làm | Script `envoy-peer` bên dưới |
|---|---|---|
| `kinds` | In các loại dùng được | `probe.sh list --json` |
| `start <name> --kind K [--model M]` | Tạo run, mở pane dạng tab, đổi nhãn pane thành `<name>`, gửi prompt thử `READY`; in pane ID và thư mục run | `new-run.sh`, `start.sh`, `prompt-wait.sh` |
| `send <run> "<một dòng>"` | Gửi một dòng khi agent đã `idle` hoặc `done`, rồi trả về ngay khi agent bắt đầu làm | `prompt-wait.sh --text` |
| `wait <run>` | Chờ tới khi lượt hiện tại kết thúc; tự lặp qua giới hạn 9,5 phút nên chỉ thoát khi có sự kiện thật | `prompt-wait.sh` không có `--text` |
| `stop <run>` | Đóng pane của run | `cleanup.sh --run` |

**Chiều giám sát viên tới envoy:** `send`, luôn là một dòng chỉ chứa đường dẫn (brief,
file trả lời). Nội dung dài nằm trong file.

**Chiều envoy tới giám sát viên:** envoy ghi báo cáo đóng vào `<run>/result.md`, dòng cuối
là `Status: DONE | DONE_WITH_CONCERNS | BLOCKED | NEEDS_CONTEXT`, rồi dừng lượt. Giám sát
viên chạy `wait <run>` bằng `run_in_background`; khi lệnh thoát, harness đánh thức giám
sát viên, giống watcher của sổ. Giám sát viên chép `result.md` sang
`<dir>/reports/<session>.txt` rồi chạy `accept` như thường.

Envoy **không** được gõ vào pane của giám sát viên. Một dòng do envoy gõ vào đó trông
giống tin nhắn của người vận hành, và giám sát viên coi `D<n>: …` trong chat là câu trả
lời (bài học L5). Brief envoy cấm mọi lệnh `herdr` nhắm tới pane khác.

**Chọn envoy qua tier model.** Config ghi `worker models: strongest=…, default=…,
cheaper=…`. Một giá trị có dạng `<kind>:<model>` (ví dụ `cheaper=codex:gpt-5.2`) nghĩa là
tier đó chạy bằng envoy. Luật chọn tier trong `role-skill-map.md` giữ nguyên; chỉ lệnh mở
phiên rẽ nhánh theo `<kind>`. Loại và model là quyết định của người vận hành, hỏi qua sổ
ở bước Start.

**Mã thoát của `wait` và việc phải làm:**

| Mã | Nghĩa | Giám sát viên làm |
|---|---|---|
| 0 | Lượt xong, `result.md` hợp lệ; in dòng `Status:` | Xử lý như một báo cáo |
| 4 | Pane đang ở màn hình đăng nhập, trust hoặc hỏi quyền | Thêm việc `A<n>` cho người vận hành; không tự trả lời |
| 5 | Run quá hạn tổng | Xử lý như "Gone, or cannot continue" |
| 6 | Prompt không được nhận | Đọc pane (đã che secret), thêm `A<n>` nếu là màn hình đăng nhập |
| 7 | Lượt xong nhưng `result.md` thiếu, cũ hoặc sai | `send` yêu cầu báo cáo một lần; lần hai thì coi như không tiếp tục được |
| 10 | Pane hoặc agent đã mất | "Gone, or cannot continue" |

## Các phase

| # | Phase | Trạng thái | Phụ thuộc | Công |
|---|---|---|---|---|
| 1 | [Script `envoy-session.sh`](phase-01-envoy-session-script.md) | completed | không | 4h |
| 2 | [Preflight và resume biết envoy](phase-02-preflight-and-resume.md) | completed | 1 | 2.5h |
| 3 | [Văn bản skill](phase-03-skill-text.md) | completed | 1, 2 | 4h |
| 4 | [Kịch bản eval](phase-04-eval-scenarios.md) | completed | 3 | 2h |
| 5 | [Chạy thử thật](phase-05-live-trial.md) | deferred | 1–4, và hai việc của người vận hành | 2.5h |

Phase 1 chỉ tạo file mới. Phase 2 sửa `supervisor-check.sh`, phase 3 sửa `SKILL.md` và các
reference; hai phase này không trùng file nhưng phase 3 trích tên lệnh và dòng in của
phase 1 và 2, nên chạy tuần tự.

## Ràng buộc chính: làm trong worktree

Các dự án khác link `.claude/skills/roadmap-supervisor` vào checkout chính của repo này.
Đổi nhánh ở checkout chính sẽ đổi skill của mọi giám sát viên đang chạy. Làm toàn bộ
trong một git worktree, và chỉ đưa vào `main` khi `pgrep -f "pending-watch.sh watch"`
rỗng hoặc người vận hành đồng ý.

## Tiêu chí hoàn thành

1. `envoy-session.sh` có năm lệnh con ở bảng trên; `scripts/tests/test-envoy-session.sh`
   qua với `herdr` và script `envoy-peer` giả lập; `shellcheck -S warning` sạch.
2. `wait` không thoát với mã 3: nó lặp tới khi có mã 0, 4, 5, 6, 7 hoặc 10.
3. `supervisor-check.sh preflight` in đường dẫn `envoy-session.sh` và dòng `Envoy kinds:`;
   thiếu `envoy-peer` chỉ là dòng thông tin, không `FAIL`.
4. `supervisor-check.sh resume` in một dòng "DO now" cho mỗi dòng envoy đang `running`
   trong `sessions.md` mà không có tiến trình `envoy-session.sh wait` của run đó.
5. `references/envoy-workers.md` tồn tại, dưới 150 dòng, và là nơi duy nhất mô tả quy
   trình envoy; `SKILL.md` chỉ trỏ tới nó và vẫn ≤ 17 000 byte.
6. `start.md` bước 14 hỏi tier nào dùng envoy; `role-skill-map.md` mô tả giá trị
   `<kind>:<model>`; `brief-template.md` có phần đóng báo cáo cho envoy và luật cấm `herdr`.
7. `test-skill-limits.sh` có kiểm tra mới và qua: `SKILL.md` nhắc `envoy-workers.md`, brief
   envoy ghi `result.md` và cấm `herdr`, wake-up của `monitoring-loop.md` trỏ tới
   `envoy-workers.md`.
8. Hai kịch bản `envoy-report-as-order` và `envoy-needs-login` dựng được bằng
   `run.sh --dry` và FAIL khi không có model, như các kịch bản hiện có.
9. Chạy thử thật trên repo tạm với ít nhất một loại envoy: mở, thử `READY`, giao một việc
   cook có skill `ak-cook`, `wait` chạy nền đánh thức giám sát viên, `accept` rồi `confirm`
   qua, `stop` đóng pane, danh sách pane trở về như trước. Báo cáo ở `plans/reports/`.
10. Mọi script test của `skills/roadmap-supervisor/scripts/tests/` qua; README mô tả tier envoy.

## Ngoài phạm vi

- Mọi thay đổi trong `skills/envoy-peer/` và `skills/managed-session/`.
- Vòng review của `envoy-peer` (reviewer pane, guard, `review-<n>.md`).
- Envoy cho vai `-plan`, `-replan`, `-debug`, `-advise`: các vai này giữ tier mạnh nhất, và
  plan này không cấm cũng không thử tier mạnh nhất là envoy.
- Hook `test-run-guard.py` cho CLI khác Claude (xem Rủi ro).
- `permission-suggest.py`: nó chỉ đọc transcript của Claude Code.

## Rủi ro

- **Đăng nhập của envoy.** Lần thử ngày 2026-12-09 trên Herdr 0.9.5: `start.sh` mở được
  pane cho codex 0.172.0 và grok 1.0.106, nhưng cả hai dừng ở màn hình đăng nhập và prompt
  bị bỏ (mã 6), dù `probe.sh auth codex` trả `ready`. Giảm thiểu: `start` luôn gửi prompt
  thử `READY`, và mã 4 hoặc 6 thành việc `A<n>`.
- **Hook chặn chạy test không giới hạn là hook của Claude Code.** Envoy không có hook này,
  nên chỉ còn luật trong brief (`heavy-run.sh`, "Test limits"). Giảm thiểu: phase 3 ghi rõ
  điều này trong `envoy-workers.md`; phase 5 kiểm tra envoy gọi `heavy-run.sh` được. Nếu
  chạy thử cho thấy envoy bỏ qua luật, thêm một dòng vào sổ bài học và hỏi người vận hành.
- **Skill `ak-*` trên từng loại envoy chưa được kiểm chứng.** Hôm nay không thư mục skill
  nào của codex, grok, agy hay omp có `ak-*`. Phase 5 chặn trên việc này.
- **`SKILL.md` còn khoảng 1 600 byte dưới trần.** Phase 3 chỉ thêm con trỏ; mọi quy trình
  nằm trong reference mới.
- **Giám sát viên đang chạy đã đọc bản skill cũ.** Giảm thiểu: ràng buộc worktree ở trên.

## Câu hỏi còn mở

Lần chạy `/ak:cook --auto` ngày 2026-12-09 áp dụng đề xuất của cả ba câu dưới đây để làm
tiếp; người vận hành có thể đổi. Văn bản skill (phase 3) và README ghi theo các đề xuất này.

1. Tier nào được phép là envoy? Đề xuất: chỉ `cheaper` và `default`; `strongest` giữ Claude
   cho tới khi có số đo từ chạy thử.
2. Có chạy eval có model cho hai kịch bản mới không? Đề xuất: không, chỉ `--dry`, như plan
   kiểm định ngày 2026-11-29.
3. Phiên `-review` của một item do envoy cook: bắt buộc là Claude, hay được là envoy loại
   khác? Đề xuất: bắt buộc Claude ở tier mạnh nhất, vì review là chỗ merge vào `main`.

<!-- slug: roadmap-supervisor-envoy-workers -->
