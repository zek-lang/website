# Giáo trình Chính thức Ngôn ngữ Zek (*The Zek Book*)

Chào mừng bạn đến với **The Zek Book** — tài liệu hướng dẫn có hệ thống từ dự án `Keg.toml` đầu tiên cho tới kỹ thuật lập trình hệ thống chuẩn sản xuất với trình biên dịch tự host (*self-hosted compiler*), an toàn bộ nhớ không GC (*zero-GC memory safety*), `Send`/`Sync`, `async`/`await`, `dyn Trait`, đường ống LLVM IR & WebAssembly.

---

## Chương 1: Cài đặt và Quản lý Chuỗi công cụ (`zekup`)

Zek hướng tới mô hình tự chủ hoàn toàn (*fully self-hosted*, không phụ thuộc trình thông dịch ngoài): trình biên dịch `zekc` và toàn bộ bộ công cụ sản xuất được viết bằng chính ngôn ngữ Zek. Công cụ **`zekup`** quản lý các kênh phát hành (`stable`, `beta`, `nightly`) với quy trình kiểm tra SHA-256 trước khi ghi và hoán đổi tệp nguyên tử (*atomic replace*).

```sh
# Cài đặt và kích hoạt kênh stable
ZEKUP_HOME="$HOME/.zek" ZEKUP_CMD=install ZEKUP_CHANNEL=stable \
  ZEKUP_SRC=./build/zekc ZEKUP_SHA256="$(shasum -a 256 ./build/zekc | awk '{print $1}')" zekup
ZEKUP_HOME="$HOME/.zek" ZEKUP_CMD=use ZEKUP_CHANNEL=stable zekup
ZEKUP_HOME="$HOME/.zek" ZEKUP_CMD=verify ZEKUP_CHANNEL=stable zekup
```

Nếu mã băm thực tế của nhị phân không khớp `ZEKUP_SHA256` hoặc tệp trên đĩa bị chỉnh sửa sau khi cài, `zekup` từ chối ngay với mã lỗi khác `0`.

---

## Chương 2: Quản lý Dự án và Gói (`keg`)

**`keg`** là trình quản lý gói và hệ thống dựng chuẩn cho dự án Zek. Mọi dự án đều có tệp kê khai **`Keg.toml`** và thư mục mã nguồn **`src/main.zek`**:

```toml
[package]
name = "hello_zek"
version = "0.1.0"
entry = "src/main.zek"

[dependencies]
math_lib = { path = "../math_lib" }
```

Tệp `src/main.zek` đầu tiên:

```zek
module src.main;

fn main() -> i32 {
    let msg := bytes("Xin chao Zek!\n");
    let r := borrow(msg);
    mut i := 0;
    while i < buffer_len(msg) {
        let _w := output_byte(buffer_get(r, i));
        i = i + 1;
    }
    return 0
}
```

Các lệnh cốt lõi của `keg` (`KEG_CMD=...`):

1. **`check`**: Kiểm tra `Keg.toml`, chuẩn SemVer (`MAJOR.MINOR.PATCH`), chống *path traversal* ở trường `entry`, giải đồ thị phụ thuộc và phát hiện vòng lặp.
2. **`lock`**: Sinh khóa tất định **`Keg.lock`** chứa mã băm SHA-256 trên `Keg.toml` và toàn bộ tệp `.zek` của từng gói.
3. **`build`**: Hợp nhất cây mô-đun và gọi `zekc` biên dịch thành nhị phân tại `target/<name>`.
4. **`run`**: Dựng và thực thi trực tiếp chương trình, chuyển tiếp `stdin`/`stdout`/`stderr`.
5. **`test`**: Dò tìm và chạy các ca kiểm thử trong `tests/`, in báo cáo `PASS`/`FAIL` kèm tổng kết.

---

## Chương 3: Kiểu dữ liệu, Biến, Hàm và `zekc`

### 3.1. Kiểu dữ liệu cơ bản (*Primitive & Compound Types*)

