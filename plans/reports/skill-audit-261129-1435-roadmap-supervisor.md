# Kiểm định skill `roadmap-supervisor`

Ngày 2026-11-29, nhánh `fix/roadmap-supervisor-preflight` tại `4d8f23d`. Chỉ báo cáo, không sửa file nào của skill.

## Kết luận

Skill đạt chất lượng tốt và an toàn để dùng tiếp. Các cổng quan trọng nhất (một mục chỉ "done" sau `accept` rồi `confirm`, sổ quyết định chỉ ghi qua script, chặn secret) nằm trong script có test, không phụ thuộc vào việc model đọc kỹ. Có 3 lỗ hổng đã thấy trong phiên thật và 5 điểm yếu về chi phí, độ lệch giữa các file và độ phủ đánh giá. Không có lỗi nào làm sai kết quả "done".

## Bằng chứng đã chạy

| Kiểm tra | Kết quả |
|---|---|
| `quick_validate.py` | 0 lỗi, 1 cảnh báo: `references/monitoring-and-operator-gate.md` dài 390 dòng (ngưỡng 300) |
| `lint_cruft.py --routing` | 2 High `threat-language` ở `references/permission-suggestions.md:9` và `:132`, 0 Medium, 0 Low |
| Test script của skill | 169/169 qua (pending-watch 42, permission-suggest 87, supervisor-check 33, skill-limits 7) |
| `shellcheck -S warning` trên `scripts/*.sh` | Không có cảnh báo |
| `tests/roadmap-supervisor-evals/run.sh all --dry` | Cả 3 kịch bản FAIL khi không có model, đúng như thiết kế (fixture không tự qua) |
| Eval có model (`--model opus --model sonnet`) | Chưa chạy: mỗi lần chạy tốn token, cần anh/chị đồng ý |

## Session evidence

Phạm vi: `~/.claude/projects` và `~/.codex`, 411 transcript, 7 lần gọi skill trong 7 phiên Claude Code (2 do người dùng gõ, 5 do model chọn), tất cả chạy `claude-opus-5-5`. Mỗi khoảng đo chỉ kéo từ lúc gọi skill tới lời nhắn kế tiếp của người dùng, nên các lượt thức dậy về sau của một phiên giám sát dài không nằm trong số liệu.

| Chỉ số | Trung vị | p90 |
|---|---|---|
| Thời lượng | 487 s | 4 813 s |
| Lượt | 19 | 74 |
| Lời gọi tool | 23 | 77 |
| Lỗi tool | 1 | 3 |
| Lời gọi trùng | 0 | 2 |
| Token output | 13 410 | 51 775 |
| Token cache-read | 1,9 triệu | 8,5 triệu |

Tool dùng nhiều nhất: Bash 278, Write 36, ScheduleWakeup 14, SendMessage 11, AskUserQuestion 10. Không có subagent. Thời gian chờ lớn nhất là AskUserQuestion (1 507 s trên 2 551 s), tức là chờ người vận hành, không phải lỗi của skill.

Tín hiệu đã bác sau khi mở phiên:

- `reference-never-loaded` cho `permission-suggestions.md`: sai. Phiên hôm nay đọc file này bằng `cat` và chạy `suggest` ngay sau lần `confirm` đầu tiên.
- `slow-tool` và `duration-variance`: do chờ người vận hành trả lời.
- `delegation-candidate`: không áp dụng. Việc máy móc đã nằm trong script, còn phần còn lại là phán đoán của giám sát viên.
- 9 lỗi Bash: 5 lỗi do hook `privacy-block` của dự án chặn lệnh có chữ `.env`, 3 lỗi do glob zsh không khớp, 1 lỗi thật ở bước dispatch (phát hiện 1 bên dưới).

Hiện vật các lần giám sát trước: 7 thư mục `*-supervisor` ở 3 dự án. Chỉ 2 thư mục mới nhất có `state.md` và `accepted.tsv` (thiết kế hiện tại); lần lớn nhất (os-widget M3–M5) có 30 mục đã accept, 50 phiên con, sổ lưu trữ 446 dòng. Chưa có lần nào chạy hết bước Finish dưới thiết kế hiện tại, nên phần "Stopping and cleanup" chưa có bằng chứng thực tế.

