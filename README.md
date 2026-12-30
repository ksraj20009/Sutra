# Sutra v4

A self-hosted, plain-English programming language compiled through a single **5-stage Pāṇinian pipeline** (`padaccheda` → `anvaya` → `shodhana` → `anuvada` → `prayoga`) and a unified **Kāraka-IR (K-IR)**.

**Zero external dependencies at compile time or runtime.** The compiler (`./sutra`, ~214 KB) is a statically linked Linux x86-64 ELF64 binary written entirely in Sutra itself (`src/sutra.sutra`)—no Python, no C compiler, no assembler, no linker, and no libc needed.

## Quick Start (One Command)

```bash
chmod +x sutra sutractl

# Compile and run a program natively
./sutractl run examples/01_core_v4.sutra
./sutractl run examples/06_quantum_bell.sutra

# Emit another target from the same unified Kāraka-IR
./sutractl emit examples/05_chip_counter.sutra build/counter.v
./sutractl emit examples/03_web_ui.sutra build/app.html
./sutractl emit examples/04_wasm_math.sutra build/math.wasm
./sutractl emit examples/08_karaka_ir.sutra build/trace.kir

# Verify bit-for-bit self-hosting (sutra == sutra2 == sutra3)
./sutractl self-host

# Run all automated tests
./sutractl test
```

## What Works Today (Honest Status Matrix)

| Domain | Status | Notes |
| --- | --- | --- |
| **Native x86-64 ELF64** | **Working (native)** | Direct machine-code emission, zero libc, zero section headers |
| **Bit-for-bit self-hosting** | **Verified** | `./sutra < src/sutra.sutra > sutra2 && cmp sutra sutra2` |
| **Kāraka-IR (`target ir`)** | **Working** | Explicit K-IR frame dump across all 6 Kāraka roles |
| **Cybersecurity sandboxing** | **Working** | Static `allow` checks + `deny` overrides (*Utsarga–Apavāda*) |
| **Dynamic heap & `shared map`** | **Working (native)** | Linux `sys_mmap` growing buffer + FNV-1a auto-rehashing map |
| **Multi-file `use` imports** | **Working (native)** | `sys_openat`/`sys_read` loader with cycle protection |
| **Error recovery (`try:`/`if it fails:`)** | **Working (native)** | Catches divide-by-zero, overflow, bounds, recursion, OOM |
| **OOP (`trait`, `from`, methods)** | **Working (native)** | Prefix inheritance, static trait enforcement, `do m on obj` |
| **SQL / Table DB** | **Working (native + SQL)** | Native in-memory table queries + `target sql` (`sqlite3`-verified) |
| **AI / Tensor ops** | **Working (native SSE2)** | `dot`, `cosine`, `relu`, `sigmoid`, `matmul`, `nearest` |
| **Web / HTTP / UI / WASM** | **Working** | Native HTTP (`reply`/`json`/`plain`), `target html`, binary `target wasm` (`Node.js`-verified) |
| **C-ABI FFI** | **Working (raw `.bin`)** | Calls compiled SysV AMD64 position-independent C functions via `mmap(PROT_RWX)` |
| **Chip / Verilog RTL** | **Working (emitted)** | `target verilog` emits synthesizable Verilog-2001 (`module`, `wire`, `always @(posedge clk)`) |
| **Real-time robotics loops** | **Working (native)** | `clock_gettime`/`clock_nanosleep` absolute monotonic period + static determinism check |
| **Quantum computing** | **Working (native + QASM)** | `target qasm` (OpenQASM 3.0) + exact SSE2 complex state-vector simulator (1–8 qubits) |

### Not Built Yet (Future Roadmap)
- Native **ARM64 (`aarch64`)** codegen (Android/Termux/Apple Silicon)
- Native **GPU kernels** (CUDA/PTX/Vulkan compute)
- Full dynamic `.so` / `dlopen` symbol resolution via `PT_INTERP` / `PT_DYNAMIC`
- Persistent on-disk SQLite/B-tree engine for `shared table` and concurrent multi-client HTTP
- Bare-metal OS kernel driver bindings

## Repository Layout

- `sutra` — Verified Stage-2/3 self-hosted Linux x86-64 compiler binary
- `src/sutra.sutra` — Full self-hosted compiler source (written in Sutra)
- `seed/sutra-v3` — Archived v3 binary used once to bootstrap v4 (not required for ongoing self-hosting)
- `stdlib/` — Sutra standard library (`math.sutra`, `text.sutra`)
- `examples/` — v4 domain demos + original `examples/v3/` programs
- `tests/run_tests.sh` — End-to-end automated test suite (self-hosting, native execution, target validation, negative security checks)
- `sutractl`, `Makefile`, `.github/workflows/ci.yml` — Runner, build automation, and CI
- `docs/karaka_ir.md`, `docs/language_spec.md` — Architecture & syntax references
