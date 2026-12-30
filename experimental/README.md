# Sutra Experimental & Deferred Targets

This document clearly separates Sutra v6's **verified, native core surface** from **emitted-only / unexecuted experimental targets** and **deferred future work**.

## 1. Verified Core Surface (100% Native / Executed)

These targets and features are real, executable, and verified on this Linux x86-64 environment:

| Target / Feature | Status | Notes |
| --- | --- | --- |
| `target elf` (default) | **Verified (native)** | Standalone statically linked Linux x86-64 ELF64 binary, zero libc, zero external assembler/linker |
| `target ir` | **Verified** | Human-readable Kāraka-IR (K-IR) frame dump across all 6 Kāraka roles |
| `target check` / `--check` | **Verified** | Multi-error structured JSON diagnostics (`line`, `col`, `severity`, `code`, `message`, `hint`) |
| `target sql` | **Verified** | Emits SQL DDL/DML (`CREATE TABLE`, `INSERT`, `DELETE`, `SELECT ... WHERE`), verified with `sqlite3` |
| `target html` | **Verified** | Emits single-file offline reactive HTML/CSS/JS applications |
| `target wasm` | **Verified** | Emits binary WebAssembly (`.wasm`) modules with `i64` arithmetic, conditionals, and recursion (verified in Node.js) |
| `target qasm` + native quantum sim | **Verified** | OpenQASM 3.0 emission plus native double-precision complex SSE2 state-vector simulation (`h`, `x`, `y`, `z`, `s`, `t`, `cnot`, `cz`, `swap`, `qmeas`, `qprob`, `qprob1`) |
| Bit-for-bit self-hosting | **Verified** | Stage 1 -> Stage 2 -> Stage 3 reproducible build (`sutra == sutra2 == sutra3`) |
| Capability sandbox (`allow` / `deny`) | **Verified (native)** | Static enforcement with *Utsarga–Apavāda* (`deny` overrides `allow`) across screen, input, file, folder, env, os, program, port, db, net, ai, hw, quantum, ffi |

## 2. Experimental Targets (Emitted-Only / Unexecuted on This Host)

These targets emit valid output artifacts directly from Sutra's compiler, but they are **not executed end-to-end on this Linux x86-64 VM** because the required target hardware, simulators, or toolchains are not installed:

| Target | Example App | Status | Why Unexecuted / What Is Needed |
| --- | --- | --- | --- |
| `target arm64` | `apps/12_arm64_hello.sutra` | **Emitted + opcode-checked only** | Emits a standalone AArch64 ELF64 binary (`EM_AARCH64=183`, Linux `svc #0` syscalls `64`/`93`). `qemu-aarch64` / ARM64 hardware is not installed; only literal `say`/`show`/`print` output is currently supported. |
| `target cuda` | `apps/11_gpu_kernels_cuda.sutra` | **Emitted only** | Emits CUDA C++ kernel source (`sutra_relu`, `sutra_sigmoid`, `sutra_matmul`). Requires an NVIDIA GPU and `nvcc` to compile and execute. |
| `target wgsl` | `apps/11_gpu_kernels_wgsl.sutra` | **Emitted only** | Emits WebGPU WGSL compute shader source (`relu`, `sigmoid`). Requires a WebGPU runtime/driver or browser GPU host to execute. |
| `target verilog` | `apps/06_cpu_alu_chip.sutra` | **Emitted only** | Emits Verilog-2001 RTL modules. `iverilog` / `verilator` / FPGA synthesis tools are not installed on this VM. |

Treat outputs from these four targets as **experimental code generation** until compiled and tested on their target toolchain or hardware.

## 3. Deferred Items (Not Implemented in Sutra v6)

The following items are intentionally out of scope for Sutra v6 and deferred until dedicated subsystems are built:

- **Pure-assembly TLS 1.3 / HTTPS:** Native networking currently provides raw TCP / plain HTTP (`serve`, `serve parallel`, `fetch`). Full TLS 1.3 cryptography (X25519/P-256, AES-GCM/ChaCha20-Poly1305, X.509 chain verification) is deferred.
- **Direct X11 / Wayland / Win32 pixel GUI:** Sutra Studio and UI apps use HTML/CSS/JS over local HTTP or `target html` (with an optional Python/browser desktop wrapper), rather than raw display-server protocol clients or software pixel rasterizers.
- **Bare-metal kernel drivers:** Sutra compiles user-space Linux x86-64 binaries backed by Linux syscalls. Ring-0 interrupt handlers, DMA drivers, bootloaders, and freestanding hardware bring-up are deferred.

## 4. Note on "Clovia"

No component, file, directory, or reference named **"Clovia"** existed anywhere in this repository (verified via case-insensitive search across the entire repo tree). Nothing was deleted or removed pending clarification from the user.
