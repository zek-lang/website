# Lộ trình `G1 -> G6`, Kiểm định UB (`zekub`) & Benchmarks (`zekbench`)

Trang này tổng hợp trạng thái nghiệm thu **6 cổng kiểm chứng (`G1`–`G6`)** của Zek `v1.0.0`, ma trận kiểm chứng an toàn bộ nhớ **`zekub`** (22 ca chuẩn + kiểm chứng bẫy LLVM), và số liệu đo đạc thực tế của **`zekbench`**.

---

## 1. Tổng hợp Trạng thái Nghiệm thu 6 Cổng (`G1`–`G6`)

Mọi cổng kiểm chứng đều tuân theo nguyên tắc **điều kiện cần đồng thời (*fail-closed*)** — không có ca kiểm thử bị bỏ qua hay hạ chuẩn khẳng định.

| Cổng | Trạng thái `v1.0.0` | Hạng mục Hoàn thành & Bằng chứng |
| --- | --- | --- |
| **G1 — Hợp nhất `zekc` & nới trần biên dịch** | **Đạt** | Hợp nhất đường ống `flatten -> emit-ir -> ssa -> pass0 -> opt -> emit-ll / emit-c -> link -> run -> bootstrap`; hỗ trợ nguồn tới `16 MiB` (`ZEK_MAX_SRC`), `262.144` token, `256` biến/khối SSA trong ngân sách `64 MiB`. |
| **G2 — Hệ thống kiểu đầy đủ & `dyn Trait`** | **Đạt** | `Option<T>`, `Result<T, E>`, `?`, sở hữu cấp trường trong `struct`, Generics đơn hình hóa, `trait`/`impl`, phân phối động `dyn Trait` (`dyn_box`, `as dyn`, vtable 0 rò rỉ), Closures, Slices, `const fn`, `macro_rules!`, `#[derive(Clone, PartialEq, Eq)]`, `unsafe` & NLL. |
| **G3 — Thư viện chuẩn `std/` & Ứng dụng mẫu** | **Đạt** | `std.core.{math, str}`, `std.os.path`, `std.io.fs`, `std.collections.{hashmap, vecdeque, btreemap}`, `std.crypto.sha256`, `std.encoding.{json, toml}`, `std.fmt.format`, `std.time.clock`, `std.log.logger`, `std.cli.args` và dịch vụ HTTP+KV `prod_kv_server`. |
| **G4 — An toàn `Send`/`Sync` & `async`/`await`** | **Đạt** | Dẫn xuất đệ quy `Send`/`Sync`, `impl !Send`/`!Sync`, `async fn`/`.await`/`block_on` không rò rỉ trên cả Stage 0 & Self-Host; runtime đa luồng C11/POSIX & TCP/HTTP dùng `generational handle` 64-bit (`TSan` sạch). |
| **G5 — Chuỗi công cụ sản xuất thuần Zek & DWARF** | **Đạt** | Trọn bộ `keg`, `zekup`, `zekfmt`, `zeklint`, `zek-lsp`, `zekdoc`, `zektest` viết thuần Zek, kiểm thử sạch ASan+UBSan, kèm phát siêu dữ liệu gỡ lỗi DWARF (`ZEK_DEBUG_INFO=1`) và `wasm32` (`ZEK_TARGET=wasm32`). |
| **G6 — Kiểm định UB, Benchmark & Tự host thuần Zek** | **Đạt** | Điểm bất động tự host `stage2.c == stage3.c` khớp SHA-256 không cần trình thông dịch ngoài; `zekub` đạt 22/22 ca; `zekbench` đối chiếu đa backend; cổng phát hành `release_gate` (Reproducible Build + SBOM `zek-sbom-v1` + Fuzz-Smoke). |

---

## 2. Kiểm định UB & Soundness (`zekub`)

Công cụ **`zekub`** hoạt động theo mô hình kiểm định kiểu Miri ở cấp độ trình biên dịch và thời điểm chạy có Sanitizer. Trước khi công nhận kết quả sạch, `zekub` chạy **chương trình C đối chứng (*Sanitizer Control Probe*)** cố tình ghi ngoài biên (`p[4] = 1` trên vùng 4 phần tử) dưới `-fsanitize=address,undefined` để xác nhận Sanitizer đang thực sự hoạt động.

