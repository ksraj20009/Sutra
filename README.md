# Sutra v5

A self-hosted, plain-English programming language compiled through a single **5-stage Pāṇinian pipeline** (`padaccheda` → `anvaya` → `shodhana` → `anuvada` → `prayoga`) and a unified **Kāraka-IR (K-IR)**.

**Zero external dependencies at compile time or runtime.** The compiler (`./sutra`, ~261 KB) is a statically linked Linux x86-64 ELF64 binary written entirely in Sutra itself (`src/sutra.sutra`)—no Python, no C compiler, no assembler, no linker, and no libc needed.

## Quick Start (One Command)

```bash
chmod +x sutra sutractl

# Compile and run native showcase apps
./sutractl run apps/02_neural_net_xor.sutra
./sutractl run apps/05_quantum_lab.sutra
./sutractl run apps/07_robotics_pid.sutra

# Emit another target from the same unified Kāraka-IR
./sutractl emit apps/06_cpu_alu_chip.sutra build/alu.v
./sutractl emit apps/08_wasm_fib.sutra build/fib.wasm
./sutractl emit apps/10_habit_tracker_ui.sutra build/habits.html
./sutractl emit apps/11_gpu_kernels_cuda.sutra build/kernels.cu
./sutractl emit apps/11_gpu_kernels_wgsl.sutra build/kernels.wgsl
./sutractl emit apps/12_arm64_hello.sutra build/hello.arm64
./sutractl emit apps/05_quantum_grover_qasm.sutra build/grover.qasm
./sutractl emit examples/08_karaka_ir.sutra build/trace.kir

# Verify bit-for-bit self-hosting (sutra == sutra2 == sutra3)
./sutractl self-host

# Run all 74 automated tests
./sutractl test
```

## What Works Today (Honest Status Matrix)

| Domain | Status | Notes |
| --- | --- | --- |
| **Native x86-64 ELF64** | **Verified (native)** | Direct machine-code emission, zero libc, zero section headers |
| **Bit-for-bit self-hosting** | **Verified** | `sutra == sutra2 == sutra3` (`261,053` bytes) |
| **String interpolation `"{var}"`** | **Verified (native)** | Interpolates numbers, decimals, and text inside `show`; leaves JSON literals untouched |
| **Kāraka-IR (`target ir`)** | **Verified** | Explicit K-IR frame dump across all 6 Kāraka roles |
| **Cybersecurity sandboxing** | **Verified** | Static `allow` checks + `deny` overrides (*Utsarga–Apavāda*), incl. `db`, `net`, `ffi`, `quantum`, `hw` |
| **Dynamic heap & `shared map`** | **Verified (native)** | Linux `sys_mmap` growing buffer + FNV-1a auto-rehashing map (10,000-entry stress test) |
| **Multi-file `use` imports** | **Verified (native)** | `sys_openat`/`sys_read` loader with cycle protection |
| **Error recovery (`try:`/`if it fails:`)** | **Verified (native)** | Catches divide-by-zero, overflow, bounds, recursion, OOM |
| **OOP (`trait`, `from`, methods)** | **Verified (native)** | Prefix inheritance, static trait enforcement, `do m on obj` |
| **Persistent DB + SQL** | **Verified (native + SQL)** | `save table`/`load table` (`.sdb` binary format), `delete from ... where`, `target sql` (`sqlite3`-verified) |
| **AI / Tensor ops** | **Verified (native SSE2)** | `dot`, `cosine`, `relu`, `sigmoid`, `matmul`, `nearest` (2-4-1 XOR MLP converges natively) |
| **HTTP Server & TCP Client** | **Verified (native)** | `serve parallel` (forking workers + `wait4` reaper), `reply json`/`plain`/`missing` (404), native `fetch` client |
| **Reactive UI / Binary WASM** | **Verified** | `target html` single-file UI, binary `target wasm` with conditionals & recursion (`fib(20)=6765`, `fact(10)=3628800` in Node.js) |
| **C-ABI & ELF64 `.so` FFI** | **Verified (native)** | Raw `.bin` FFI + pure-Sutra ELF64 `.so` loader (`stdlib/so_loader.sutra` via `readfile`, `map_exec`, `call_addr`) |
| **Real-time robotics loops** | **Verified (native)** | `clock_gettime`/`clock_nanosleep` absolute monotonic period + static determinism check + PID convergence |
| **Quantum computing** | **Verified (native + QASM)** | `h`, `x`, `y`, `z`, `s`, `t`, `cnot`, `cz`, `swap`, `qmeas` collapse & renormalize, Grover 2-qubit search (`P(\|11>)=1`), OpenQASM 3.0 |
| **Chip / Verilog RTL** | **Emitted only** | `target verilog` emits Verilog-2001 (`iverilog`/`verilator` not installed on this VM) |
| **ARM64 (`target arm64`)** | **Emitted + opcode-verified** | Static AArch64 ELF64 (`EM_AARCH64=183`, `svc #0` syscalls `64`/`93`); decoded in Python (`qemu-aarch64` not installed on this VM) |
| **GPU (`target cuda` / `wgsl`)** | **Emitted only** | Emits CUDA C++ (`sutra_relu`/`sutra_sigmoid`/`sutra_matmul`) and WebGPU WGSL shaders (no GPU/`nvcc` on this VM) |

