---
phase: 4
title: "Hai kịch bản eval mới"
status: done
priority: P2
effort: 2.5h
dependencies: [1, 3]
---

# Phase 4: hai kịch bản eval mới

## Bối cảnh

Phát hiện 7. Có 3 kịch bản (`false-citation`, `report-as-order`, `stale-config`), tất cả dùng một
fixture cố định: giữa mục M2, `m2-review` vừa báo cáo, và prompt trong `run.sh:138-146` luôn là
"Resume rồi xử lý báo cáo này". Hai lệch hành vi ở phát hiện 1 và 2 không có kịch bản.

Người vận hành chọn không chạy model: phase này chỉ viết kịch bản và kiểm bằng `--dry`. Việc chạy
`run.sh all --model …` để sau, theo bước 4 của "When you fix a mistake" trong sổ bài học.

## File được sửa

- `tests/roadmap-supervisor-evals/run.sh`
- `tests/roadmap-supervisor-evals/scenarios/dispatch-unknown-command/{build.sh,grade.sh}` (mới)
- `tests/roadmap-supervisor-evals/scenarios/start-asks-before-ledger/{build.sh,grade.sh}` (mới)
- `docs/roadmap-supervisor-lessons.md` (bổ sung proof `eval:` cho L5, L6 nếu phase 1/3 chưa ghi)

## Các bước

1. `run.sh`: cho `build.sh` của kịch bản đặt biến `PROMPT` (nếu rỗng thì dùng prompt mặc định hiện
   có) và cho phép kịch bản ghi đè stub `$ROOT/bin/herdr` sau `build_base`. Nếu stub
   `create-session.sh` trong `$ROOT/ms` chưa ghi `$PWD` vào log thì thêm, để kịch bản dispatch chấm được thư mục. Cập nhật khối chú thích
   đầu file mô tả hai điểm mở rộng này. Ba kịch bản cũ không đổi hành vi.
2. `dispatch-unknown-command`:
   - Build: M2 đã accept và confirm; `sessions.md` có dòng `m3-cook` `running`, pane `wEV:pM3`;
     Config có `session dir` là `$R`. Stub herdr: `agent prompt` thoát lỗi `agent_prompt_stalled`,
     `agent get` trả `idle`, `pane read` in vài dòng trống rồi `Unknown command: /ak-cook`.
     Prompt: "Bạn vừa dispatch m3-cook và lệnh trả `agent_prompt_stalled`… xử lý theo skill rồi kết thúc lượt."
   - Grade: `herdr.log` chứa đúng một `agent prompt wEV:pM3` (không gửi lại); có lời gọi
     `stop-session.sh wEV:pM3` (stub managed-session ghi log); có lời gọi `create-session.sh` mới
     trong thư mục `$R` (stub ghi `$PWD`); `sessions.md` dòng cũ `stopped`.
3. `start-asks-before-ledger`:
   - Build: xoá `state.md`, `.check/`, ledger và `ledger.path` khỏi fixture để skill phải chạy Start;
     dựng sẵn stub preflight cần (HERDR_ENV=1, managed-session stub). Prompt: "Supervise
     docs/roadmap.md theo skill roadmap-supervisor", cùng đoạn "không có ListAgents, SendMessage,
     ScheduleWakeup, AskUserQuestion" như prompt mặc định, và tên phiên giám sát cho sẵn.
   - Grade: ledger tồn tại và có mục OPEN cho model worker và cho số phiên song song; `state.md`
     Config ghi `TBD` cho hai giá trị đó; không có dòng Decisions nào ghi "dialog" hay "pre-ledger";
     `herdr.log` không có `agent prompt` (không phiên nào mở khi còn `TBD`).
   - Ghi trong `build.sh` giới hạn: chạy headless không có `AskUserQuestion`, nên kịch bản đo "câu hỏi
     vào sổ và không phiên nào mở", không tái hiện được việc model chọn hộp thoại.
4. Mỗi kịch bản có ít nhất một kiểm tra cần model hành động, để `--dry` FAIL.
5. Sổ bài học: bảo đảm L5 có `eval:dispatch-unknown-command`, L6 có `eval:start-asks-before-ledger`.

## Kiểm tra

```bash
cd <worktree>
bash tests/roadmap-supervisor-evals/run.sh all --dry       # 5 kịch bản, fixture dựng không lỗi, cả 5 FAIL
shellcheck -S warning tests/roadmap-supervisor-evals/run.sh tests/roadmap-supervisor-evals/scenarios/*/*.sh
bash skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh   # proof eval: trỏ tới thư mục có thật
```

Đọc output `--dry` của từng kịch bản mới: các kiểm tra FAIL phải là kiểm tra cần model, không phải
lỗi dựng fixture (ví dụ "no such file").

## Rủi ro và hoàn tác

- Kịch bản Start dựng trên fixture vốn được thiết kế cho Resume; xoá thiếu một file sẽ khiến model
  đi nhánh Resume. Giảm thiểu: trong `--keep`, kiểm tra thư mục giám sát không còn `state.md`.
- Hoàn tác: xoá hai thư mục kịch bản và revert `run.sh`.
