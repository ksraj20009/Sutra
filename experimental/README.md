# Sutra Experimental & Deferred Targets

This document clearly separates Sutra v10.0.0's **verified, native core surface** from **CI-verified cross-OS / hardware targets** and **deferred future work**.

## 1. Verified Core Surface (100% Native / Executed)

These targets and features are real, executable, and verified on this Linux x86-64 environment:

| Target / Feature | Status | Notes |
| --- | --- | --- |
| `target elf` (default) | **Verified (native)** | Standalone statically linked Linux x86-64 ELF64 binary, zero libc, zero external assembler/linker |
| `target ir` | **Verified** | Human-readable Kāraka-IR (K-IR) frame dump across all 6 Kāraka roles |
| `target check` / `--check` | **Verified** | Multi-error structured JSON diagnostics (`line`, `col`, `severity`, `code`, `message`, `hint`; `W001` warnings exit `0` with `"ok": true`) |
| `target sql` | **Verified** | Emits SQL DDL/DML (`CREATE TABLE`, `INSERT`, `DELETE`, `SELECT ... WHERE`), verified with `sqlite3` (or Python `sqlite3` fallback) |
| `target html` | **Verified** | Emits single-file offline reactive HTML/CSS/JS applications |
| `target wasm` | **Verified** | Emits binary WebAssembly (`.wasm`) modules, including the 1,303-byte `site/sutra.wasm` kernel (`31` exports, verified in Node.js) |
| `target qasm` + native quantum sim | **Verified** | OpenQASM 3.0 emission plus native double-precision complex SSE2 state-vector simulation (`h`, `x`, `y`, `z`, `s`, `t`, `cnot`, `cz`, `swap`, `qmeas`, `qprob`, `qprob1`) |
| Bit-for-bit self-hosting | **Verified** | Stage 1 -> Stage 2 -> Stage 3 reproducible build (`sutra == sutra2 == sutra3`) |
| Capability sandbox (`allow` / `deny` / `allow all`) | **Verified (native)** | Static enforcement with *Utsarga–Apavāda* (`deny` overrides `allow`, including `allow all`) across screen, input, file, folder, env, os, program, port, db, net, ai, hw, quantum, ffi |
| Linux multi-threading & zero-copy I/O | **Verified (native)** | `spawn`/`join` (`sys_clone` + `futex`), `mmap file`/`munmap file`, raw `peek`/`poke`/`inb`/`outb`, CPUID-gated AVX2 `dot`/`matmul` (with SSE2 fallback) |
| Timeout TCP/UDP sockets | **Verified (native)** | `connect_timeout`, `udp_socket`, `recv_timeout`, `socket_send`, `socket_close` (`allow net`) |
| Pure-Sutra v9 domains | **Verified (native)** | `stdlib/llm.sutra` (BPE, Causal Self-Attention, AdamW, `SLLM` + `GGUF` v3 F32), `stdlib/media.sutra` (RGBA, AA lines, 3D cube, PPM/BMP/PNG, `.y4m` video), `stdlib/crypto.sutra` (SHA-256, HMAC-SHA256, ChaCha20, Base64, Hex), defensive `stdlib/cyber.sutra`, `stdlib/crypto_tls.sutra` (RFC 5869 HKDF-SHA256, RFC 8439 Poly1305 & ChaCha20-Poly1305 AEAD, RFC 7748 X25519 ECDHE) |

## 2. Cross-OS, Hardware & GPU Targets

| Target | Status | Notes |
| --- | --- | --- |
| `target win64` | **Emitted + CI: `windows-latest` execution** | Standalone Windows x86-64 PE32+ `.exe` (DOS stub + PE32+ + `.text` + `.idata` importing `KERNEL32.DLL` `GetStdHandle`/`WriteFile`/`ExitProcess`). Verified by header/objdump locally and executed on `windows-latest` in CI. |
| `target macos_arm64` | **Emitted + CI: `macos-latest` execution** | Mach-O 64-bit (`MH_MAGIC_64`, `0x0100000C`, `LC_MAIN`). Ad-hoc signed (`codesign -f -s -`) and executed on `macos-latest` in CI. |
| `target macos_x64` | **Emitted + opcode-checked** | Mach-O 64-bit (`MH_MAGIC_64`, `0x01000007`, `LC_MAIN`, BSD syscalls). Header and opcode-checked locally and in CI. |
| `target freestanding` | **Emitted + header/disasm-checked** | Bare-metal ELF32 Multiboot2 kernel image (zero Linux syscalls, VGA `0xB8000` + serial COM1 `0x3F8`). Bootable via GRUB2/QEMU Multiboot2 ISO (not booted in CI without GRUB ISO image). |
| `target arm64` | **CI: `qemu-aarch64` / local: opcode-checked** | Standalone AArch64 ELF64 (`EM_AARCH64=183`, Linux `svc #0` syscalls `64`/`93`): strings, ints, `plus`/`minus`/`times`, `if`/`when`/`otherwise`, `while`/`for`, `to` actions + `give back`, `itoa64`. |
| `target verilog` / `verilog_tb` | **CI: `iverilog` + `verilator` / local: emitted** | Verilog-2001 RTL modules (multi-bit buses, bitwise ops, FSM `state`/`when`/`next`) and matching auto-generated `_tb.v` testbenches. |
| `target cuda` | **Real AST/K-IR codegen (emitted only)** | Lowers user-defined `to` actions and referenced K-IR tensor ops (`matmul`, `relu`, `sigmoid`) into CUDA C++ kernels. Requires an NVIDIA GPU and `nvcc` to execute. |
| `target wgsl` | **Real AST/K-IR codegen (emitted only)** | Lowers user-defined `to` actions and referenced K-IR tensor ops (`relu`, `sigmoid`) into WebGPU WGSL compute shaders. Requires a WebGPU runtime/driver to execute. |

## 3. Deferred Items (Not Implemented in Sutra v10.0.0)

- **Pure-assembly TLS 1.3 / HTTPS:** Native networking currently provides raw TCP/UDP sockets with timeouts and plain HTTP (`serve`, `serve parallel`, `fetch`). Full TLS 1.3 cryptography (X25519/P-256, AES-GCM/ChaCha20-Poly1305, X.509 verification) is deferred.
- **Native X11 / Wayland / Win32 windowing GUI:** Sutra now includes a pure-Sutra RGBA software framebuffer and image/video writers (`stdlib/media.sutra`), while interactive UI continues to use Sutra Studio / `target html`.
- **Full self-hosted compiler binaries for Windows/macOS/ARM64:** The cross-OS emitters compile Sutra programs *from Linux x86-64* into PE32+, Mach-O 64, and AArch64 binaries, while the full self-hosted `./sutra` compiler executable itself remains Linux x86-64 ELF64 (plus `site/sutra.wasm` in the browser).
- **Compressed PNG / H.264/MP4 encoding:** `stdlib/media.sutra` emits lossless uncompressed PNG (zlib stored blocks + CRC-32 + Adler-32), BMP, PPM, and YUV4MPEG2 (`.y4m`) video directly readable by FFmpeg/VLC.
- **Offensive network scanning / fuzzing:** `stdlib/cyber.sutra` intentionally provides defensive-only auditing (loopback-only port check, single-request HTTP security-header posture audit, binary header/strings inspection, and local secret marker scanning).

> **TLS 1.3 scope note:** `stdlib/crypto_tls.sutra` implements and RFC-verifies the core cryptographic primitives (HKDF-SHA256, Poly1305, ChaCha20-Poly1305 AEAD, X25519 ECDHE). Full TLS 1.3 wire record framing, handshake state machine, and X.509 root CA trust store remain deferred.
