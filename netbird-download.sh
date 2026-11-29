#!/usr/bin/env bash
set -eu

remote_user=cris92
remote_ip=100.67.26.229

if [[ $# -ne 2 || -z ${1:-} || -z ${2:-} ]]; then
  printf 'Cách dùng: bash %s REMOTE_FILE LOCAL_FILE\n' "$0" >&2
  exit 2
fi

remote_file=$1
local_file=$2

if [[ "$remote_file" != /* ]]; then
  printf 'Hãy dùng đường dẫn tuyệt đối cho file remote.\n' >&2
  exit 2
fi

if [[ "$local_file" != /* ]]; then
  local_file="$PWD/$local_file"
fi

if [[ -d "$local_file" || "$local_file" == */ ]]; then
  printf 'Tham số thứ hai phải chứa tên file muốn lưu.\n' >&2
  exit 2
fi

if ! command -v netbird >/dev/null 2>&1; then
  printf 'Không tìm thấy lệnh netbird trên máy này.\n' >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  printf 'Cần python3 để giải mã và kiểm tra file tải về.\n' >&2
  exit 1
fi

status=$(netbird status)
local_ip=$(printf '%s\n' "$status" |
  awk '$1 == "NetBird" && $2 == "IP:" { split($3, ip, "/"); print ip[1]; exit }')

if [[ -z "$local_ip" ]]; then
  printf 'Không xác định được IP NetBird. Kiểm tra bằng netbird status.\n' >&2
  exit 1
fi

if [[ "$local_ip" == "$remote_ip" ]]; then
  printf 'Bạn đang ở máy nguồn %s. Hãy chạy script trên máy muốn nhận file.\n' "$remote_ip" >&2
  exit 1
fi

download_file() (
  source_file=$1
  destination_file=$2

  if [[ -d "$destination_file" ]]; then
    printf 'Đường dẫn đích là thư mục: %s\n' "$destination_file" >&2
    exit 1
  fi

  mkdir -p "$(dirname "$destination_file")"
  tmp_file=$(mktemp "${destination_file}.part.XXXXXX")
  encoded_file="${tmp_file}.b64"
  trap 'rm -f "$tmp_file" "$encoded_file"' EXIT

  # Quote the path within the script, then quote the script as one sh argument.
  quoted_source_file=${source_file//\'/\'\\\'\'}
  remote_script="set -e
checksum=\$(shasum -a 256 < '$quoted_source_file')
printf 'NETBIRD-SHA256 %s\n' \"\${checksum%% *}\"
base64 < '$quoted_source_file' | fold -w 76 | sed 's/^/NETBIRD-DATA /'
printf '\nNETBIRD-END\n'"
  quoted_remote_script=${remote_script//\'/\'\\\'\'}

  if ! netbird ssh "$remote_user@$remote_ip" "/bin/sh -c '$quoted_remote_script'" > "$encoded_file"; then
    printf 'Tải thất bại: %s\n' "$source_file" >&2
    printf 'Nếu SSH báo timeout, kiểm tra peer %s bằng netbird status -d.\n' "$remote_ip" >&2
    exit 1
  fi

  python3 - "$encoded_file" "$tmp_file" "$source_file" <<'PY'
import base64
import binascii
import hashlib
import re
import sys

encoded_file, output_file, source_file = sys.argv[1:]
checksum = hashlib.sha256()

try:
    with open(encoded_file, "rb") as encoded, open(output_file, "wb") as output:
        received_lines = 0
        for received_lines, line in enumerate(encoded, start=1):
            header = re.fullmatch(rb"NETBIRD-SHA256 ([0-9a-f]{64})", line.strip())
            if header is not None:
                break
        else:
            if received_lines == 0:
                raise ValueError("SSH không trả dữ liệu. Kiểm tra SSO và quyền đọc file nguồn")
            raise ValueError(f"SSH trả {received_lines} dòng nhưng không có mã SHA-256")

        data_prefix = b"NETBIRD-DATA "
        for line in encoded:
            line = line.rstrip(b"\r\n")
            if line == b"NETBIRD-END":
                break
            if not line:
                continue
            if not line.startswith(data_prefix):
                raise ValueError("gặp dòng không hợp lệ trong dữ liệu Base64")
            data = base64.b64decode(line[len(data_prefix):], validate=True)
            checksum.update(data)
            output.write(data)
        else:
            raise ValueError("SSH kết thúc trước khi nhận đủ dữ liệu")

        if checksum.hexdigest().encode("ascii") != header[1]:
            raise ValueError("mã SHA-256 không khớp với file nguồn")
except (ValueError, binascii.Error) as error:
    sys.exit(f"Tải thất bại: {source_file} ({error})")
PY

  mv -f "$tmp_file" "$destination_file"
  printf 'Đã lưu: %s\n' "$destination_file"
)

case "$remote_file" in
  *.[Hh][Tt][Mm]|*.[Hh][Tt][Mm][Ll]) ;;
  *)
    download_file "$remote_file" "$local_file"
    exit 0
    ;;
esac

download_file "$remote_file" "$local_file"

image_list=$(mktemp "${TMPDIR:-/tmp}/netbird-images.XXXXXX")
trap 'rm -f "$image_list"' EXIT

python3 - "$local_file" > "$image_list" <<'PY'
from html.parser import HTMLParser
from pathlib import Path, PurePosixPath
from urllib.parse import unquote, urlsplit
import os
import sys


class ImagePaths(HTMLParser):
    def __init__(self, directory):
        super().__init__()
        self.directory = directory
        self.paths = set()

    def handle_starttag(self, tag, attrs):
        if tag != "img":
            return

        source = dict(attrs).get("src")
        if not source:
            return

        try:
            url = urlsplit(source.strip())
        except ValueError:
            return

        decoded_path = unquote(url.path)
        if url.scheme or url.netloc or not decoded_path or "\0" in decoded_path:
            return

        path = PurePosixPath(decoded_path)
        if path.is_absolute() or not path.parts or ".." in path.parts:
            return

        if self.directory not in (self.directory / path).resolve().parents:
            raise ValueError(f"Đường dẫn ảnh nằm ngoài thư mục đích: {path}")

        self.paths.add(path.as_posix())


html_file = Path(sys.argv[1])
images = ImagePaths(html_file.parent.resolve())
images.feed(html_file.read_text(encoding="utf-8-sig", errors="replace"))
images.close()
for path in sorted(images.paths):
    sys.stdout.buffer.write(os.fsencode(path) + b"\0")
PY

remote_directory=${remote_file%/*}
local_directory=${local_file%/*}
while IFS= read -r -d '' image_path; do
  download_file "$remote_directory/$image_path" "$local_directory/$image_path" < /dev/null
done < "$image_list"