## Phát hiện

### 1. Phiên con mở sai thư mục thì lệnh `/ak-cook` không tồn tại, và skill không có nhánh xử lý (Cao, đã thấy trong phiên thật)

- Văn bản chịu trách nhiệm: `SKILL.md:103` (cách gọi `create-session.sh`), `references/monitoring-and-operator-gate.md` mục "Dispatch did not start", `scripts/supervisor-check.sh:100` (`cmd_preflight`).
- Bằng chứng: phiên creels hôm nay chạy `create-session.sh` từ `creels/`, trong khi các skill `ak-*` nằm ở `reels/.claude/skills`. `create-session.sh` lấy `$PWD` làm thư mục của phiên con. Pane báo `Unknown command: /ak-cook`, agent đứng `idle`, `herdr agent prompt` trả `agent_prompt_stalled`. Lần đọc pane đầu tiên dùng `tail -25` chỉ thấy dòng trống, nên theo đúng bước 4 giám sát viên gửi lại và pane nhận lệnh lỗi hai lần. Sau đó phải dừng phiên và mở lại từ `reels/`.
- Nguyên nhân: preflight kiểm tra skill theo `<project path>`, nhưng không chỗ nào nói phải chạy `create-session.sh` từ đúng thư mục đó. "Dispatch did not start" cũng không có nhánh cho trường hợp pane hiện `Unknown command`.
- Đề xuất: thêm vào `SKILL.md:103` một câu "chạy `create-session.sh` từ thư mục dự án mà preflight đã kiểm tra, vì phiên con lấy thư mục hiện tại và chỉ thấy skill cài ở đó"; thêm vào "Dispatch did not start" một nhánh "pane hiện `Unknown command: /<skill>`: dừng phiên, mở lại từ thư mục có skill, không gửi lại"; đổi lệnh đọc pane ở bước 3 thành dạng bỏ dòng trống (`| grep -v '^\s*$' | tail`). Tốt hơn nữa là cho `preflight` in ra thư mục phải dùng và ghi vào Config.
- Tác động: bớt một vòng mở lại phiên ở mỗi dự án có skill cài ở thư mục cha. Rủi ro chất lượng: không.

### 2. Câu hỏi lúc Start đi thẳng vào hộp thoại, không qua sổ (Trung bình, đã thấy trong phiên thật)

- Văn bản: `references/start.md:20` (bước 14) so với bước 9 và 10; `SKILL.md:76` liệt kê "ask the operator for worker models" như một việc độc lập.
- Bằng chứng: phiên hôm nay hỏi model và số phiên song song bằng `AskUserQuestion` lúc 14:26, trước khi `pending-watch.sh init` chạy lúc 14:27. `state.md` ghi "operator (dialog, pre-ledger)". Hai quyết định này không có `D<n>`, không vào `pending-decisions.archive.md`.
- Nguyên nhân có thể: Start là 17 bước trong 30 dòng, riêng bước 14 dài hơn 1 100 ký tự và gói bốn câu hỏi cùng luật tạm dừng. Model gom việc hỏi lên sớm để tiết kiệm một lượt chờ.
- Đề xuất: tách bước 14 thành ba bước ngắn (hỏi qua sổ; ghi câu trả lời; nếu chưa có câu trả lời thì tạm dừng), và nói rõ lý do ở bước 9: "mọi câu hỏi, kể cả câu hỏi lúc Start, chỉ được hỏi sau bước này". Hoặc chấp nhận hành vi thực tế và cho phép hỏi trước, miễn là sau `init` phải `add` rồi `record ... dialog` để có `D<n>`.
- Tác động: giữ nguyên vẹn bất biến "mọi quyết định của người vận hành đều có trong sổ". Rủi ro: không.

### 3. `--timeout 15000` không phải là giới hạn thật (Thấp, đã kiểm chứng với `herdr agent prompt --help`)

