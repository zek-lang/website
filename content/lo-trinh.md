# Lộ trình `G1 -> G6`, Kiểm định UB (`zekub`) & Benchmarks (`zekbench`)

Trang này tổng hợp trạng thái nghiệm thu **6 cổng kiểm chứng (`G1`–`G6`)** của Zek `v1.0.0`, ma trận kiểm chứng an toàn bộ nhớ **`zekub`** (**`30` ca chuẩn** + kiểm chứng bẫy LLVM), bộ kiểm thử tích hợp thuần Zek (**`44` ca**), **`15` mẫu fuzz-smoke**, và số liệu đo đạc thực tế của **`zekbench`** sau mốc tối ưu `71a018e`.

---

## 1. Tổng hợp Trạng thái Nghiệm thu 6 Cổng (`G1`–`G6`)

Mọi cổng kiểm chứng đều tuân theo nguyên tắc **điều kiện cần đồng thời (*fail-closed*)** — không có ca kiểm thử bị bỏ qua hay hạ chuẩn khẳng định.

| Cổng | Trạng thái `v1.0.0` | Hạng mục Hoàn thành & Bằng chứng |
| --- | --- | --- |
| **G1 — Hợp nhất `zekc` & nới trần biên dịch** | **Đạt** | Hợp nhất đường ống `flatten -> emit-ir -> ssa -> pass0 -> opt -> emit-ll / emit-c -> link -> run -> bootstrap`; hỗ trợ nguồn tới `16 MiB` (`ZEK_MAX_SRC`), `>300.000` token, `256` biến/khối SSA trong ngân sách `64 MiB`, xóa ~53 MiB BSS tĩnh đưa mức BSS tĩnh về **`16 KiB`**. |
| **G2 — Hệ thống kiểu đầy đủ & `dyn Trait`** | **Đạt** | `Option<T>`, `Result<T, E>`, `?`, số thực IEEE 754 `f32`/`f64` (ép kiểu bão hòa `NaN -> 0`) trên cả C & LLVM, sở hữu cấp trường trong `struct`, Generics đơn hình hóa, `trait`/`impl`, phân phối động `dyn Trait` (`dyn_box`, `as dyn`, vtable 0 rò rỉ), Closures, Slices, `const fn`, `macro_rules!`, `#[derive(Clone, PartialEq, Eq)]`, `unsafe` & NLL. |
| **G3 — Thư viện chuẩn `std/` & Ứng dụng mẫu** | **Đạt** | `std.core.{math, str}`, `std.os.path`, `std.io.fs`, `std.collections.{hashmap, hashmap_rand (hm_new_random), vecdeque, btreemap}`, `std.sync.{atomic, mutex, mutex_guard (MutexGuard, mutex_with_*)}`, `std.crypto.sha256`, `std.encoding.{json, toml}`, `std.fmt.format`, `std.time.clock`, `std.log.logger`, `std.cli.args` và dịch vụ HTTP+KV `prod_kv_server`. |
| **G4 — An toàn `Send`/`Sync` & `async`/`await`** | **Đạt** | Dẫn xuất đệ quy `Send`/`Sync`, `impl !Send`/`!Sync`, `async fn`/`.await`/`block_on` không rò rỉ trên cả Stage 0 & Self-Host; hợp nhất `extern "C"` (`{i32, i64, u8, bool, f32, f64}`) + `ZEK_LINK` trên backend C & LLVM; runtime đa luồng C11/POSIX & TCP/HTTP dùng `generational handle` 64-bit (`TSan` sạch). |
| **G5 — Chuỗi công cụ sản xuất thuần Zek & DWARF** | **Đạt** | Trọn bộ `keg`, `zekup`, `zekfmt`, `zeklint`, `zek-lsp`, `zekdoc`, `zektest` viết thuần Zek, kiểm thử sạch ASan+UBSan, kèm phát siêu dữ liệu gỡ lỗi **DWARF v4** (`ZEK_DEBUG_INFO=1`) và `wasm32` (`ZEK_TARGET=wasm32`). |
| **G6 — Kiểm định UB, Benchmark & Tự host thuần Zek** | **Đạt** | Điểm bất động tự host `stage2.c == stage3.c` khớp SHA-256 không cần trình thông dịch ngoài; **`44/44` ca kiểm thử** thuần Zek; `zekub` đạt **`30/30` ca**; `zekbench` đối chiếu đa backend; cổng phát hành `release_gate` (Reproducible Build + SBOM `zek-sbom-v1` + **`15` mẫu fuzz-smoke**). |

---

## 2. Kiểm định UB & Soundness (`zekub`)

Công cụ **`zekub`** hoạt động theo mô hình kiểm định kiểu Miri ở cấp độ trình biên dịch và thời điểm chạy có Sanitizer. Trước khi công nhận kết quả sạch, `zekub` chạy **chương trình C đối chứng (*Sanitizer Control Probe*)** cố tình ghi ngoài biên (`p[4] = 1` trên vùng 4 phần tử) dưới `-fsanitize=address,undefined` để xác nhận Sanitizer đang thực sự hoạt động.

