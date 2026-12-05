# Trang chủ & Tài liệu Chính thức của Ngôn ngữ Lập trình Zek

Kho lưu trữ này chứa mã nguồn trang web tĩnh ([`zek-lang.org`](https://zek-lang.org)) triển khai trên Cloudflare Pages, được dựng **100% bằng Zek thuần**.

## Cấu trúc thư mục

- `tools/sitegen.zek`: Trình dựng trang tĩnh viết hoàn toàn bằng ngôn ngữ Zek (`--host-sys`, không cần `pandoc`, `npm` hay trình thông dịch ngoài).
- `build.sh`: Script điều phối biên dịch `tools/sitegen.zek` bằng `zekc` và xuất bộ trang tĩnh vào thư mục đích (`dist` mặc định).
- `templates/`: Mẫu HTML (`index.html`, `doc.html`, `header.html`, `footer.html`, `404.html`, `styles.css`) với CSS nội tuyến phản hồi trên mọi màn hình.
- `content/`: Tài liệu nguồn Markdown tiếng Việt (`cai-dat.md`, `huong-dan.md`, `dac-ta.md`, `chuyen-doi-rust.md`, `lo-trinh.md`).
- `install.sh` & `install.ps1`: Bộ cài đặt `zekup` cho macOS, Linux, FreeBSD và Windows.
- `_headers`, `_redirects`, `robots.txt`, `logo.svg`, `site.js`: Cấu hình Cloudflare Pages và tài nguyên tĩnh.

## Dựng trang tĩnh cục bộ

```sh
./build.sh --out dist
```

## Giấy phép

Phát hành theo giấy phép kép **`MIT OR Apache-2.0`** (xem [LICENSE-MIT](LICENSE-MIT) và [LICENSE-APACHE](LICENSE-APACHE)).
