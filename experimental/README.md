# Sutra Experimental & Deferred Targets

This document clearly separates Sutra v8.0.0's **verified, native core surface** from **emitted-only / CI-verified targets** and **deferred future work**.

## 1. Verified Core Surface (100% Native / Executed)

These targets and features are real, executable, and verified on this Linux x86-64 environment:

| Target / Feature | Status | Notes |
| --- | --- | --- |
| `target elf` (default) | **Verified (native)** | Standalone statically linked Linux x86-64 ELF64 binary, zero libc, zero external assembler/linker |
| `target ir` | **Verified** | Human-readable Kāraka-IR (K-IR) frame dump across all 6 Kāraka roles |
| `target check` / `--check` | **Verified** | Multi-error structured JSON diagnostics (`line`, `col`, `severity`, `code`, `message`, `hint`; `W001` warnings exit `0` with `"ok": true`) |
| `target sql` | **Verified** | Emits SQL DDL/DML (`CREATE TABLE`, `INSERT`, `DELETE`, `SELECT ... WHERE`), verified with `sqlite3` (or Python `sqlite3` fallback) |
| `target html` | **Verified** | Emits single-file offline reactive HTML/CSS/JS applications |
| `target wasm` | **Verified** | Emits binary WebAssembly (`.wasm`) modules, including the 1,303-byte `site/sutra.wasm` kernel (`19` exports, verified in Node.js) |
| `target qasm` + native quantum sim | **Verified** | OpenQASM 3.0 emission plus native double-precision complex SSE2 state-vector simulation (`h`, `x`, `y`, `z`, `s`, `t`, `cnot`, `cz`, `swap`, `qmeas`, `qprob`, `qprob1`) |
| Bit-for-bit self-hosting | **Verified** | Stage 1 -> Stage 2 -> Stage 3 reproducible build (`sutra == sutra2 == sutra3`) |
| Capability sandbox (`allow` / `deny`) | **Verified (native)** | Static enforcement with *Utsarga–Apavāda* (`deny` overrides `allow`) across screen, input, file, folder, env, os, program, port, db, net, ai, hw, quantum, ffi |

## 2. Cross-Toolchain & Experimental Targets

These targets emit valid output artifacts directly from Sutra's compiler. On minimal hosts without simulators/emulators they are opcode-checked or syntax-inspected; GitHub Actions CI (`ubuntu-latest`) installs `iverilog`, `verilator`, and `qemu-user` to lint, simulate, and execute the Verilog and ARM64 suites:

| Target | Example App | Status | Notes |
| --- | --- | --- | --- |
| `target arm64` | `apps/12_arm64_hello.sutra` | **CI: `qemu-aarch64` / local: opcode-checked** | Emits standalone AArch64 ELF64 (`EM_AARCH64=183`, Linux `svc #0` syscalls `64`/`93`): literal `say`/`show`/`print`, int vars, `plus`/`minus`/`times`, `if`/`when`/`otherwise`, `while`/`for` loops, `to` actions + `give back`, and signed 64-bit `itoa64`. |
| `target verilog` / `verilog_tb` | `apps/14_chip_mac_array.sutra` | **CI: `iverilog` + `verilator` / local: emitted** | Emits Verilog-2001 RTL modules (multi-bit buses, bitwise ops, FSM `state`/`when`/`next`) and matching auto-generated `_tb.v` testbenches. |
| `target cuda` | `apps/11_gpu_kernels_cuda.sutra` | **Emitted only** | Emits CUDA C++ kernel source (`sutra_relu`, `sutra_sigmoid`, `sutra_matmul`). Requires an NVIDIA GPU and `nvcc` to compile and execute. |
| `target wgsl` | `apps/11_gpu_kernels_wgsl.sutra` | **Emitted only** | Emits WebGPU WGSL compute shader source (`relu`, `sigmoid`). Requires a WebGPU runtime/driver or browser GPU host to execute. |

Treat `target cuda` and `target wgsl` as **experimental code generation** until compiled and tested on their target GPU toolchains.

## 3. Deferred Items (Not Implemented in Sutra v8.0.0)

The following items are intentionally out of scope for Sutra v8.0.0 and deferred until dedicated subsystems are built:

- **Native Windows PE32+ `.exe` & macOS Mach-O emitters:** Windows uses WSL2 + browser WASM/PWA; macOS uses OrbStack/Colima/Docker + browser WASM/PWA.
- **Pure-assembly TLS 1.3 / HTTPS:** Native networking currently provides raw TCP / plain HTTP (`serve`, `serve parallel`, `fetch`). Full TLS 1.3 cryptography (X25519/P-256, AES-GCM/ChaCha20-Poly1305, X.509 chain verification) is deferred.
- **Direct X11 / Wayland / Win32 pixel GUI:** Sutra Studio and UI apps use HTML/CSS/JS over local HTTP or `target html` (with an optional Python/browser desktop wrapper), rather than raw display-server protocol clients or software pixel rasterizers.
- **Bare-metal kernel drivers:** Sutra compiles user-space Linux binaries backed by Linux syscalls. Ring-0 interrupt handlers, DMA drivers, bootloaders, and freestanding hardware bring-up are deferred.