| Nhóm kiểm định | Số ca | Kết quả | Tiêu chí đạt |
| --- | ---: | --- | --- |
| **`compile_reject_ownership`** | 12 | **12 / 12 PASS** | Từ chối sạch lúc biên dịch (`exit != 0`, không crash) các lỗi use-after-move (`String`, `own_buffer_i32`), double-move (`Vec<i32>`), xung đột `mutref` aliasing, xung đột NLL với slice, trả tham chiếu treo và gọi `unsafe_read_ptr` ngoài khối `unsafe`. |
| **`runtime_traps_oob`** | 8 | **8 / 8 PASS** | Tràn chỉ số mảng cố định, `slice.get`, `slice.subslice`, `Vec.get`, `buffer_set`, dịch bit vượt độ rộng và chia cho `0` đều bẫy tất định với `exit = 125` (`trap:index-out-of-bounds`, `trap:invalid-shift-count`, `trap:division-by-zero`), **0** chẩn đoán ASan/UBSan. |
| **`clean_asan_ubsan_lsan`** | 10 | **10 / 10 PASS** | Closure bắt giữ biến sở hữu, struct hợp thành với mượn cấp trường + NLL, slice + tái mượn NLL, `?` thoát sớm còn biến sở hữu, `unsafe` hợp lệ, `INT_MIN / -1` & `INT_MIN % -1` bao vòng (*wrap*), và vòng lặp kết thúc đều thoát `0`, **0** rò rỉ (`live_bytes == 0` trên `DropVM`/`SSAVM`). |
| **Bổ sung LLVM OOB Trap** | 1 | **PASS** | Truy xuất vượt biên mảng `[i32; 4]` qua `emit-ll` + `clang -fsanitize=address,undefined` phát `@llvm.trap` dừng an toàn, không lỗi tràn bộ đệm ASan/UBSan. |

---

<a id="benchmark"></a>
## 3. Kết quả Đo hiệu năng Thực tế (`zekbench`)

Môi trường thực nghiệm: `Darwin 27.2.0` (`arm64`), `Apple clang version 21.0.0 (clang-2100.4.1.1)`, đối chứng `rustc 1.100.0 (0ef1bc386 2026-11-09)`, tham số `warmup = 3`, `iterations = 15`.

### 3.1. Hiệu năng 4 Tác vụ Chuẩn Nội tiến trình (`c -O2` vs `c -O3`, đo bằng `clock_mono_ns()`)

| Tác vụ (*Workload*) | Ops / Iter | Checksum | `c-O2` Median (ns) | `c-O2` Throughput (ops/s) | `c-O3` Median (ns) | `c-O3` Throughput (ops/s) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `cpu_sieve_fib` | 540,672 | 384845405 | 269,000 | 2,009,933,085 | 266,000 | 2,032,601,503 |
| `buffer_scan` | 1,048,576 | 614872853 | 83,000 | 12,633,445,783 | 83,000 | 12,633,445,783 |
| `hashmap_churn` | 26,624 | 142725120 | 236,000 | 112,813,559 | 234,000 | 113,777,777 |
| `json_sha256` | 128 | 20096 | 414,000 | 309,178 | 400,000 | 320,000 |

### 3.2. Đối chiếu Thực đo Sau `71a018e`: Zek vs Baseline `rustc -C opt-level=3`

Sau chuỗi tối ưu hóa đường ống LLVM IR (`internal`, `cold` trap, `inbounds`, `!prof`), runtime atomic lock-free và loại bỏ ~53 MiB BSS tĩnh (còn **`16 KiB`**), kết quả đối chiếu trực tiếp với `rustc -C opt-level=3`:

| Tác vụ kiểm chuẩn | Zek (sau `71a018e`) | Rust (`rustc -O3`) | Tỉ lệ (`Zek / Rust`) & Nhận xét |
| --- | ---: | ---: | --- |
| **CPU modulo** | **58.99 ms** | 59.00 ms | **1.00x** — Ngang bằng `rustc -O3`. |
| **`Lanes8`** (cập nhật 8 làn `i64`) | **18.24 ms** | 18.49 ms | **0.99x** — Nhanh hơn nhẹ `rustc -O3`. |
| **Mảng cố định** (`[T; N]`) | **3.91 ms** | 3.90 ms | **1.00x** — Ngang bằng `rustc -O3`. |
| **`AtomicI64`** (lock-free C11) | **3.15 ms** | 3.14 ms | **1.00x** — Ngang bằng `rustc -O3`. |
| **`Vec<i32>`** (mảng động heap) | **2.03 ms** | 0.78 ms | **2.62x** — Còn khoảng cách, nằm trong lộ trình **Opt-5 / Opt-7**. |

### 3.3. Nhận xét Kỹ thuật & Lộ trình Tối ưu `Opt-5` / `Opt-7`

1. **Đạt ngang bằng `rustc -O3` ở 4 nhóm cốt lõi:** Trên các tác vụ tính toán CPU modulo (`58.99 ms` vs `59.00 ms`), `Lanes8` (`18.24 ms` vs `18.49 ms`), mảng cố định (`3.91 ms` vs `3.90 ms`) và `AtomicI64` (`3.15 ms` vs `3.14 ms`), Zek đã xóa bỏ hoàn toàn khoảng cách hiệu năng trước đây nhờ tối ưu SSA/Pass 1–5, gợi ý nhánh lạnh `@llvm.trap` và liên kết nội bộ trong LLVM IR.
2. **Khoảng cách `Vec<i32>` (`2.03 ms` vs `0.78 ms`, `2.62x`) trong lộ trình `Opt-5` / `Opt-7`:** `Vec<i32>` hiện vẫn chịu chi phí gọi hàm trung gian và kiểm tra biên ở mỗi lần truy xuất trong vòng lặp; các pha tối ưu **`Opt-5`** (loại bỏ kiểm tra biên vòng lặp nâng cao / chuyên biệt hóa truy xuất `Vec`) và **`Opt-7`** (hạ trực tiếp thao tác bộ đệm nội tuyến trên backend) sẽ thu hẹp khoảng cách `2.62x` này ở phiên bản kế tiếp.
