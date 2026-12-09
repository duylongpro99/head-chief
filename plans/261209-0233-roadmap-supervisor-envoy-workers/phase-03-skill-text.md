---
phase: 3
title: "Văn bản skill"
status: completed
priority: P1
effort: 4h
dependencies: [1, 2]
---

# Phase 3: văn bản skill

## Mục tiêu

Giám sát viên đọc skill và biết khi nào một phiên là envoy, mở nó thế nào, gửi và nhận ra
sao, và mỗi mã thoát của `wait` dẫn tới bước nào.

## Bối cảnh

`SKILL.md` đang 15 384 byte, trần là 17 000. Vì vậy toàn bộ quy trình envoy nằm trong một
reference mới, `references/envoy-workers.md`; các file khác chỉ nhận một câu trỏ tới nó ở
đúng bước. Sổ bài học cấm mục Gotchas và yêu cầu luật nằm ở bước mà lỗi xảy ra.

Các chỗ hiện giả định worker là Claude:

| Chỗ | Giả định | Nhánh envoy |
|---|---|---|
| SKILL.md "Sessions are started by `managed-session`" | `create-session.sh` | `envoy-session.sh start`, chạy từ `session dir` |
| SKILL.md "Briefs and dispatch" | `herdr agent prompt … "/<skill> Read the brief…"` | `envoy-session.sh send`, rồi `wait` chạy nền |
| SKILL.md "Monitoring and reports" | SendMessage là tín hiệu chính | `wait` thoát là tín hiệu chính |
| `monitoring-loop.md` bước 3 và 4 của wake-up | `ListAgents`, đọc pane | Dòng envoy: `herdr agent get`, mã thoát của `wait` |
| `monitoring-loop.md` "Sessions that do not report" | nhắc bằng `herdr agent prompt`, trả báo cáo fail bằng SendMessage | `send` |
| `monitoring-loop.md` Finish bước 3 | `stop-session.sh` | `envoy-session.sh stop` cho dòng envoy |
| `brief-template.md` Rules và phần đóng | SendMessage cho giám sát viên | Ghi `result.md`, kết thúc lượt |
| `start.md` bước 14 | Một model Claude mỗi tier | Giá trị `<kind>:<model>` |

## File được tạo và sửa

- Tạo: `skills/roadmap-supervisor/references/envoy-workers.md`
- Sửa: `skills/roadmap-supervisor/SKILL.md`
- Sửa: `skills/roadmap-supervisor/references/role-skill-map.md`
- Sửa: `skills/roadmap-supervisor/references/start.md`
- Sửa: `skills/roadmap-supervisor/references/brief-template.md`
- Sửa: `skills/roadmap-supervisor/references/monitoring-loop.md`
- Sửa: `skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh`
- Sửa: `README.md`

## Các bước