Zek áp dụng **kiểu tĩnh mạnh (*strong static typing*)**, không có chuyển kiểu ngầm định:

| Kiểu | Biểu diễn | Ví dụ | Ghi chú |
| --- | --- | --- | --- |
| `i32` | Số nguyên có dấu 32-bit | `42`, `-7` | Kiểu mặc định cho hằng nguyên và giá trị trả về `main`. |
| `i64` | Số nguyên có dấu 64-bit | `i64(1000000)` | Ép kiểu tường minh `i64(x)` hoặc `i32(x)`. |
| `u8` | Byte không dấu 8-bit | `u8(255)` | So sánh `==`/`!=` và ép kiểu sang `i32`/`i64`. |
| `bool` | Giá trị logic | `true`, `false` | Bắt buộc trong điều kiện `if` và `while`. |
| `f32` / `f64` | Số thực IEEE 754 32/64-bit | `1.5f32`, `3.14f64` | Hỗ trợ đầy đủ trên cả C & LLVM; ép kiểu bão hòa `NaN -> 0`. |

Các kiểu hợp chất giá trị (*compound value types*):
- **Tuple**: `tuple(10, true, i64(2))` (2 hoặc 3 phần tử), truy xuất bằng `first(...)`, `second(...)`, `third(...)`.
- **Mảng cố định (*Fixed Array*)**: `[0; 8]` hoặc `array_i32_3(1, 2, 3)`, truy xuất bằng `at(arr, idx)` và cập nhật bất biến bằng `with_at(arr, idx, val)`.
- **Cấu trúc (`struct`) & Liệt kê (`enum`)**:

```zek
struct Point {
    x: i32,
    y: i32
}

enum Shape {
    Circle: i32,
    Rect: Point
}
```

### 3.2. Biến, Hàm và Kiểm soát luồng

```zek
fn clamp(val: i32, lo: i32, hi: i32) -> i32 {
    if val < lo {
        return lo
    } else {
        if val > hi {
            return hi
        }
    }
    return val
}

fn sum_to(n: i32) -> i32 {
    let limit := n;       // Bất biến, suy diễn kiểu
    mut acc: i32 = 0;     // Khả biến, ghi rõ kiểu
    mut i := 1;
    while i <= limit {
        acc = acc + i;
        i = i + 1;
    }
    return acc
}
```

Lưu ý:
- Mọi lời gọi hàm trả về giá trị phải ràng buộc vào biến (`let _z := output_byte(10);`).
- `comptime(expr)` tính giá trị hằng ngay tại thời điểm biên dịch.
- Mọi nhánh điều khiển trong hàm trả về giá trị khác `void` phải kết thúc bằng `return`.

---

## Chương 4: Quyền Sở hữu (*Ownership*) và Mượn Phi từ vựng (*NLL*)

Zek đạt an toàn bộ nhớ không GC dựa trên ba nguyên tắc:

1. **Chủ sở hữu duy nhất (*Affine Ownership*)**: Mỗi tài nguyên (`String`, `Vec<T>`, `own_buffer_i32`, `struct` sở hữu) có đúng một biến sở hữu tại một thời điểm.
2. **Di chuyển tường minh (`move(x)`)**: Truy cập biến sau `move(x)` (*use-after-move*) bị trình biên dịch từ chối ngay lập tức.
3. **Giải phóng tất định (*Deterministic Drop*)**: Tự động giải phóng đúng 1 lần khi ra khỏi khối, thoát sớm bằng `return`, `?` hoặc khi bẫy runtime (*trap unwinding*).

Nhờ phân tích **NLL (*Non-Lexical Lifetimes*)** trên đồ thị CFG, khoản mượn kết thúc ngay tại **lần sử dụng cuối cùng**:

