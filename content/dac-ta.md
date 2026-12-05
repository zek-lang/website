# Đặc tả Ngôn ngữ Lập trình Zek (`v1.0.0` — *Zek Edition 2026*)

Tài liệu này là **Đặc tả Ngôn ngữ Chính thức (*Official Language Reference*)** của ngôn ngữ lập trình hệ thống **Zek** tại mốc phát hành **`v1.0.0` (*Zek Edition 2026*)**.

---

## 1. Cấu trúc Từ vựng và Giới hạn Biên dịch (*Lexical Structure & Limits*)

- **Bảng mã nguồn:** Mọi tệp nguồn Zek (`.zek`) phải mã hóa theo chuẩn **UTF-8 (RFC 3629)**. Byte không hợp lệ UTF-8 hoặc ký tự điều khiển trần trong chuỗi bị từ chối ở giai đoạn tách từ (*lexing*).
- **Chú thích:** `// ...` cho chú thích dòng thường; `/// ...` cho bình luận tài liệu (*doc-comment*) trích xuất bởi `zekdoc` (hỗ trợ khối ```` ```zek ... ``` ```` chạy doc-test).
- **Định danh (*Identifiers*):** Chuỗi ASCII khớp `[A-Za-z_][A-Za-z_0-9]*`. `_` đơn lẻ dùng làm mẫu đại diện trong `match`.
- **Tên FFI `extern "C"` dành riêng:** Cấm đặt trùng `main`, `_start`, `start`, `exit`, `_exit`, `write`, `ExitProcess`, `WriteFile`, `GetStdHandle`, và mọi ký hiệu bắt đầu bằng `ae_`.
- **Hằng số:** Hằng số nguyên không âm `0..2147483647` mang kiểu mặc định `i32`; kiểu `i64`/`u8` dùng ép kiểu tường minh `i64(...)`, `u8(...)`. Hằng chuỗi `"..."` dùng trong `String::from("...")` và `bytes("...")`.

| Thành phần | Giới hạn thực tế | Ghi chú / Cấu hình |
| --- | --- | --- |
| Tổng mã nguồn hợp nhất | Mặc định `1 MiB`, mở rộng tối đa `16 MiB` | Điều khiển qua `ZEK_MAX_SRC`. |
| Số token nguồn | `262.144` token | Đồng bộ giữa Stage 0 và trình biên dịch tự host. |
| Kiểu `struct` | Tối đa `16` trường/struct; `8` cấp lồng nhau | Khởi tạo theo thứ tự khai báo trường. |
| Mảng cố định `[T; N]` | `1 <= N <= 256` | Không chấp nhận `N = 0` hoặc `N > 256`. |
| Đường ống LLVM SSA | Tối đa `256` biến, `256` khối cơ bản, `2.048` lệnh/hàm | Ngân sách bộ đệm mặc định `64 MiB` (`ZEK_BUFFER_BUDGET`). |

---

## 2. Hệ thống Kiểu Dữ liệu (*Type System*)

Zek là ngôn ngữ **kiểu tĩnh mạnh (*strong static typing*)** và không có ép kiểu ngầm định.

### 2.1. Kiểu vô hướng (*Scalar Types*)

| Kiểu | Biểu diễn | Miền giá trị & Phép toán |
| --- | --- | --- |
| `i32` | Số nguyên có dấu 32-bit bù hai | `+`, `-`, `*`, `/`, `%`, bit `& \| ^ << >> ~`, so sánh `== != < <= > >=`. |
| `i64` | Số nguyên có dấu 64-bit bù hai | Ép kiểu tường minh `i64(expr)` / `i32(expr)`. |
| `u8` | Số nguyên không dấu 8-bit (`0..=255`) | Hỗ trợ `==`, `!=` và ép kiểu tường minh `u8(...)`, `i32(...)`, `i64(...)`. |
| `bool` | Giá trị logic (`true` / `false`) | Toán tử `!`, `&&`, `||`, `==`, `!=`. |
| `f32` | Số thực dấu phẩy động IEEE 754 32-bit | `+`, `-`, `*`, `/`, so sánh, ép kiểu bão hòa (`NaN -> 0`) `i32(...)`/`i64(...)` trên cả C & LLVM. |
| `f64` | Số thực dấu phẩy động IEEE 754 64-bit | `+`, `-`, `*`, `/`, so sánh, ép kiểu bão hòa (`NaN -> 0`) `i32(...)`/`i64(...)`/`f32(...)` trên cả C & LLVM. |

