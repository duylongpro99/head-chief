---
phase: 2
title: "Preflight và grant-script"
status: completed
priority: P1
effort: "2.5h"
dependencies: [1]
---

# Phase 2: Preflight và grant-script

## Goal
`supervisor-check.sh` báo trạng thái secrets lúc preflight, FAIL khi gọi với `--secrets`
mà thiếu hook, pin hoặc ref, và sinh được `grant-secrets.sh` chỉ chứa tên ref.

## Files to Create / Modify
- Modify: `.claude/skills/roadmap-supervisor/scripts/supervisor-check.sh`
  - `cmd_preflight` (hiện ở khoảng dòng 264–325): thêm cờ `--secrets '<REF>...'` và khối
    `Secrets:`;
  - header usage (dòng 1–70);
  - `write_run_gitignore`: thêm `grant-secrets.sh`;
  - dispatch `case` cuối file: thêm `grant-script`.
- Modify: `.claude/skills/roadmap-supervisor/scripts/tests/test-supervisor-check.sh`
  (thêm stub `ak` vào `$ROOT/bin`, cạnh stub `herdr`).

## Tasks & Steps
1. **Khối `Secrets:` trong preflight.** Chạy cả khi không có `--secrets`. In ba dòng:
   - `hook: ok|missing`: có `<proj>/.claude/hooks/secrets-inject.cjs` **và** chuỗi
     `secrets-inject.cjs` trong `<proj>/.claude/settings.json` hoặc
     `<proj>/.claude/settings.local.json`;
   - `claude pin: ok|unpinned|stale`: dùng `ak secrets trust claude --json`. `stale` nghĩa là
     không có binary nào được ghim trùng với `command -v claude` sau khi resolve symlink, so
     theo path, và theo hash nếu JSON có; dùng hình dạng JSON mà phase 1 ghi lại;
   - `ak: <path>|missing`.
   
   Phân tích JSON bằng `python3`, như `sandbox_check` đang làm. Khi `ak` hoặc `python3`
   thiếu, in WARN chứ không FAIL nếu không có `--secrets`.
2. **`--secrets '<REF> <REF>'`.** Validate mỗi ref theo `^[A-Z][A-Z0-9_]*$`; ref sai thì
   `die`, exit 2. Với cờ này, các trường hợp sau là `FAIL`, và mỗi trường hợp có một dòng
   nói cách sửa, không có giá trị:
   - hook `missing`: thêm hook vào project, hoặc chạy `ak init`/`ak update` trong project;
   - pin `unpinned` hoặc `stale`: chạy `ak secrets trust claude --refresh`, rồi chạy lại
     `grant-secrets.sh`;
   - mỗi ref không có trong `ak secrets list --json`: `ak secrets set <REF>`, hoặc chạy
     import theo start.md.
   
   Không kiểm tra grant ở preflight. Grant theo project slot và fingerprint, nên chỉ lần
   chạy thật mới xác nhận được.
3. **`grant-script <dir> --ttl <ttl> <REF>...`.**
   - Validate ref như bước 2, và `--ttl` theo định dạng phase 1 đã xác nhận.
   - Ghi `<dir>/grant-secrets.sh` với `umask 077`: shebang, `set -euo pipefail`, một dòng
     comment nói người vận hành chạy file này trong thư mục project, rồi mỗi ref một dòng
     `ak secrets grant <REF> --agent claude --repo --ttl <ttl>`. Thêm `--purpose` chỉ nếu
     phase 1 cho thấy cần.
   - In đường dẫn file và số ref. Không chạy file.
4. Thêm `grant-secrets.sh` vào `write_run_gitignore`. File chỉ chứa tên, nhưng nó là trạng
   thái máy của một lần chạy.
5. **Test** (stub `ak` đọc `AK_STUB_TRUST`, `AK_STUB_LIST` từ file JSON trong `$ROOT`):
   - preflight không có `--secrets` in `Secrets:` và exit 0, dù hook thiếu và claude chưa
     ghim;
   - `--secrets 'X_A'` + hook thiếu → exit 1, `FAIL` có chữ `secrets-inject`;
   - hook có trong file nhưng không được nối trong settings → FAIL;
   - `unpinned` → FAIL có `trust claude --refresh`; `stale` (path ghim khác `command -v claude`
     của stub) → FAIL;
   - ref thiếu trong list → FAIL nêu đúng tên ref đó; ref có đủ → PASS;
   - `--secrets 'bad-name'` → exit 2;
   - `grant-script` ghi đúng N dòng grant, quyền file `600` hoặc `700`, từ chối ref sai và
     `--ttl` sai, và không chứa chuỗi nào ngoài tên ref, `--agent claude --repo --ttl`;
   - `ak` không có trên PATH: không có `--secrets` thì WARN, có `--secrets` thì FAIL.

## Verification
- `bash .claude/skills/roadmap-supervisor/scripts/tests/test-supervisor-check.sh` pass hết.
- `bash .claude/skills/roadmap-supervisor/scripts/tests/test-skill-limits.sh` pass.
- `supervisor-check.sh --help` có `preflight ... [--secrets '<REF>...']` và `grant-script`.

## Risk / Rollback
- Thay đổi chỉ thêm vào. Không có `--secrets` thì hành vi preflight cũ giữ nguyên, ngoài
  dòng in thêm. Nếu cần rollback, revert commit của phase.
