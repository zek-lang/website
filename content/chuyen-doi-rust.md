# Hướng dẫn Chuyển đổi từ Rust sang Zek (`v1.0.0`)

Tài liệu này giúp lập trình viên đã quen với **Rust** làm chủ nhanh **Zek (`Zek Edition 2026`)**. Hai ngôn ngữ chia sẻ triết lý an toàn bộ nhớ không bộ thu gom rác (*zero-GC memory safety*), sở hữu duy nhất (*affine ownership*), mượn phi từ vựng (**NLL**), xử lý lỗi bằng `Option`/`Result`/`?`, `trait` và đơn hình hóa tĩnh; trong đó Zek chọn cú pháp tối giản, tường minh để trình biên dịch tự host gọn nhẹ.

---

## 1. Bảng Đối chiếu Nhanh Cú pháp Rust vs Zek

| Khái niệm | Rust | Zek (`v1.0.0`) |
| --- | --- | --- |
| Gán biến suy diễn kiểu | `let x = 10; let mut y = 20;` | `let x := 10; let mut y := 20;` (hoặc `mut y := 20;`) |
| Gán biến có kiểu tường minh | `let x: i64 = 10;` | `let x: i64 = i64(10);` (ép kiểu tường minh) |
| Trả về từ hàm | Biểu thức cuối hoặc `return x;` | Luôn dùng `return x` (hoặc `return x;`) |
| Bỏ qua giá trị trả về | `helper();` hoặc `let _ = helper();` | `let _z := helper();` (bắt buộc ràng buộc vào biến) |
| Chuyển quyền sở hữu | Tự động move | `move(x)` tường minh |
| Tham chiếu đọc / ghi | `&T` / `&mut T` (`&x`, `&mut x`) | `ref_T` / `mutref_T` (`borrow(x)`, `borrow_mut(x)`) |
| Đọc / ghi qua tham chiếu vô hướng | `*r`, `*mr = v;` | `load(r)`, `store(mr, v)` |
| Chuỗi sở hữu & lát cắt chuỗi | `String::from("abc")` / `&str` | `String::from("abc")` / `ref_str` / `mutref_str` |
| Mảng động | `Vec::<i32>::new()` | `Vec<i32>::new()`, `.push(1)`, `.get(0)` |
| Khởi tạo `struct` | `Point { x: 1, y: 2 }` | `Point(1, 2)` (theo thứ tự khai báo trường) |
| Khởi tạo `enum` | `Mode::Fast` | `Mode.Fast(true)` (biến thể bắt buộc có `: Type`) |
| Lát cắt (*Slice*) | `&[i32]` / `&mut [i32]` | `ref_slice_i32` / `mutref_slice_i32` / `.subslice(1, 3)` |
| Tuple | `(i32, bool)` và `t.0`, `t.1` | `(i32, bool)` / `tuple(1, true)` và `first(t)`, `second(t)` |
| Tham số `self` | `&self`, `&mut self`, `self` | `self: ref_Self`, `self: mutref_Self`, `self: Self` |
| Đối tượng trait động | `&dyn Trait`, `Box<dyn Trait>` | `dyn Trait`, `ref_dyn Trait`, `mutref_dyn Trait`, `dyn_box(...)` |
| Quản lý gói & dựng | `cargo` (`Cargo.toml`, `Cargo.lock`) | `keg` (`Keg.toml`, `Keg.lock`) |

---

## 2. Biến, Hàm và Kiểu dữ liệu Cơ bản

**Rust:**

```rust
fn add_scaled(a: i32, b: i32) -> i64 {
    let base = 10i64;
    let mut acc = (a + b) as i64;
    acc += base;
    acc
}
```

**Zek:**

```zek
fn add_scaled(a: i32, b: i32) -> i64 {
    let base: i64 = i64(10);
    mut acc := i64(a + b);
    acc = acc + base;
    return acc
}
```

Điểm khác biệt quan trọng:
1. Zek dùng `:=` khi suy diễn kiểu và `:` + `=` khi ghi rõ kiểu.
2. Không có toán tử `+=`, `-=` hay `as` cho số nguyên/số thực; dùng `x = x + 1;` và `i64(x)`, `i32(x)`, `u8(x)`, `f32(x)`, `f64(x)` (ép kiểu số thực sang nguyên dùng ngữ nghĩa bão hòa IEEE 754 với `NaN -> 0` trên cả C & LLVM).
3. Không có *tail expression* ngầm ở cuối hàm; luôn kết thúc mọi nhánh bằng `return`.
4. Số học `+`, `-`, `*`, `-x` luôn dùng **tràn vòng bù hai** xác định ở cả debug và release; chia cho `0` và dịch bit ngoài `[0, width)` luôn gây **trap mã `125`**.

---

## 3. Sở hữu, `move(...)` và Mượn (`borrow` / `ref_*` / `mutref_*`)

**Rust:**

```rust
fn borrow_len(s: &String) -> usize { s.len() }
fn take_len(s: String) -> usize { s.len() }

fn demo() -> usize {
    let mut s = String::from("zek");
    let r = &s;
    let l1 = borrow_len(r);
    s.push_str("!");
    l1 + take_len(s)
}
```