```zek
fn demo_nll() -> i32 {
    let buf := buffer_new(4);
    let r := borrow(buf);
    let len0 := buffer_len(r); // Lần dùng cuối của `r` -> khoản mượn đọc kết thúc tại đây

    let m := borrow_mut(buf);  // Hợp lệ nhờ NLL: không xung đột với `r` đã kết thúc
    let _s := buffer_set(m, 0, len0 + 10);

    let r2 := borrow(buf);     // Hợp lệ: lượt mượn ghi `m` đã kết thúc
    return buffer_get(r2, 0)
}
```

---

## Chương 5: Chuỗi UTF-8 `String`, Mảng động `Vec<T>` và Sở hữu Hợp thành

### 5.1. Chuỗi UTF-8 kiểm định RFC 3629 (`String`)

```zek
fn greet() -> i32 {
    let mut s := String::from("Xin chào ");
    let suffix := String::from("Zek!");
    let _p := s.push_str(borrow(suffix));
    let _c := s.push_char(10);

    let sub := s.slice(0, 8);
    if sub.starts_with(borrow(String::from("Xin"))) {
        return s.char_count()
    }
    return 0
}
```

`String::from_utf8(...)` kiểm tra chuẩn RFC 3629 và `s.slice(start, end)` kiểm tra ranh giới code point UTF-8, chặn cắt ngang ký tự nhiều byte bằng trap `"invalid-utf8-boundary"`.

### 5.2. Sở hữu hợp thành trong `struct` (*Field-Level Borrows*)

```zek
struct UserProfile {
    name: String,
    scores: Vec<i32>
}

fn inspect_profile() -> i32 {
    let mut u := UserProfile(String::from("An"), Vec<i32>::new());
    let _p := u.scores.push(95);
    let r_name := borrow(u.name);     // Chỉ mượn trường `name`
    let _p2 := u.scores.push(100);    // Hợp lệ: `scores` độc lập với `name`
    return r_name.len() + u.scores.get(1)
}
```

---

## Chương 6: Xử lý Lỗi An toàn với `Option<T>`, `Result<T, E>` và Toán tử `?`

```zek
fn parse_positive(x: i32) -> Result<i32, String> {
    if x <= 0 {
        return Result::Err(String::from("gia-tri-phai-duong"))
    }
    return Result::Ok(x)
}

fn compute_total(a: i32, b: i32) -> Result<i32, String> {
    let tag := String::from("ok");
    let va := parse_positive(a)?; // Nếu Err(e), `tag` tự động được giải phóng trước khi thoát
    let vb := parse_positive(b)?;
    let _k := tag.len();
    return Result::Ok(va + vb)
}
```

---

## Chương 7: Generics, Traits, `dyn Trait` và Vòng lặp `for`

Zek hỗ trợ cả **điều phối tĩnh (*static dispatch*)** qua đơn hình hóa và **phân phối động (*dynamic dispatch*)** qua `dyn Trait` (`dyn_box`, `expr as dyn Trait`, `ref_dyn Trait`, `mutref_dyn Trait`):

```zek
trait Score {
    fn score(self: ref_Self) -> i32;
}

struct Player { points: i32 }

impl Score for Player {
    fn score(self: ref_Self) -> i32 {
        return self.points
    }
}

fn sum_range() -> i32 {
    mut total := 0;
    for i in 0..5 { total = total + i; }
    for j in 1..=3 { total = total + j; }
    return total
}
```

---

## Chương 8: Đồng thời `Send`/`Sync`, Bất đồng bộ `async`/`.await` và C FFI

### 8.1. `Send` / `Sync` & `async fn` / `.await`

```zek
struct LocalToken { id: i32 }
impl !Send for LocalToken {}

async fn fetch_double(x: i32) -> i32 {
    return x * 2
}

async fn pipeline(x: i32) -> i32 {
    let a := fetch_double(x).await;
    return fetch_double(a + 1).await
}

fn main() -> i32 {
    return block_on(pipeline(10))
}
```

### 8.2. Giao tiếp C Ngoại lai (`extern "C"`)

