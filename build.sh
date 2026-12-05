#!/bin/sh
# Dựng trang web tĩnh Zek Language bằng trình dựng thuần Zek (tools/sitegen.zek).
#
# Sử dụng:
#   ./build.sh [--out dist]
#
# Biến môi trường tùy chọn:
#   ZEKC_BIN    : đường dẫn nhị phân trình biên dịch zekc
#   SITEGEN_BIN : đường dẫn nhị phân sitegen đã biên dịch sẵn
set -eu

script_dir="$(cd "$(dirname "$0")" && pwd)"
out_dir="$script_dir/dist"

while [ $# -gt 0 ]; do
  case "$1" in
    --out)
      [ $# -ge 2 ] || { echo "lỗi: --out cần đường dẫn thư mục đích" >&2; exit 2; }
      out_dir="$2"
      shift 2
      ;;
    -h|--help)
      sed -n '2,9p' "$0"
      exit 0
      ;;
    *)
      echo "lỗi: tùy chọn không hợp lệ: $1" >&2
      exit 2
      ;;
  esac
done

case "$out_dir" in
  /*) : ;;
  *) out_dir="$(pwd)/$out_dir" ;;
esac

sitegen_bin="${SITEGEN_BIN:-}"
tmp_bin=""
cleanup() {
  if [ -n "$tmp_bin" ] && [ -f "$tmp_bin" ]; then
    rm -f "$tmp_bin"
  fi
}
trap cleanup EXIT INT TERM

if [ -z "$sitegen_bin" ] || [ ! -x "$sitegen_bin" ]; then
  zekc_bin="${ZEKC_BIN:-}"
  if [ -z "$zekc_bin" ]; then
    if command -v zekc >/dev/null 2>&1; then
      zekc_bin="$(command -v zekc)"
    elif [ -x "$script_dir/../zek/build/zekc" ]; then
      zekc_bin="$script_dir/../zek/build/zekc"
    elif [ -x "$script_dir/../zek/build/zekc_cli" ]; then
      zekc_bin="$script_dir/../zek/build/zekc_cli"
    fi
  fi

  if [ -z "$zekc_bin" ] || [ ! -x "$zekc_bin" ]; then
    echo "lỗi: không tìm thấy trình biên dịch zekc (đặt ZEKC_BIN, thêm vào PATH, hoặc dựng ../zek/build/zekc)" >&2
    exit 1
  fi

  tmp_bin="$(mktemp "${TMPDIR:-/tmp}/zek-sitegen.XXXXXX")"
  ZEK_CMD=build \
  ZEK_SELF="$zekc_bin" \
  ZEK_SINGLE=0 \
  ZEK_MODULE_ROOT="$script_dir" \
  ZEK_ENTRY="tools/sitegen.zek" \
  ZEK_BUFFER_BUDGET=67108864 \
  ZEK_OUT="$tmp_bin" \
  "$zekc_bin" < /dev/null
  sitegen_bin="$tmp_bin"
fi

ZEK_SITE_SRC="$script_dir" \
ZEK_SITE_OUT="$out_dir" \
"$sitegen_bin" < /dev/null
