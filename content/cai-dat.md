# Cài đặt Ngôn ngữ Zek (`zekup`)

**Zek** (`v1.0.0`) sử dụng trình quản lý chuỗi công cụ **`zekup`** để cài đặt, xác minh toàn vẹn SHA-256 và chuyển đổi giữa các kênh phát hành (`stable`, `beta`, `nightly`). Mọi trình cài đặt chính thức đều tải qua HTTPS và không yêu cầu quyền quản trị (`sudo` / Administrator).

---

## 1. Cài đặt Nhanh bằng Một Lệnh

### macOS, Linux và FreeBSD

```sh
curl -fsSL https://zek-lang.org/install.sh | sh
```

Hoặc cài đặt phiên bản cụ thể / tùy chọn thư mục đích:

```sh
curl -fsSL https://zek-lang.org/install.sh | sh -s -- --version 1.0.0 --prefix "$HOME/.zek"
```

Nếu không có `curl`, có thể dùng `wget`:

```sh
wget -qO- https://zek-lang.org/install.sh | sh
```

### Windows (PowerShell 5.1 trở lên)

```powershell
irm https://zek-lang.org/install.ps1 | iex
```

Cài đặt phiên bản cụ thể hoặc gỡ cài đặt:

```powershell
& ([scriptblock]::Create((irm https://zek-lang.org/install.ps1))) -Version 1.0.0
& ([scriptblock]::Create((irm https://zek-lang.org/install.ps1))) -Uninstall
```

---

## 2. Cấu trúc Thư mục Toolchain (`$ZEKUP_HOME`)

Sau khi cài đặt, toàn bộ 10 công cụ chuẩn sản xuất (`zekc`, `keg`, `zekup`, `zekfmt`, `zeklint`, `zekdoc`, `zek-lsp`, `zektest`, `zekub`, `zekbench`) được đặt trong `$HOME/.zek/bin` (hoặc `%USERPROFILE%\.zek\bin` trên Windows):

```text
~/.zek/
  default                     # Tên kênh đang kích hoạt (ví dụ: stable)
  bin/
    zekc                      # Trình biên dịch thống nhất
    keg                       # Trình quản lý gói & dựng dự án
    zekup                     # Trình quản lý chuỗi công cụ
    zekfmt / zeklint / zekdoc / zek-lsp / zektest / zekub / zekbench
  toolchains/
    stable/
      bin/*                   # Nhị phân đã xác minh SHA-256
      manifest.json           # Siêu dữ liệu kênh & chữ ký băm
```

Thêm vào `PATH` (nếu chưa có) trong `~/.zshrc` hoặc `~/.bashrc`:

```sh
export PATH="$HOME/.zek/bin:$PATH"
```

---

## 3. Quản lý Kênh Phát hành bằng `zekup`

`zekup` hỗ trợ điều khiển tất định qua biến môi trường để tích hợp an toàn trong CI và các hệ thống tự động:

| Biến môi trường | Vai trò |
| --- | --- |
| `ZEKUP_HOME` | Thư mục gốc quản lý toolchain (mặc định `~/.zek`). |
| `ZEKUP_CMD` | Lệnh thực thi: `install`, `use`, `list`, `show`, `verify`, `uninstall`. |
| `ZEKUP_CHANNEL` | Tên kênh mục tiêu (`[a-z0-9_-]`, độ dài 1–32 ký tự, chống *path traversal*). |
| `ZEKUP_SRC` | Đường dẫn tới nhị phân hoặc thư mục nguồn cục bộ (khi dùng `install`). |
| `ZEKUP_SHA256` | Mã băm SHA-256 hex 64 ký tự kỳ vọng để kiểm chứng trước khi cài đặt. |

Ví dụ cài đặt, kích hoạt và kiểm chứng toàn vẹn tệp nhị phân trên đĩa:

```sh
# Kiểm tra danh sách kênh và kênh mặc định hiện tại
ZEKUP_HOME="$HOME/.zek" ZEKUP_CMD=list zekup
ZEKUP_HOME="$HOME/.zek" ZEKUP_CMD=show zekup

# Chuyển kênh mặc định sang stable bằng thao tác đổi tên nguyên tử
ZEKUP_HOME="$HOME/.zek" ZEKUP_CMD=use ZEKUP_CHANNEL=stable zekup

# Xác minh lại SHA-256 của nhị phân trên đĩa
ZEKUP_HOME="$HOME/.zek" ZEKUP_CMD=verify ZEKUP_CHANNEL=stable zekup
```

---

## 4. Dựng từ Mã nguồn & Tạo Dự án Đầu tiên

Nếu muốn tự dựng trình biên dịch tự host từ mã nguồn:

```sh
git clone https://github.com/zek-lang/zek.git
cd zek
./bootstrap.sh < /dev/null
ZEK_CMD=check ZEK_SELF="$PWD/build/zekc" ZEK_MODULE_ROOT=. ZEK_ENTRY=tests/runner.zek ./build/zekc < /dev/null
```

Sau khi có `keg` và `zekc`, khởi tạo dự án đầu tiên:

```sh
KEG_CMD=init KEG_DIR=./hello_zek KEG_NAME=hello_zek keg < /dev/null
KEG_CMD=check KEG_DIR=./hello_zek keg < /dev/null
KEG_CMD=run KEG_DIR=./hello_zek keg < /dev/null
```

Xem tiếp [The Zek Book](/huong-dan/) hoặc khám phá 6 dự án mẫu tại [github.com/zek-lang/examples](https://github.com/zek-lang/examples).