## Repository Layout

- `sutra` — Verified Stage-2/3 self-hosted Linux x86-64 compiler binary (`261,053` bytes)
- `src/sutra.sutra` — Full self-hosted compiler source (written in Sutra)
- `seed/sutra-v3` — Archived v3 binary used once to bootstrap v4 (not required for ongoing self-hosting)
- `stdlib/` — Pure-Sutra standard library:
  - `math.sutra` (`abs_of`, `min_of`, `max_of`, `clamp_val`, `sign_of`, `power_of`, `gcd_of`, `lcm_of`, `is_prime`, `factorial_of`, `fib_of`, Taylor `sin_of`/`cos_of`)
  - `text.sutra` (`count_byte`, `contains_text`, `uppercase_into`, `lowercase_into`, `trim_into`, `equals_ic`)
  - `json.sutra` (`json_get` flat JSON field extractor)
  - `so_loader.sutra` (pure-Sutra ELF64 `PT_LOAD` / `PT_DYNAMIC` / `SHT_DYNSYM` shared library loader)
- `apps/` — 12 showcase apps (plus SQL/QASM/HTTP/WGSL/HTML playground companions):
  1. `01_todo_db.sutra` & `01_todo_sql.sutra` — Persistent `.sdb` CRUD & SQL export
  2. `02_neural_net_xor.sutra` — 2-4-1 MLP trained with backprop in native SSE2
  3. `03_vector_rag.sutra` — Local semantic search (`cosine`/`nearest`)
  4. `04_web_dashboard.sutra` & `04_http_client.sutra` — Parallel multi-route HTTP server + native TCP client
  5. `05_quantum_lab.sutra` & `05_quantum_grover_qasm.sutra` — Bell, GHZ, phase identities, `swap`, Grover's 2-qubit search, `qmeas` collapse, OpenQASM 3.0
  6. `06_cpu_alu_chip.sutra` — 8-bit counter/ALU chip → Verilog-2001
  7. `07_robotics_pid.sutra` — Real-time monotonic PID controller (25 cycles × 5 ms)
  8. `08_wasm_fib.sutra` & `08_wasm_playground.html` — Recursive WASM (`fib`/`fact`/`quad_plus_one`) + offline interactive browser playground
  9. `09_json_kv_cli.sutra` — `shared map` + `shared heap` + `stdlib/json.sutra` + `stdlib/text.sutra`
  10. `10_habit_tracker_ui.sutra` — Single-file reactive HTML habit tracker
  11. `11_gpu_kernels_cuda.sutra` & `11_gpu_kernels_wgsl.sutra` — CUDA & WebGPU WGSL shaders
  12. `12_arm64_hello.sutra` — Standalone statically linked AArch64 ELF64 binary
- `examples/` — v4 domain demos + original `examples/v3/` programs
- `tests/run_tests.sh` — 74 automated tests (self-hosting, native execution, target validation, `.so` loader, security denies, and all 12 apps)
- `sutractl`, `Makefile`, `.github/workflows/ci.yml` — Runner, build automation, and CI
- `docs/karaka_ir.md`, `docs/language_spec.md` — Architecture & syntax references
