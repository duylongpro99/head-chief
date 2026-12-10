# Chạy thử trên repo tạm

Chạy ngày 2026-12-09 với `ak` thật, trên repo git tạm `trialproj`. Repo có hook
`secrets-inject.cjs` (copy từ head-chief), marker `.agentkit/ownership.json`, và `.env` chứa
`API_TOKEN` với giá trị giả. Worker là `claude -p --model haiku` chạy trong thư mục cần thử,
vì hook dùng `cwd` của session. Báo cáo chỉ có tên ref và kết quả, không có giá trị.

## Kết quả

| Bước | Kết quả |
|---|---|
| 2. Preflight `--secrets 'TRIALPROJ_API_TOKEN'` trước khi import | FAIL đúng như dự kiến: `refs: TRIALPROJ_API_TOKEN MISSING`; hook, AK project và pin `ok` |
| 3. `import-env --dry-run` rồi import với tên đã đổi (lệnh ở bước 7 của start.md) | PASS: dry-run báo 1 key; import 1 key dưới tên `TRIALPROJ_API_TOKEN`; file tạm đã bị xoá; `.env` không đổi (md5 trước và sau giống nhau) |
| 4. `grant-script --ttl 1h`, người vận hành chạy `grant-secrets.sh` | PASS: file mode 700, gồm `cd <repo>` và một dòng grant; grant ghi vào slot `repo:<git dir>` |
| 5. Preflight `--secrets` | PASS ở khối Secrets (`refs: TRIALPROJ_API_TOKEN ok`). FAIL duy nhất là managed-session chưa cài trong repo tạm, không liên quan |
| 6a. Worker trong checkout chính | PASS: `1/1 passed` |
| 6b. Worker `cd` vào worktree nằm **trong** checkout chính | PASS: `1/1 passed`; ak đi ngược lên cây thư mục và dùng slot của checkout chính |
| 6c. Worker có `cwd` là worktree **anh em** (có `.claude`, chưa có marker) | Bị từ chối đúng như dự kiến: `SECRETS BLOCK: ... needs approval`, audit ghi slot `default` |
| 6d. Cùng worktree sau `supervisor-check.sh secrets-marker` | PASS: `1/1 passed`, không cần duyệt lại; audit ghi `allow` dưới đường dẫn của worktree |
| 7. `ak secrets audit --secret TRIALPROJ_API_TOKEN` | PASS: 5 dòng `allow` (4 ở `trialproj`, 1 ở `trialproj-wt`) và 1 dòng `deny` ở `default`. Mỗi dòng có các trường `at, decision, project, context, purpose, errorCode, fingerprint` |
| 8. `secret-scan.sh` trên báo cáo này | Không có hit |
| 9. Dọn dẹp | Đã revoke và xoá ref; đã xoá cả hai worktree và repo; `ak secrets list` trả `[]`, `ak secrets grants` có 0 grant |

## Phát hiện mới: hook hỏi trước mỗi lệnh có secret

Khi đã thay giá trị vào lệnh, hook trả `permissionDecision: "ask"`, trừ khi môi trường có
`AGENTKIT_SECRETS_INJECT_AUTO_ALLOW=1`. Lần chạy đầu không có biến này, và `claude -p` dừng
với "Hook PreToolUse:Bash asked for confirmation". Kể cả `--dangerously-skip-permissions`
cũng dừng như vậy. Hook cố ý chỉ nhận opt-in từ môi trường của người vận hành, không từ file
trong repo. Các lần 6a–6d đặt biến này cho riêng process thử.

Nếu không có biến này, mỗi lệnh dùng secret của worker sẽ chờ ở một prompt quyền trong pane
của nó. Skill hiện:
- in `auto-allow: on|off` trong khối Secrets của preflight, và WARN (không FAIL) khi có
  `--secrets` mà biến chưa bật;
- bước 7 của start.md cho người vận hành chọn: thêm `export` vào shell profile mà Herdr
  dùng, hoặc trả lời prompt cho từng lệnh. Giám sát viên không bao giờ tự đặt biến;
- monitoring-loop coi worker đứng ở prompt đó là bình thường, và báo người vận hành pane nào.
