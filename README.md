<p align="left">
  <img src="assets/sutra_logo.png" alt="Sutra logo" width="72">
</p>

# Sutra v10.0.0 + Sutra Studio

A self-hosted, plain-English programming language compiled through a single **5-stage Pāṇinian pipeline** (`padaccheda` → `anvaya` → `shodhana` → `anuvada` → `prayoga`) and a unified **Kāraka-IR (K-IR)**, paired with **Sutra Studio** (calm 3-zone white/black offline desktop & mobile PWA IDE) and the **universal `sutra.wasm` Browser Playground**.

**Zero external dependencies at compile time or runtime.** The compiler (`./sutra`, **501,527 bytes**, `Sutra v10.0.0`) is a statically linked Linux x86-64 ELF64 binary written entirely in Sutra itself (`src/sutra.sutra`)—no Python, no C compiler, no assembler, no linker, and no libc needed.

**Links & Downloads:** [GitHub (`ksraj20009/sutra-lang`)](https://github.com/ksraj20009/sutra-lang) · [Sutra (`ksraj20009/Sutra`)](https://github.com/ksraj20009/Sutra) · [Live Playground (`sutra.wasm`)](https://ksraj20009.github.io/sutra-lang/playground.html) · [Download Center & Offline PWA](https://ksraj20009.github.io/sutra-lang/) · [Latest Release](https://github.com/ksraj20009/sutra-lang/releases/latest)

## Quick Start

```bash
chmod +x sutra sutractl

# Run Sutra v10.0.0 showcase apps (LLM, 3D video, defensive security, AI sandbox)
./sutractl run apps/16_mini_llm_train.sutra
./sutractl run apps/17_3d_video_renderer.sutra
./sutractl run apps/18_sec_audit_suite.sutra
./sutractl run apps/15_ai_agent_sandbox.sutra
./sutractl run apps/13_os_file_manager.sutra

# Run live AI agent sandbox benchmark (Sutra static ELF64 vs Python 3)
bash scripts/bench_sandbox.sh

# List all 20 bundled pure-Sutra libraries (native zero-libc --libs)
./sutra --libs
./sutractl libs

# Live check (warnings W001 exit 0 with ok:true), watch mode, & interactive REPL
./sutractl check apps/16_mini_llm_train.sutra
./sutractl check --json apps/16_mini_llm_train.sutra
./sutractl watch apps/13_os_file_manager.sutra
./sutractl repl

# Launch Sutra Studio (local IDE on http://127.0.0.1:7420)
./sutractl studio
./sutractl studio --port 7420 --desktop

# Emit native cross-OS, bare-metal, GPU, hardware, web, DB & quantum targets
./sutractl emit apps/14_chip_mac_array.sutra build/mac_array.v
sed 's/^target verilog$/target verilog_tb/' apps/14_chip_mac_array.sutra | ./sutra > build/mac_array_tb.v
./sutractl emit apps/01_todo_sql.sutra build/todos.sql
./sutractl emit src/sutra_vm_wasm.sutra build/sutra.wasm
./sutractl emit apps/10_habit_tracker_ui.sutra build/habits.html
./sutractl emit apps/05_quantum_grover_qasm.sutra build/grover.qasm
./sutractl emit examples/08_karaka_ir.sutra build/trace.kir

# Cross-OS native emitters (run from Linux x86-64 ./sutra)
printf 'target win64\nallow screen\nsay "Hello Win64!"\n' | ./sutra > build/hello.exe
printf 'target macos_arm64\nallow screen\nsay "Hello macOS ARM64!"\n' | ./sutra > build/hello_arm64
printf 'target macos_x64\nallow screen\nsay "Hello macOS x64!"\n' | ./sutra > build/hello_x64
printf 'target freestanding\nallow all\nsay "Sutra Kernel OK"\n' | ./sutra > build/kernel.elf

# Verify bit-for-bit self-hosting (sutra == sutra2 == sutra3) & tests
./sutractl self-host
./sutractl test
```

Direct compiler CLI flags (`./sutra --help`): *(no args)* (stdin → stdout), `--version` (`Sutra v10.0.0`), `--help`/`-h`, `--libs`, `--check [<file>]`, `--check-json [<file>]` (`--check --json`).

## Sutra v10.0.0 Highlights

- **Unified Official Logo & Decluttered UI:** Identical `S + line` emblem (`viewBox="0 0 32 32"`) across `assets/`, `site/`, Sutra Studio, `/favicon.ico`, and Playground (`assets/sutra_social_preview.png` included for GitHub Social preview). Studio now uses a calm 42px single-row toolbar with native `More` popover, collapsible Path & Scope `<details>`, zero duplicate headers, and legible dark-mode contrast.
- **ARM64 + macOS ARM64 Parity:** Shared `a64_` backend adds `divided by` (`sdiv`), `remainder` (`sdiv`+`msub`), bitwise (`bit_and`/`bit_or`/`bit_xor`/`shift_left`/`shift_right`), `increase`/`decrease`, and `shared list` indexing on both Linux/Android ARM64 and Apple Silicon `macos_arm64`.
- **Rich `target html` UI:** Adds `ui input`, `ui select`, `ui list`, `ui table`, `ui image`, and `ui style` with HTML escaping and plain white/black `prefers-color-scheme: dark` defaults.
- **Pure-Sutra TLS 1.3 Crypto Primitives (`stdlib/crypto_tls.sutra`):** RFC 5869 HKDF-SHA256, RFC 8439 Poly1305 & ChaCha20-Poly1305 AEAD (tamper-rejecting), and RFC 7748 X25519 ECDHE verified in `apps/19_tls_crypto_lab.sutra`. *(Full TLS 1.3 wire record handshake & X.509 CA trust store remain deferred.)*
- **Tooling DX:** `./sutractl fmt [--check] <file.sutra...>` auto-formatter, `./sutractl new <name>` project scaffold, and stdlib quick-fix hints for `llm`, `media`, `crypto`, `cyber`, and `crypto_tls`.

### Prior v9.0.0 Foundation

- **Phase 1 — Unrestricted Mode & Cross-OS / Bare-Metal Native Emitters (`src/sutra.sutra`):**
  - `allow all` grants all capabilities in one line while preserving *Utsarga–Apavāda* explicit `deny` overrides.
  - `0x...` hex literals, native x86-64 bitwise operators (`bit_and`, `bit_or`, `bit_xor`, `shift_left`, `shift_right`, `bit_not`), and hardware MMIO / port primitives (`peek`/`peek8`/`peek64`, `poke`/`poke8`/`poke64`, `inb`/`outb`, gated by `allow hw` or `allow all`).
  - **`target win64`**: standalone Windows x86-64 PE32+ `.exe` (DOS stub, PE header, `.text`, `.idata` importing `KERNEL32.DLL` `GetStdHandle`/`WriteFile`/`ExitProcess`). Executed on `windows-latest` in CI.
  - **`target macos_arm64` / `target macos_x64`**: standalone Mach-O 64-bit (`MH_MAGIC_64`, `LC_MAIN`). `macos_arm64` is ad-hoc signed and executed on `macos-latest` in CI.
  - **`target freestanding`**: bare-metal Multiboot2 ELF32 kernel image (zero Linux syscalls, VGA `0xB8000` + COM1 `0x3F8` output).
- **Phase 2 — Multi-Threading, AVX2 Kernels, Real GPU AST Codegen & Pure-Sutra LLM Engine:**
  - Native Linux multi-threading via **`spawn` / `join`** (`sys_clone` + `CLONE_CHILD_CLEARTID` + `sys_futex`).
  - Zero-copy file mapping via **`mmap file` / `munmap file`** (`sys_openat` + `fstat` + `sys_mmap`).
  - CPUID-gated **AVX2** `dot` and `matmul` kernels with automatic **SSE2 fallback** when AVX2/OSXSAVE is absent.
  - **`target cuda` & `target wgsl`** now lower user-defined `to` actions and referenced K-IR tensor operations directly into custom kernels (no static boilerplate).
  - **[`stdlib/llm.sutra`](stdlib/llm.sutra)** + **[`apps/16_mini_llm_train.sutra`](apps/16_mini_llm_train.sutra)**: BPE tokenizer, LayerNorm, Softmax, Causal Self-Attention, analytical backprop + Cross-Entropy loss, AdamW optimizer, autoregressive generation, exact `SLLM` save/reload, and IEEE-754 F32 **GGUF v3** export (converges from loss `2.72 → 0.28` in `0.20s` native).
- **Phase 3 — Graphics, Image & Video Creation Engine:**
  - **[`stdlib/media.sutra`](stdlib/media.sutra)** + **[`apps/17_3d_video_renderer.sutra`](apps/17_3d_video_renderer.sutra)**: RGBA framebuffer, source-over alpha blending, vertical gradients, Xiaolin Wu anti-aliased lines, circles, filled triangles/polygons, 3D perspective projection with painter's sort, **PPM (`P6`)**, **BMP (24-bit)**, **uncompressed RGBA PNG** (CRC-32 + zlib/Adler-32 verified), and **YUV4MPEG2 (`.y4m`)** video output (60 unique rotating 3D frames rendered in `45 ms`).
- **Phase 4 — Cryptography, Timeout Sockets & Defensive Security Audit Toolkit:**
  - **[`stdlib/crypto.sutra`](stdlib/crypto.sutra)**: pure-Sutra Hex, Base64 (RFC 4648), **SHA-256** (FIPS 180-4), **HMAC-SHA256** (RFC 2104/4231), and **ChaCha20** (RFC 8439) verified bit-for-bit against standard test vectors.
  - Native raw TCP/UDP sockets with timeouts (`connect_timeout`, `udp_socket`, `recv_timeout`, `socket_send`, `socket_close`, gated on `allow net`).
  - **[`stdlib/cyber.sutra`](stdlib/cyber.sutra)** + **[`apps/18_sec_audit_suite.sutra`](apps/18_sec_audit_suite.sutra)** *(defensive-only)*: loopback-only port readiness check (`127.0.0.1`/`localhost`/`::1`, remote rejected with `-2`), single-request HTTP security-header posture audit, ELF64/PE32+ header & ASCII strings inspector, and local secret marker scanner.

## Commercial Wedge: Zero-Dependency AI Agent Sandbox

Sutra compiles untrusted AI-generated code into tiny static binaries enforcing *Utsarga–Apavāda* capability rules (`deny` overrides `allow`) at compile time — no Docker daemon, no Python VM, and no libc. Measured live with `bash scripts/bench_sandbox.sh` on [`apps/15_ai_agent_sandbox.sutra`](apps/15_ai_agent_sandbox.sutra):

| Metric | Sutra v10.0.0 (Static ELF64) | Python 3 (Host) | Docker Container (Ref.) |
| --- | --- | --- | --- |
| **Binary / Runtime Size** | **`14,568 bytes`** (~14.2 KB, 0 shared libs) | System interpreter + stdlib | Tens–hundreds MB image* |
| **Avg Cold-Start (20 runs)** | **sub-millisecond** (host-measured via `bench_sandbox.sh`) | ~8–23 ms | ~100–500+ ms* |
| **Compile-Time Blocking** | `file write`, `net fetch`, `subprocess`, `deny override` → **4/4 BLOCKED** | Unblocked by default | Runtime namespace/seccomp |

*\*Docker numbers are general external reference estimates; Docker was not run inside this host.*

## Cross-Platform Support (Honest Matrix)

No fake installers are shipped. Cross-OS native executables (`win64`, `macos_arm64`, `macos_x64`, `arm64`, `freestanding`) are emitted by `./sutra` on Linux x86-64.

| Platform | Status | How to Use |
| --- | --- | --- |
| **Linux x86-64** | **Full native compiler + runtime** | Run [`install/linux/install.sh`](install/linux/install.sh) or download `sutra-v10.0.0-linux-x86_64.tar.gz` / `.zip` |
| **Windows 10/11** | **Native `target win64` `.exe` emitter + WSL2/WASM** | Emit standalone PE32+ `.exe` via `target win64` (CI-executed on `windows-latest`), or use [`install/windows/`](install/windows/) & the `sutra.wasm` Playground |
| **macOS** | **Native `target macos_arm64`/`macos_x64` emitters + Container/WASM** | Emit Mach-O 64 binaries (`macos_arm64` CI-executed on `macos-latest`), or use [`install/macos/install_macos.sh`](install/macos/install_macos.sh) & Safari **Add to Dock** |
| **Chromebook** | **Crostini native + WASM/PWA** | x86-64 Crostini runs [`install/linux/install.sh`](install/linux/install.sh) natively; ARM Chromebooks use the Playground / offline Chrome PWA |
| **Android** | **Offline PWA + WASM + `target arm64`** | Open the `sutra.wasm` Playground, install from Chrome (**⋮ → Install app**), or see [`install/android-termux/INSTALL.md`](install/android-termux/INSTALL.md); no `.apk` yet |
| **iOS (iPhone / iPad)** | **Safari PWA + WASM** | Open the Playground or **Share → Add to Home Screen** (see [`install/ios/INSTALL.md`](install/ios/INSTALL.md)); no App Store app yet |

## 20 Pure-Sutra Standard Libraries (`stdlib/`)

| Category | Library | Key Exports | Required Capability |
| --- | --- | --- | --- |
| **Core** | `text.sutra` | `count_byte`, `contains_text`, `uppercase_into`, `lowercase_into`, `trim_into`, `equals_ic` | none |
| **Core** | `defs_starter.defs.sutra` | `APP_LABEL`, `DEFAULT_LIMIT`, `TAX_RATE_PCT`, `BUILD_MODE`, `abs_val`, `clamp_int`, `pct_of`, `is_even`, `tag_label` | none |
| **Math** | `math.sutra` | `abs_of`, `min_of`, `max_of`, `clamp_val`, `sign_of`, `power_of`, `gcd_of`, `lcm_of`, `is_prime`, `factorial_of`, `fib_of`, `sin_of`, `cos_of` | none |
| **Math** | `stats.sutra` | `arr_sum`, `arr_mean`, `arr_var`, `arr_min`, `arr_max`, `arr_range` | none |
| **Data** | `data_structures.sutra` | `stk_init`/`stk_push`/`stk_pop`/`stk_size`, `q_init`/`q_push`/`q_pop`/`q_size`, `lin_search`, `bin_search`, `sort_ints` | none |
| **Data** | `hash.sutra` | `fnv1a_64`, `djb2_hash`, `checksum_sum` *(non-cryptographic, overflow-safe)* | none |
| **Test** | `test.sutra` | `test_begin`, `assert_eq`, `assert_true`, `assert_near`, `test_report` | `allow screen` |
| **OS** | `os.sutra` | `os_arg_count`, `os_get_arg`, `os_get_env`, `os_cwd`, `os_chdir`, `os_list_dir`, `os_has_file`, `os_ensure_folder`, `os_write_file`, `os_rename`, `os_delete`, `os_join_path`, `os_entry_count` | `allow os`, `allow env` |
| **OS** | `time.sutra` | `time_parse_ms`, `time_now_ms`, `timer_start`, `timer_elapsed_ms` | `allow program "date"` |
| **AI** | `ai.sutra` | `clip_dec`, `mse_loss`, `l2_dist_sq`, `linear_step`, `ai_dot`, `ai_cosine`, `ai_relu`, `ai_sigmoid` | `allow ai` |
| **AI** | `llm.sutra` | `llm_bpe_train`/`encode`/`decode`, `llm_init`, `llm_forward`, `llm_backward`, `llm_adamw_step`, `llm_build_sllm`, `llm_load_sllm_ptr`, `llm_build_gguf` | `allow ai`, `allow file` |
| **Graphics** | `media.sutra` | `media_init`, `media_clear`, `media_blend_px`, `media_gradient_v`, `media_line_aa`, `media_circle`, `media_fill_circle`, `media_fill_tri`, `media_polygon`, `media_draw_cube`, `media_encode_ppm`/`bmp`/`png`, `media_y4m_begin`/`append_frame` | none |
| **Security** | `crypto.sutra` | `crypto_hex_encode`/`decode`, `crypto_b64_encode`/`decode`, `crypto_sha256`, `crypto_hmac_sha256`, `crypto_chacha20_block`/`xor` | none |
| **Security** | `cyber.sutra` | `cyber_is_loopback`, `cyber_check_local_port`, `cyber_audit_http_headers`, `cyber_inspect_elf64`, `cyber_inspect_pe32p`, `cyber_extract_strings`, `cyber_scan_secrets` | `allow net`, `allow hw` |
| **Quantum** | `quantum.sutra` | `q_is_close`, `q_bell_valid`, `q_norm_ok` | `allow quantum` *(pairing)* |
| **Hardware** | `hardware.sutra` | `pid_step`, `slew_limit`, `deadband`, `pwm_clamp`, `bit_is_set` | `allow hw` *(pairing)* |
| **DB** | `db.sutra` | `csv_escape_into`, `csv_row_int_str_int` | none |
| **Web** | `json.sutra` | `json_get` | none |
| **Web** | `web.sutra` | `html_tag_into`, `json_pair_str`, `json_pair_int`, `url_encode_into` | none |
| **FFI** | `so_loader.sutra` | `so_load`, `so_sym` | `allow file`, `allow ffi` |

## Documentation

- [`docs/language_spec.md`](docs/language_spec.md) — Language specification, CLI flags, and Sutra Studio
- [`docs/grammar_ebnf.md`](docs/grammar_ebnf.md) — Formal EBNF grammar
- [`docs/karaka_ir.md`](docs/karaka_ir.md) — 5-stage Pāṇinian pipeline & Kāraka-IR reference
- [`experimental/README.md`](experimental/README.md) — Honest status matrix (verified native vs CI cross-OS vs deferred)

## License

MIT License — see [`LICENSE`](LICENSE).