**Zek:**

```zek
fn borrow_len(s: ref_str) -> i32 {
    return s.len()
}

fn take_len(s: String) -> i32 {
    return s.len()
}

fn demo() -> i32 {
    let mut s := String::from("zek");
    let r := borrow(s);
    let l1 := borrow_len(r); // NLL kết thúc `r` tại đây
    let _p := s.push_str(borrow(String::from("!")));
    return l1 + take_len(move(s))
}
```

Giống Rust, Zek theo dõi mượn độc lập cho từng trường của `struct`: bạn có thể giữ `borrow(u.name)` đồng thời gọi `u.scores.push(95)`.

---

## 4. `Option<T>`, `Result<T, E>`, `match` và Toán tử `?`

```zek
fn divide(a: i32, b: i32) -> Result<i32, String> {
    if b == 0 {
        return Result::Err(String::from("zero"))
    }
    return Result::Ok(a / b)
}

fn step(x: i32, y: i32) -> Result<i32, String> {
    let v := divide(x, y)?;
    return Result::Ok(v + 1)
}

fn main() -> i32 {
    let r := step(20, 4);
    let out := match r {
        Ok(v) => v,
        Err(e) => e.len() * -1,
    };
    return out
}
```

Lưu ý:
- `match` được chấp nhận tại `return match ...`, `let [mut] x := match ...`, `let [mut] x: T = match ...`, và `x = match ...`.
- Toán tử `?` tự động giải phóng mọi biến sở hữu đã khởi tạo trước đó trong hàm nếu thoát sớm `None` hoặc `Err(e)`.

---

## 5. `trait`, Generics, `dyn Trait` và Vòng lặp `for`

```zek
trait Score {
    fn score(self: ref_Self) -> i32;
}

struct Player { pts: i32 }

impl Score for Player {
    fn score(self: ref_Self) -> i32 {
        return self.pts
    }
}

fn double_score<T: Score>(x: ref_T) -> i32 {
    return x.score() * 2
}

fn main() -> i32 {
    let p := Player(21);
    let rp := borrow(p);
    return double_score::<Player>(rp)
}
```

- Khi gọi hàm tổng quát, luôn truyền rõ tham số kiểu theo cú pháp turbofish (`double_score::<Player>(rp)`).
- Zek chưa có trait `Iterator` hay `for x in vec`; để duyệt `Vec<T>` hoặc slice, dùng vòng lặp chỉ số `for i in 0..v.len() { ... v.get(i) ... }`.

---

## 6. Đối chiếu Hệ sinh thái Công cụ (`keg` vs `cargo`)

| Tác vụ | Rust | Zek (`v1.0.0`) |
| --- | --- | --- |
| Trình biên dịch | `rustc` | `zekc` |
| Quản lý gói & dựng | `cargo` (`Cargo.toml` / `Cargo.lock`) | `keg` (`Keg.toml` / `Keg.lock`) |
| Quản lý toolchain | `rustup` | `zekup` |
| Định dạng mã nguồn | `rustfmt` | `zekfmt` |
| Phân tích tĩnh | `clippy` | `zeklint` (`W001`–`W005`) |
| Sinh tài liệu & doc-test | `rustdoc` / `cargo doc` | `zekdoc` |
| Language Server (IDE) | `rust-analyzer` | `zek-lsp` |
| Kiểm thử | `cargo test` | `zektest` / `KEG_CMD=test keg` (`44` ca tích hợp) |
| Kiểm định UB | `cargo miri test` | `zekub` (`30` ca chuẩn: 12 compile-reject, 8 runtime trap 125, 10 ASan/UBSan sạch) |
| Đo hiệu năng | `cargo bench` | `zekbench` |
| Bảng băm ngẫu nhiên & Mutex RAII | `HashMap` (RandomState) / `MutexGuard` | `std.collections.hashmap_rand` (`hm_new_random`), `std.sync.mutex_guard` (`MutexGuard`, `mutex_with_*`) |
| C FFI & Liên kết | `extern "C"` | Hợp nhất `extern "C"` (`{i32, i64, u8, bool, f32, f64}`) + `ZEK_LINK` trên cả C & LLVM |

---

## 7. Danh sách Điểm Khác biệt Cần Lưu ý khi Chuyển Mã

1. **Không gian tên phẳng sau khi `import`:** Đặt tiền tố riêng cho hàm cấp đỉnh của từng mô-đun để tránh trùng tên khi nạp đồ thị mô-đun.
2. **Đóng gói `struct` & `enum`:** `struct` khởi tạo theo vị trí `S(a, b)`, `enum` bắt buộc mỗi biến thể có `: Type`.
3. **Không bỏ qua ngầm giá trị trả về:** Mọi lời gọi hàm trả giá trị khác `void` phải gán vào biến (`let _z := ...;`).
4. **Dấu `;`:** Đặt `;` sau mọi câu lệnh `let`/`mut`/gán và khai báo `module`/`import`/`const`/`extern`.