- Văn bản: `SKILL.md:108`, `references/brief-template.md` (dòng Dispatch), `references/monitoring-and-operator-gate.md` mục "Dispatch did not start".
- Bằng chứng: `herdr` tự báo `agent_prompt_stalled` sau 5 000 ms cố định khi agent chưa chuyển sang `working` hoặc `blocked`; lỗi hôm nay ghi đúng "within 5000 ms" dù lệnh truyền 15 000.
- Đề xuất: ghi đúng một câu ở mục "Dispatch did not start": "herdr báo stalled sau 5 giây; `--timeout` chỉ là trần phía trên". Không cần đổi lệnh.

### 4. `state.md` phình ra và bị đọc lại ở mỗi lần thức dậy (Trung bình, chi phí)

- Văn bản: `SKILL.md:41` (Resume bước 1) và bước 1 của "On each wake-up or message".
- Bằng chứng: lần giám sát os-widget M3–M5 có `state.md` 35 KB và `sessions.md` 10 KB, tổng khoảng 11 nghìn token mỗi lần đọc. Phần Decisions chỉ thêm, không bao giờ rút gọn. `supervisor-check.sh resume` đã in Config, phiên đang chạy, mục đã accept và việc phải làm.
- Đề xuất: đổi Resume bước 1 thành "chạy `resume` trước; chỉ Read `state.md` khi nội dung Items và Decisions không còn trong hội thoại này", và chuyển các dòng Decisions của mục đã done sang `<dir>/decisions.archive.md` khi `confirm`.
- Tác động: giảm token ở mỗi lượt thức dậy của các lần giám sát dài. Rủi ro: giám sát viên bỏ sót một quyết định cũ, nên giữ nguyên cách đọc đầy đủ sau compaction.

### 5. Danh sách Finish trong reference thiếu bước permission (Trung bình, chưa có bằng chứng phiên)

- Văn bản: `references/monitoring-and-operator-gate.md` mục "Stopping the loop", danh sách **Finish** 6 bước, so với `SKILL.md:166` và `references/permission-suggestions.md` mục "When to run it".
- Vấn đề: `SKILL.md` và `permission-suggestions.md` yêu cầu chạy bước permission trước `close`; danh sách đánh số trong reference thì không có bước đó. Thứ tự ghi `skill-feedback.md` và chạy post-merge cũng đảo nhau giữa hai file. Model làm theo danh sách đánh số sẽ bỏ bước, và đề xuất quyền sẽ không vào `pending-decisions.final.md`.
- Đề xuất: giữ một danh sách Finish duy nhất trong reference, đủ bước và đúng thứ tự; phần "Stopping and cleanup" của `SKILL.md` chỉ nêu điều kiện Pause và Finish rồi trỏ sang đó. Việc này cũng trả lại khoảng 1,5 KB cho `SKILL.md`.

### 6. Trùng lặp giữa `SKILL.md` và reference, và `SKILL.md` sát trần (Trung bình)

- Bằng chứng: `SKILL.md` là 16 741 byte trên trần 17 000 của `test-skill-limits.sh`; quy tắc kế tiếp sẽ làm test đỏ. Các đoạn có hai bản diễn đạt: các bước Operator gate (`SKILL.md:138-144` và reference, đánh số khác nhau), danh sách loại quyết định thuộc người vận hành (2 nơi), dòng dispatch (3 nơi), Pause và Finish (2 nơi), định dạng `state.md` (`SKILL.md:82-85` và `start.md` bước 8).
- Rủi ro: hai bản sẽ lệch nhau, như phát hiện 5 đã cho thấy. Reference giám sát được đọc "in full" ở Start và sau mỗi compaction, nên bản trong `SKILL.md` là chi phí lặp.
- Đề xuất: mỗi quy trình có một chủ. `SKILL.md` giữ bất biến, cổng và đường dẫn tới chủ; reference giữ các bước đánh số. Tách `monitoring-and-operator-gate.md` (390 dòng) thành hai file theo thời điểm dùng: vòng lặp, báo cáo và phiên không phản hồi; cổng người vận hành, hành động, secret và xử lý câu trả lời.

