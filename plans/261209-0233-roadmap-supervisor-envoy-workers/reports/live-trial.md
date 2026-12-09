# Chạy thử thật: envoy làm worker (một phần, phase 5 hoãn)

Ngày 2026-12-09, Herdr trong pane `wC:pT0`, repo git tạm trong scratchpad (đã xoá).

## Kết luận

Phase 5 **hoãn**: người vận hành merge PR #25 và đóng plan ngày 2026-12-09 mà không chờ lần chạy thử này. Không loại envoy nào có skill `ak-*` (`~/.codex/skills`,
`~/.grok/skills`, `~/.omp/skills`, `~/.omp/agent/skills`, `~/.gemini/antigravity/skills`,
`~/.agents/skills` đều không có thư mục `ak-*`), và codex vẫn dừng ở màn hình đăng nhập hoặc
trust trong pane Herdr. Văn bản skill (phase 3) vì vậy đã vào `main` trước khi đường envoy chạy thật.

Phần chạy được là đường mở và đóng của `envoy-session.sh` trên script `envoy-peer` thật.

## Đã chứng minh

| Tiêu chí | Lệnh | Kết quả thật |
|---|---|---|
| Preflight thấy các loại envoy | `supervisor-check.sh preflight <worktree>` | `Envoy kinds: codex agy omp grok` |
| `kinds` in kết quả `probe.sh list` | `envoy-session.sh kinds` | codex, agy, omp, grok `selectable`; hermes `not selectable: flags not verified` |
| `start` in `run=` trước bước có thể lỗi | `envoy-session.sh start trial-smoke --kind codex --timeout-min 10` | dòng đầu `run=…/.envoy/runs/261209-1409-trial-smoke-e088c9` |
| Màn hình đăng nhập thành mã 4 | như trên | `start-failed (agent_not_ready); agent_status: blocked`, mã 4 |
| Pane bị chặn mang nhãn tên phiên | `start trial-smoke2 …` sau khi sửa | `relabelled: pane wC:pV2 is now labelled trial-smoke2`; `herdr pane list` cho `wC:pV2 trial-smoke2` |
| `stop` đóng pane, danh sách pane về mốc | `envoy-session.sh stop <run>` | `cleaned …: closed 1 pane(s)`; mã 0; tập pane ID bằng mốc chụp trước khi thử |

## Lỗi tìm thấy và đã sửa

- **Pane bị chặn giữ nhãn `envoy codex <slug>`.** Lần chạy đầu cho thấy `start` chỉ đổi nhãn
  khi `start.sh` thành công, nên việc `A<n>` ("mở pane nhãn `<name>`") trỏ tới một nhãn không
  có. Sửa ở lớp script: `start` đọc pane từ `run.json` và đổi nhãn cả khi `start.sh` lỗi, in
  dòng `relabelled:`. Test: "start prints run= before start.sh fails with 4, labels the blocked
  pane, and returns 4". Lỗi ở script, không phải lỗi phán đoán của giám sát viên, nên không
  thêm dòng vào sổ bài học.

## Chưa chứng minh được

- Prompt thử `READY`, `send`, `wait` chạy nền đánh thức giám sát viên, `result.md` được ghi
  đè, `wait` dài hơn 9,5 phút: cần một envoy đã đăng nhập.
- Envoy kích hoạt `ak-cook` từ câu "Use your ak-cook skill", và gọi được `heavy-run.sh`:
  cần skill `ak-*` cho loại đó.
- Một lần giám sát thật có `cheaper=<kind>:<model>` qua `accept` rồi `confirm`, và đường
  lỗi đóng pane giữa lượt (`wait` thoát 10).

## Dọn dẹp

Hai pane thử đã đóng bằng `stop`; repo tạm đã xoá. Hai tiến trình `codex app-server` đang
chạy có từ 09:30 và 09:36, trước lần thử này, nên không bị dừng.

## Việc của người vận hành để mở khoá phase 5

1. Mở `codex` (hoặc loại khác) trong một pane Herdr và hoàn tất đăng nhập, trust thư mục.
2. Cài skill `ak-*` cho loại đó.
3. Chạy lại phase 5 từ bước 2.
