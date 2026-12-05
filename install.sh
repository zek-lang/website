#!/bin/sh
# Trình cài đặt chuỗi công cụ Zek (zekup) cho macOS, Linux và FreeBSD.
#
#   curl -fsSL https://zek-lang.org/install.sh | sh
#   curl -fsSL https://zek-lang.org/install.sh | sh -s -- --version 1.0.0
#   curl -fsSL https://zek-lang.org/install.sh | sh -s -- --prefix "$HOME/.zek"
#   curl -fsSL https://zek-lang.org/install.sh | sh -s -- --uninstall
#
# Tải gói phát hành zek-lang-v<version>.tar.gz và SHA256SUMS, xác minh mã băm
# mật mã SHA-256 rồi cài đặt vào thư mục người dùng (không dùng sudo).
# Biến môi trường: ZEK_DOWNLOAD_BASE (URL mirror), ZEKUP_HOME (thư mục gốc).
set -eu

LATEST="1.0.0"
BASE="${ZEK_DOWNLOAD_BASE:-https://zek-lang.org/releases}"
version="$LATEST"
prefix="${ZEKUP_HOME:-${ZEK_PREFIX:-$HOME/.zek}}"
channel="${ZEK_CHANNEL:-stable}"
uninstall=0

say() { printf 'zekup: %s\n' "$*"; }
die() { printf 'zekup: lỗi: %s\n' "$*" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    --version) [ $# -ge 2 ] || die "--version cần giá trị"; version="$2"; shift 2 ;;
    --prefix) [ $# -ge 2 ] || die "--prefix cần giá trị"; prefix="$2"; shift 2 ;;
    --channel) [ $# -ge 2 ] || die "--channel cần giá trị"; channel="$2"; shift 2 ;;
    --uninstall) uninstall=1; shift ;;
    -h|--help) sed -n '2,12p' "$0" 2>/dev/null || true; exit 0 ;;
    *) die "tùy chọn không hợp lệ: $1" ;;
  esac
done

version="${version#v}"
case "$version" in
  *[!A-Za-z0-9.-]*|'') die "phiên bản không hợp lệ: $version" ;;
esac
case "$channel" in
  *[!a-z0-9_-]*|'') die "tên kênh không hợp lệ: $channel" ;;
esac

manifest="$prefix/toolchains/$channel/manifest.json"
if [ "$uninstall" -eq 1 ]; then
  [ -d "$prefix" ] || die "không tìm thấy bản cài đặt tại $prefix"
  rm -rf "$prefix/toolchains/$channel"
  if [ -f "$prefix/default" ] && [ "$(cat "$prefix/default")" = "$channel" ]; then
    rm -f "$prefix/default" "$prefix/bin/zekc" "$prefix/bin/keg" "$prefix/bin/zekup"
  fi
  say "đã gỡ kênh $channel tại $prefix"
  exit 0
fi

os="$(uname -s)"
arch="$(uname -m)"
case "$os" in
  Darwin|Linux|FreeBSD|OpenBSD|NetBSD) : ;;
  *) die "hệ điều hành chưa hỗ trợ: $os (trên Windows dùng install.ps1)" ;;
esac

case "$BASE" in
  https://*) proto="=https" ;;
  http://127.0.0.1:*|http://127.0.0.1/*|http://localhost:*|http://localhost/*) proto="=http,https" ;;
  *) die "ZEK_DOWNLOAD_BASE bắt buộc dùng https: $BASE" ;;
esac

if command -v curl >/dev/null 2>&1; then
  fetch() { curl -fsSL --proto "$proto" --tlsv1.2 -o "$2" "$1"; }
elif command -v wget >/dev/null 2>&1; then
  if [ "$proto" = "=https" ]; then
    fetch() { wget -q --https-only -O "$2" "$1"; }
  else
    fetch() { wget -q -O "$2" "$1"; }
  fi
elif command -v fetch >/dev/null 2>&1; then
  fetch() { command fetch -q -o "$2" "$1"; }
else
  die "cần curl, wget hoặc fetch để tải gói phát hành"
fi

if command -v sha256sum >/dev/null 2>&1; then
  sha256() { sha256sum "$1" | awk '{print $1}'; }
elif command -v shasum >/dev/null 2>&1; then
  sha256() { shasum -a 256 "$1" | awk '{print $1}'; }
elif command -v sha256 >/dev/null 2>&1; then
  sha256() { sha256 -q "$1"; }
else
  die "cần sha256sum, shasum hoặc sha256 để kiểm tra toàn vẹn"
fi

archive="zek-lang-v$version-$os-$arch.tar.gz"
url="$BASE/v$version"
work="$(mktemp -d "${TMPDIR:-/tmp}/zekup-get.XXXXXX")"
trap 'rm -rf "$work"' EXIT INT TERM

say "đang tải $url/$archive"
fetch "$url/$archive" "$work/$archive" || die "tải thất bại: $url/$archive"
fetch "$url/SHA256SUMS" "$work/SHA256SUMS" || die "tải thất bại: $url/SHA256SUMS"

expected="$(awk -v n="$archive" '$2==n {print $1; exit}' "$work/SHA256SUMS")"
[ -n "$expected" ] || die "$archive không có trong SHA256SUMS"
actual="$(sha256 "$work/$archive")"
[ "$expected" = "$actual" ] || die "sai mã băm SHA-256: kỳ vọng $expected, thực tế $actual"
say "SHA-256 hợp lệ ($actual)"

mkdir -p "$work/src" "$prefix/toolchains/$channel/bin" "$prefix/bin"
tar -xzf "$work/$archive" -C "$work/src"
src_bin="$work/src/zek-lang/bin"
[ -d "$src_bin" ] || src_bin="$work/src/bin"
[ -d "$src_bin" ] || die "cấu trúc gói phát hành không hợp lệ"

for tool in zekc keg zekup zekfmt zeklint zekdoc zek-lsp zektest zekub zekbench; do
  if [ -f "$src_bin/$tool" ]; then
    cp "$src_bin/$tool" "$prefix/toolchains/$channel/bin/$tool"
    chmod 0755 "$prefix/toolchains/$channel/bin/$tool"
    ln -sf "../toolchains/$channel/bin/$tool" "$prefix/bin/$tool"
  fi
done
printf '%s\n' "$channel" > "$prefix/default"
printf '{"channel":"%s","version":"%s","sha256":"%s"}\n' "$channel" "$version" "$actual" > "$manifest"

say "đã cài đặt Zek v$version vào $prefix/toolchains/$channel"
case ":$PATH:" in
  *":$prefix/bin:"*) : ;;
  *)
    say "thêm thư mục thực thi vào PATH (ví dụ trong ~/.zshrc hoặc ~/.bashrc):"
    printf '\n  export PATH="%s/bin:$PATH"\n\n' "$prefix" ;;
esac
say "kiểm tra nhanh: ZEK_CMD=check ZEK_SELF=\"$prefix/bin/zekc\" ZEK_MODULE_ROOT=. ZEK_ENTRY=src/main.zek zekc < /dev/null && KEG_CMD=check KEG_DIR=. keg < /dev/null"