> [!NOTE]
> Phiên bản `v1.0.0` hỗ trợ đầy đủ tập kiểu vô hướng `{i32, i64, u8, bool, f32, f64}` trên cả backend C và đường ống LLVM. Kiểu `u64` chưa phát hành ở mốc này.

### 2.2. Kiểu hợp chất và kiểu sở hữu

- **Tuple:** `(T0, T1)` hoặc `(T0, T1, T2)` khởi tạo bằng `tuple(...)`, truy xuất `first(t)`, `second(t)`, `third(t)`.
- **Mảng cố định `[T; N]`:** `[val; N]`, đọc qua `at(arr, idx)` (bẫy `index-out-of-bounds`), cập nhật bất biến qua `with_at(arr, idx, val)` (Pass 0 ghi tại chỗ nếu nguồn chết), lát cắt `.as_slice()` / `.as_mut_slice()`.
- **`struct`:** Khởi tạo theo vị trí `Point(10, 20)`. Hỗ trợ chứa trường sở hữu (`String`, `Vec<T>`, `Option<T>`, `Result<T, E>`).
- **`enum`:** Mọi biến thể bắt buộc khai báo kiểu tải trọng `: Type` (`enum Shape { Circle: i32, Rect: (i32, i32) }`), khởi tạo `Shape.Circle(5)` (riêng `Option`/`Result` dùng `Option::Some(v)`, `Result::Ok(v)`).
- **`Option<T>` & `Result<T, E>`:** `.is_some()`, `.is_none()`, `.is_ok()`, `.is_err()`, `.unwrap()`, `.unwrap_or(def)`, `match`, và toán tử `?`.
- **`String` (`own_str` / `ref_str` / `mutref_str`):** Chuỗi UTF-8 kiểm định RFC 3629.
- **`Vec<T>` (`own_vec_<T>` / `ref_vec_<T>` / `mutref_vec_<T>`):** Mảng động heap cho vô hướng, `String`, `struct`.
- **Closure:** `Fn(Args...) -> Ret`, `ref_Fn(...)`, `mutref_Fn(...)` bắt giữ theo giá trị/di chuyển (cấm bắt giữ `ref_*` để chống tham chiếu treo).

---

## 3. Biểu thức, Toán tử và Kiểm soát Luồng