Ranh giới `extern "C"` được hợp nhất trên cả backend C11 (`emit-c`) lẫn LLVM IR (`emit-ll`), hỗ trợ tập kiểu vô hướng ABI `{i32, i64, u8, bool, f32, f64}` cùng biến liên kết `ZEK_LINK` (tránh đặt tên hàm trùng tiền tố cấm `ae_` hoặc ký hiệu hệ thống):

```zek
extern "C" {
    fn c_add(x: i32, y: i32) -> i32;
}

extern "C" fn zek_compute(a: i32, b: i64, flag: bool) -> i64 {
    if flag { return i64(a) + b }
    return b - i64(a)
}
```

---

## Chương 9: Đường ống Tối ưu LLVM IR, `wasm32` và DWARF v4

Đường ống thuần Zek kết nối trực tiếp: `modules` -> `emit_ir` -> `ssa` -> `pass0` -> `opt (Pass 1–5)` -> `emit_ll` -> `clang`.

- **Pass 0**: Hợp nhất vùng nhớ tại chỗ cho mảng và cấu trúc (`with_at` ghi trực tiếp khi nguồn chết).
- **Pass 1–5**: Constant Folding, Copy Propagation & DCE, Must-Flow Bounds Check Elimination (BCE), LICM và rút gọn CFG.
- **Mục tiêu `wasm32-unknown-unknown`**: Đặt `ZEK_TARGET=wasm32` để phát `target triple = "wasm32-unknown-unknown"`, dùng `@llvm.wasm.trap()` thay cho lời gọi POSIX và xuất hàm có `"wasm-export-name"`.
- **DWARF v4 Debug Info**: Đặt `ZEK_DEBUG_INFO=1` để sinh siêu dữ liệu **DWARF v4** (`!DICompileUnit`, `!DISubprogram`, `!DILocation`) cho `lldb`/`gdb`.

---

## Chương 10: Thư viện Chuẩn `std/` và Hệ sinh thái Công cụ

| Mô-đun `std/` | Tiền tố hàm | Chức năng chính |
| --- | --- | --- |
| `std.core.math` / `std.core.str` | `min_`/`clz`/`str_*` | Toán học an toàn biên, UTF-8 RFC 3629, parse/format `i64`. |
| `std.os.path` / `std.io.fs` | `path_*`, `fs_safe_*` | Chuẩn hóa đường dẫn chống *path traversal*, I/O tệp an toàn. |
| `std.collections.*` | `hm_*`, `hm_new_random`, `dq_*`, `bm_*` | `HashMap`, `hashmap_rand` (SipHash-2-4 với entropy OS), `VecDeque`, `BTreeMap` không rò rỉ. |
| `std.crypto.sha256` | `sha256_*` | Băm SHA-256 chuẩn FIPS 180-4 thuần Zek. |
| `std.encoding.json` / `toml` | `json_*`, `toml_*` | Phân tích RFC 8259 & TOML cho `keg`. |
| `std.log.logger` / `std.cli.args` | `log_*`, `cli_*` | Nhật ký có cấu trúc & bộ phân tích tham số dòng lệnh. |
| `std.sync.*` / `std.thread` / `std.net.*` | `atomic_*`, `mutex_*`, `mutex_with_*`, `tcp_*` | Đa luồng POSIX, `MutexGuard` (`std.sync.mutex_guard`), `generational handle` 64-bit, TCP & HTTP/1.1. |

Toàn bộ công cụ (`zekc`, `keg`, `zekup`, `zekfmt`, `zeklint`, `zekdoc`, `zek-lsp`, `zektest`, `zekub`, `zekbench`) đều kiểm thử sạch dưới ASan + UBSan (`44` ca kiểm thử tích hợp thuần Zek, `30/30` ca `zekub`, BSS tĩnh `16 KiB`) và xác minh trước phát hành qua `release_gate` (Reproducible Build + SBOM `zek-sbom-v1` + `15` mẫu Fuzz-Smoke).