| Nhóm kiểm định | Số ca | Kết quả | Tiêu chí đạt |
| --- | ---: | --- | --- |
| **`compile_reject_ownership`** | 8 | **8 / 8 PASS** | Từ chối sạch lúc biên dịch (`exit != 0`, không crash) các lỗi use-after-move (`String`, `own_buffer_i32`), double-move (`Vec<i32>`), xung đột `mutref` aliasing, xung đột NLL với slice, trả tham chiếu treo và gọi `unsafe_read_ptr` ngoài khối `unsafe`. |
| **`runtime_traps_oob`** | 7 | **7 / 7 PASS** | Tràn chỉ số mảng cố định, `slice.get`, `slice.subslice`, `Vec.get`, `buffer_set`, dịch bit vượt độ rộng và chia cho `0` đều bẫy tất định với `exit = 125` (`trap:index-out-of-bounds`, `trap:invalid-shift-count`, `trap:division-by-zero`), **0** chẩn đoán ASan/UBSan. |
| **`clean_asan_ubsan_lsan`** | 7 | **7 / 7 PASS** | Closure bắt giữ biến sở hữu, struct hợp thành với mượn cấp trường + NLL, slice + tái mượn NLL, `?` thoát sớm còn biến sở hữu, `unsafe` hợp lệ, `INT_MIN / -1` & `INT_MIN % -1` bao vòng (*wrap*), và vòng lặp kết thúc đều thoát `0`, **0** rò rỉ (`live_bytes == 0` trên `DropVM`/`SSAVM`). |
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

### 3.2. So sánh Đa Backend: Zek C (`-O2`, `-O3`), Zek LLVM (`-O2`, `-O3`) và Baseline `rustc -C opt-level=3`

| Kernel | Cấu hình | Exit Code | Min (ns) | Median (ns) | Mean (ns) | Max (ns) | Throughput (ops/s) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `cpu_sieve_fib_kernel` (20M ops) | Zek C `-O2` | 30 | 119,526,000 | **120,575,000** | 120,563,800 | 122,572,000 | 165,871,863 |
| `cpu_sieve_fib_kernel` (20M ops) | Zek C `-O3` | 30 | 119,280,000 | **120,089,000** | 122,181,600 | 143,710,000 | 166,543,147 |
| `cpu_sieve_fib_kernel` (20M ops) | Zek LLVM (`emit-ll` + `clang -O2`) | 30 | 119,587,000 | **121,529,000** | 122,418,733 | 130,135,000 | 164,569,773 |
| `cpu_sieve_fib_kernel` (20M ops) | Zek LLVM (`emit-ll` + `clang -O3`) | 30 | 119,160,000 | **120,398,000** | 121,122,133 | 124,950,000 | 166,115,716 |
| `cpu_sieve_fib_kernel` (20M ops) | Rust `rustc -C opt-level=3` | 30 | 68,051,041 | **68,766,709** | 69,435,833 | 72,251,708 | 290,838,405 |
| `buffer_scan_kernel` (40M ops) | Zek C `-O2` | 58 | 73,621,000 | **75,011,000** | 75,106,600 | 77,484,000 | 533,255,122 |
| `buffer_scan_kernel` (40M ops) | Zek C `-O3` | 58 | 73,338,000 | **74,413,000** | 74,396,600 | 75,714,000 | 537,540,483 |
| `buffer_scan_kernel` (40M ops) | Zek LLVM (`emit-ll` + `clang -O2`) | 58 | 73,636,000 | **74,159,000** | 74,226,266 | 75,188,000 | 539,381,598 |
| `buffer_scan_kernel` (40M ops) | Zek LLVM (`emit-ll` + `clang -O3`) | 58 | 72,936,000 | **74,080,000** | 74,001,133 | 74,522,000 | 539,956,803 |
| `buffer_scan_kernel` (40M ops) | Rust `rustc -C opt-level=3` | 58 | 23,330,708 | **24,446,875** | 24,673,488 | 30,406,459 | 1,636,200,945 |

### 3.3. Nhận xét Kỹ thuật Khách quan

1. **Tương đồng C và LLVM trên Zek:** Giữa `c-O2`/`c-O3` và `llvm-O2`/`llvm-O3`, thời gian median chênh lệch rất nhỏ (`~0.1%–0.8%`); ở `buffer_scan_kernel`, đường ống `emit-ll` + `clang -O3` đạt median thấp nhất trong các cấu hình Zek (`74.080 ms` so với `74.413 ms` của C `-O3`).
2. **Khoảng cách với `rustc -C opt-level=3`:** Trên vòng lặp số học có phép chia dư `%` và rào kiểm tra bẫy runtime ở mỗi bước lặp, `rustc -O3` nhanh hơn khoảng `1.75x` ở `cpu_sieve_fib_kernel` (`68.767 ms` vs `~120 ms`) và `3.03x` ở `buffer_scan_kernel` (`24.447 ms` vs `~74 ms`) nhờ tối ưu hóa hằng modulo thành nhân nghịch đảo không dấu và loại bỏ kiểm tra bẫy vòng lặp. Đây là hướng cải tiến trọng tâm cho các phiên bản `1.x` tiếp theo ở tầng tối ưu hóa SSA/Pass 0.