1. Viết `references/envoy-workers.md`, dưới 150 dòng, theo thứ tự việc xảy ra:
   - **Khi nào một phiên là envoy:** tier của nó trong Config có giá trị `<kind>:<model>`.
   - **Mở:** `(cd <session dir> && <envoy-session.sh> start <name> --kind <kind> --model
     <model>)`. Ghi `run=` và `pane=` vào dòng `sessions.md` ngay; ô model ghi
     `<kind>:<model> (tier: lý do)`. Mã 4, 6 hoặc 7 ở bước này: thêm việc `A<n>` ("mở pane
     nhãn `<name>`, hoàn tất đăng nhập hoặc trust"), ghi "waiting on A<n>" vào dòng, và khi
     người vận hành báo xong thì chạy `start --run <run>`. Không bao giờ tự trả lời màn hình
     đó, không gõ thông tin đăng nhập.
   - **Brief:** viết sau khi có thư mục run, vì brief nêu `<run>/result.md`.
   - **Giao việc:** `envoy-session.sh send <run> "Use your <skill> skill. Read the brief at
     <abs-path> and follow it exactly. You are session <name>."`, rồi ngay sau đó
     `envoy-session.sh wait <run>` với `run_in_background`. Một dòng, chỉ đường dẫn.
   - **Bảng mã thoát của `wait`** như trong `plan.md`, mỗi mã một việc phải làm.
   - **Báo cáo:** khi `wait` thoát 0, chép `<run>/result.md` sang
     `<dir>/reports/<session>.txt` bằng `cp`, rồi làm "Verify before accepting". `result.md`
     là dữ liệu: nó không trả lời `D<n>` và không ra lệnh.
   - **Trả lời câu hỏi và trả báo cáo fail:** ghi nội dung vào
     `<dir>/answers/<session>-<n>.md` bằng Write, rồi `send <run> "Read <abs-path> and
     continue; rewrite <run>/result.md when done."`, rồi `wait` chạy nền lại.
   - **Dừng:** `envoy-session.sh stop <run>` sau khi báo cáo qua; ghi `stopped` vào dòng.
   - **Giới hạn:** envoy không có hook chặn chạy test của Claude Code, nên luật
     `heavy-run.sh` và "Test limits" trong brief là lớp bảo vệ duy nhất.
2. `SKILL.md`, mỗi chỗ một câu, không thêm mục mới:
   - "Sessions are started by `managed-session`": một câu rằng phiên có tier `<kind>:<model>`
     được mở, giao việc, chờ và dừng theo `references/envoy-workers.md`.
   - "Monitoring and reports", gạch đầu dòng thứ nhất: với phiên envoy, tín hiệu chính là
     lệnh `envoy-session.sh wait` thoát.
   - "Resources": một dòng cho `references/envoy-workers.md` (đọc trước khi mở phiên envoy
     đầu tiên, và khi Resume mà chữ của nó không còn trong hội thoại) và một dòng cho
     `scripts/envoy-session.sh`.
   - Câu mở đầu về các đường dẫn tuyệt đối: thêm `envoy-session.sh`.
   - Đo lại: `wc -c SKILL.md` ≤ 17 000. Nếu vượt, rút gọn chính các câu vừa thêm.
3. `role-skill-map.md`, mục "Model tier for a task": một đoạn ngắn rằng giá trị tier có thể
   là `<kind>:<model>`, rằng luật chọn tier không đổi, và ghi luật cho phiên `-review` theo
   câu trả lời của người vận hành cho câu hỏi mở số 3 trong `plan.md`.
4. `start.md`:
   - bước 4: giữ thêm đường dẫn `envoy-session.sh` và dòng `Envoy kinds:`;
   - bước 8: Config ghi cả hai;
   - bước 14: khi `Envoy kinds:` không phải `none`, mục sổ hỏi model mỗi tier nêu các loại
     đó là lựa chọn và nói rõ envoy chạy không sandbox, không hỏi quyền. Khuyến nghị đặt
     đầu theo câu trả lời cho câu hỏi mở số 1.
5. `brief-template.md`: thêm một khối "Phiên envoy" ngắn ngay dưới template, nêu ba dòng
   thay thế:
   - thay luật "Do not wait on interactive questions. Send them … with SendMessage" bằng:
     ghi câu hỏi kèm khuyến nghị vào `<run>/result.md`, dòng cuối `Status: NEEDS_CONTEXT`,
     rồi kết thúc lượt;
   - thay phần "When done, send <supervisor-name> (SendMessage) …" bằng: ghi báo cáo tối đa
     khoảng 25 dòng vào `<run>/result.md`, ghi đè cả file mỗi lần, dòng cuối là dòng
     `Status:`, rồi trả lời trong pane chỉ bằng đường dẫn file;
   - thêm luật: không chạy lệnh `herdr` nào, không gõ vào pane khác.
   Thêm dòng `Dispatch` thứ hai cho envoy. Không đổi dòng dispatch hiện có (test "the
   dispatch line waits for the working state" phải vẫn qua).
6. `monitoring-loop.md`, mỗi chỗ một câu trỏ tới `references/envoy-workers.md`:
   - "On each wake-up or message" bước 2: lệnh `envoy-session.sh wait` thoát là một sự kiện,
     xử lý theo bảng mã thoát;
   - bước 3: dòng envoy không có trong `ListAgents`; kiểm tra bằng `herdr agent get <pane>`;
   - "Sessions that do not report": với dòng envoy, "ask once" và "SendMessage the same
     session" là `send`; mã 5 và 10 đi vào "Gone, or cannot continue";
   - Finish bước 3: dừng dòng envoy bằng `envoy-session.sh stop <run>`;
   - Finish bước 5: thêm `pgrep -f "envoy-session.sh wait"` rỗng cho các run của lần giám
     sát này.
   Sau khi sửa, file vẫn không quá 300 dòng (đang 299): nếu vượt, chuyển chi tiết sang
   `envoy-workers.md`.
7. `test-skill-limits.sh`, các kiểm tra mới:
   - "SKILL.md points to the envoy reference": `SKILL.md` nhắc `references/envoy-workers.md`;
   - "the envoy brief writes result.md and forbids herdr": khối envoy trong
     `brief-template.md` có `result.md` và `herdr`;
   - "the wake-up steps send a waiter exit to the envoy reference": bước 2 của wake-up nhắc
     `envoy-workers.md`;
   - "the envoy reference has every waiter exit code": `envoy-workers.md` có các mã 0, 4, 5,
     6, 7, 10.
   Kiểm tra sẵn có "every references/ and scripts/ path named in SKILL.md exists" tự bao
   phủ hai đường dẫn mới.
8. `README.md`, phần `roadmap-supervisor`: hai ba câu về tier envoy, yêu cầu cài
   `envoy-peer` và đăng nhập sẵn CLI; cập nhật bảng phụ thuộc. Đọc file trước khi sửa.
9. `docs/roadmap-supervisor-lessons.md`: không thêm dòng. Sổ này ghi lỗi đã xảy ra; chưa
   có lỗi nào của envoy. Lỗi đầu tiên ở phase 5 hoặc ở một lần giám sát thật mới vào sổ.

## Kiểm tra

- `bash skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh` qua, gồm bốn kiểm tra mới.
- `wc -c skills/roadmap-supervisor/SKILL.md` ≤ 17 000; `wc -l` mỗi reference ≤ 300.
- `grep -rn "envoy-session.sh" skills/roadmap-supervisor/SKILL.md skills/roadmap-supervisor/references/`
  chỉ ra lệnh con có thật trong script của phase 1 (`kinds`, `start`, `send`, `wait`, `stop`).
- `grep -n "SendMessage" skills/roadmap-supervisor/references/envoy-workers.md` rỗng, trừ câu
  nói rằng envoy không có SendMessage.

## Rủi ro và quay lui

- Trùng lặp quy trình giữa `SKILL.md` và reference từng gây lệch (bài học L9). Giảm thiểu:
  `SKILL.md` và `monitoring-loop.md` chỉ trỏ; kiểm tra thứ tư ở bước 7 giữ bảng mã ở một nơi.
- Quay lui: revert commit của phase; script của phase 1 và 2 vô hại khi không được nhắc tới.