- **Thứ tự đánh giá:** Mọi toán tử hai ngôi, danh sách đối số và khởi tạo đều đánh giá nghiêm ngặt **từ trái sang phải**.
- **Số học tất định:** `+`, `-`, `*`, `-x` dùng **tràn vòng bù hai** (*two's-complement wrapping*) ở cả debug và release. Chia/chia dư cho `0` bẫy `division-by-zero`; dịch bit ngoài `[0, width)` bẫy `invalid-shift-count` (mã thoát `125`).
- **Khai báo biến:** `let x := 10;` (suy diễn kiểu), `let x: i64 = i64(10);` (tường minh), `let mut y := 0;` hoặc `mut y := 0;`. Mọi lời gọi hàm trả giá trị phải gán vào biến (`let _z := ...;`).
- **Vòng lặp `for`:** `for i in start..end` và `for i in start..=end` trên `i32`/`i64` an toàn tại biên `MAX` không tràn số.
- **`match`:** Toàn diện lúc biên dịch (*exhaustiveness check*), chấp nhận tại `return match ...`, `let [mut] x := match ...`, `x = match ...`.

---

## 4. Mô hình Sở hữu, Mượn, NLL và Hủy Tất định

1. **Di chuyển tường minh:** `move(x)` chuyển quyền sở hữu. Truy cập sau di chuyển (*use-after-move*) và di chuyển biến ngoài vào trong `while` bị từ chối lúc biên dịch.
2. **Mượn và Độc quyền Aliasing:** `borrow(x)` tạo `ref_*` (nhiều lượt đọc đồng thời); `borrow_mut(x)` tạo `mutref_*` (độc quyền tuyệt đối). Cấm trả về `ref_*`/`mutref_*` từ hàm hoặc lưu vào `struct`/`Vec`/closure.
3. **NLL (*Non-Lexical Lifetimes*):** Phân tích sống ngược trên CFG giải phóng khoản mượn ngay sau câu lệnh dùng cuối cùng.
4. **Hủy Tất định (*Deterministic Drop*):** Giải phóng đúng 1 lần tại cuối khối, `return`, `?`, cuối vòng lặp và đường tháo ngăn xếp khi bẫy.
5. **Sở hữu Hợp chất Cấp Trường:** Mượn độc lập từng trường khác nhau trên cùng `struct` (ví dụ `borrow(u.name)` đồng thời với `u.scores.push(1)`).

---

## 5. Tổng quát hóa, `trait`, `dyn Trait`, `const fn` và `macro_rules!`

- **Generics:** Đơn hình hóa tĩnh (*static monomorphization*), gọi kèm turbofish (`eval::<Player>(rp)`).
- **`trait` & `impl`:** Tham số `self` viết rõ (`self: ref_Self`, `self: mutref_Self`, `self: Self`).
- **Phân phối động `dyn Trait`:** `expr as dyn Trait`, `dyn_box(expr)`, `dyn_box::<Trait>(expr)`, `ref_dyn Trait`, `mutref_dyn Trait` kèm hàm dọn vtable 0 rò rỉ.
- **`const fn` & `comptime(expr)`:** Đánh giá tại thời điểm biên dịch với giới hạn nhiên liệu an toàn.
- **`macro_rules!` & `#[derive(Clone, PartialEq, Eq)]`:** Mở rộng hợp vệ sinh; `.clone()` và `.eq(borrow(other))` tổng hợp tự động trên `struct`.

---

## 6. `Send`/`Sync`, `async`/`await` và An toàn `unsafe` / FFI

- **`Send` và `Sync`:** Tự động dẫn xuất đệ quy theo trường; hỗ trợ ràng buộc `T: Send + Sync` và phủ định `impl !Send for T {}` / `impl !Sync for T {}`. `ref_T` đạt `Sync` khi `T: Sync` nhưng không `Send`; `mutref_*` và `own_buffer_i32` không `Send` lẫn `Sync`.
- **`async fn` / `.await` / `block_on`:** Tham số `async fn` là giá trị sở hữu (cấm `ref_*`); `.await` chỉ hợp lệ bên trong `async fn`; `Future<T>` có hàm hủy riêng giải phóng sạch ngay cả khi không được `.await`.
- **Bảo đảm Safe Zek:** 0 UB ở Safe Zek; mọi vi phạm giá trị kích hoạt bẫy tất định mã `125` (`division-by-zero`, `invalid-shift-count`, `index-out-of-bounds`, `invalid-utf8`, `invalid-utf8-boundary`, `wrong-enum-variant`, `pop-empty`, `unwrap-none`, `unwrap-err`).
- **Ranh giới `unsafe`:** `unsafe { ... }` và `unsafe fn` cho `unsafe_read_ptr` / `unsafe_write_ptr`.
- **C FFI `extern "C"` & `ZEK_LINK`:** Hợp nhất trên cả backend C (`emit-c`) và LLVM (`emit-ll`), chấp nhận tập kiểu vô hướng `{i32, i64, u8, bool, f32, f64}` trên chữ ký ABI; chuẩn hóa `bool` bằng `zeroext i1` và `icmp ne i8 %p, 0` để tương thích SysV AMD64 và AAPCS64; hỗ trợ cờ liên kết `ZEK_LINK`.
- **Thư viện chuẩn an toàn nâng cao:** `std.collections.hashmap_rand` (`hm_new_random`, SipHash-2-4 từ entropy OS) và `std.sync.mutex_guard` (`MutexGuard`, `mutex_with_i64`/`mutex_with_i32` kiểu RAII/scoped guard trên backend C).

---

## 7. Chính sách Phiên bản (`Zek Edition 2026` & SemVer)

- **Dòng `1.x`:** Cam kết ổn định mã nguồn hợp lệ, ổn định mã thoát bẫy `125` và lý do bẫy chuẩn, ổn định C FFI ABI `{i32, i64, u8, bool, f32, f64}`, và tương thích ngược định dạng `Keg.toml`, `Keg.lock`, `zek-sbom-v1`, cảnh báo `zeklint` (`W001`–`W005`).
- **`PATCH` (`1.0.z`):** Vá lỗi biên dịch/runtime/soundness không đổi bề mặt ngôn ngữ.
- **`MINOR` (`1.y.0`):** Bổ sung tính năng tương thích ngược (mở rộng `std/`, tối ưu `Opt-5`/`Opt-7`).
- **`MAJOR` (`2.0.0`):** Gắn với **Edition** mới chọn theo từng gói trong `Keg.toml`.