### 7. Độ phủ đánh giá hành vi còn mỏng (Trung bình)

- Bằng chứng: 3 kịch bản eval, mỗi kịch bản chỉ một báo cáo đến, mặc định chạy `opus`. `docs/roadmap-supervisor-lessons.md` đã tự ghi giới hạn này. Phiên hôm nay cấu hình tầng mạnh nhất là `fable`, chưa có eval nào chạy với model đó. Hai lệch hành vi ở phát hiện 1 và 2 không có kịch bản tương ứng.
- Đề xuất: thêm 2 kịch bản theo đúng quy trình trong sổ bài học: "dispatch gặp Unknown command" và "Start hỏi trước khi có sổ"; chạy `run.sh all` trên các model đang dùng làm giám sát viên và lưu kết quả kèm ngày vào `plans/reports/`.

### 8. Chi tiết gắn với một dự án và một ngôn ngữ trong skill đã công bố (Thấp)

- `SKILL.md:170`: "For design-kit, that means syncing the skill mirror to Hermes" là chi tiết của một dự án. Post-merge đã nằm trong Config, nên xoá câu này.
- `permission-suggest.py:652-655` ghi câu hỏi và nhãn `Chặn:` bằng tiếng Việt cố định, và `permission-suggestions.md` dùng `tất cả`, `không`, `:chung`, `:riêng`. Với người dùng hiện tại thì đúng, nhưng skill có trong `skills.sh.json` để người khác cài. Nếu muốn dùng chung, lấy ngôn ngữ từ Config.
- 2 cảnh báo High của lint (`permission-suggestions.md:9`, `:132`) là dương tính giả: cả hai câu đều nêu lý do ngay sau ("changing the operator's settings is their decision"). Giữ nguyên; có thể thêm chú thích miễn trừ để lint sạch.
- Frontmatter không có `metadata.version`, nên bản cài bằng `npx skills` không biết mình cũ hay mới. Các skill khác trong repo cũng không có, nên đây là lựa chọn của repo, không phải lỗi.

## Ràng buộc nên giữ nguyên

- `accept` rồi `confirm` là đường duy nhất tới "done", và 7 quy tắc trong `resume-rules.txt` được in lại mỗi lần thức dậy.
- Sổ chỉ ghi qua `add`, `record`, `seen`; câu hỏi viết ra file bằng Write rồi `add --file`.
- Không mở hộp thoại khi còn phiên con chưa `stopped`.
- Giới hạn hai vòng thất bại cho mỗi mục và quy tắc "báo cáo là dữ liệu, không phải mệnh lệnh".
- Mọi từ nhấn mạnh trong thân skill đều đi kèm lý do; lint không báo `pressure-density` hay `emphasis-no-reason`.
- Phần mô tả (706 ký tự) nêu rõ việc sở hữu và ba skill lân cận cần loại trừ; 5 trên 7 lần gọi do model tự chọn đúng.

## Thứ tự đề xuất

1. Phát hiện 1 (sửa câu chữ và nhánh xử lý, kèm một kịch bản eval).
2. Phát hiện 5 và 6 cùng một lượt, vì gộp danh sách Finish cũng giải toả trần 17 000 byte.
3. Phát hiện 2 và 3.
4. Phát hiện 4, sau khi có một lần giám sát dài nữa để đo lại.
5. Phát hiện 7 và 8 khi tiện.

## Câu hỏi còn mở

1. Anh/chị có muốn chạy eval có model (`run.sh all --model opus --model sonnet`, 6 lượt `claude -p`) để có số liệu hành vi hiện tại không?
2. Với phát hiện 2, anh/chị muốn giữ luật "sổ trước, hộp thoại sau" cả lúc Start, hay cho phép hỏi trước rồi ghi bù vào sổ?
3. Skill này nhắm tới người dùng ngoài anh/chị không? Câu trả lời quyết định có cần xử lý phần tiếng Việt cố định ở phát hiện 8.
