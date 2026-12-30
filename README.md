<p align="left">
  <img src="assets/sutra_logo.png" alt="Sutra logo" width="72">
</p>

# Sutra v7.2.0 + Sutra Studio

A self-hosted, plain-English programming language compiled through a single **5-stage Pāṇinian pipeline** (`padaccheda` → `anvaya` → `shodhana` → `anuvada` → `prayoga`) and a unified **Kāraka-IR (K-IR)**, paired with **Sutra Studio** — a classic, zero-build plain white/black offline desktop & mobile IDE (installable as an offline PWA).

**Zero external dependencies at compile time or runtime.** The compiler (`./sutra`, **368,856 bytes**, `Sutra v7.2.0`) is a statically linked Linux x86-64 ELF64 binary written entirely in Sutra itself (`src/sutra.sutra`)—no Python, no C compiler, no assembler, no linker, and no libc needed.

**Links & Downloads:** [GitHub (`ksraj20009/sutra-lang`)](https://github.com/ksraj20009/sutra-lang) · [Sutra (`ksraj20009/Sutra`)](https://github.com/ksraj20009/Sutra) · [Download Center & Offline PWA](https://ksraj20009.github.io/sutra-lang/) · [Latest Release](https://github.com/ksraj20009/sutra-lang/releases/latest)

## Quick Start

```bash
chmod +x sutra sutractl

# Run native showcase apps (including zero-libc OS file manager)
./sutractl run apps/13_os_file_manager.sutra
./sutractl run apps/02_neural_net_xor.sutra
./sutractl run apps/05_quantum_lab.sutra
./sutractl run apps/07_robotics_pid.sutra

# List all 16 bundled pure-Sutra libraries (native zero-libc --libs)
./sutra --libs
./sutractl libs

# Live check (auto-detects companion .defs.sutra), watch mode, & interactive REPL
./sutractl check apps/13_os_file_manager.sutra
./sutractl check --json apps/13_os_file_manager.sutra
./sutractl watch apps/13_os_file_manager.sutra
./sutractl repl

# Launch Sutra Studio (local IDE on http://127.0.0.1:7420)
./sutractl studio
./sutractl studio --port 7420 --desktop

# Emit verified targets from the unified Kāraka-IR
./sutractl emit apps/01_todo_sql.sutra build/todos.sql
./sutractl emit apps/08_wasm_fib.sutra build/fib.wasm
./sutractl emit apps/10_habit_tracker_ui.sutra build/habits.html
./sutractl emit apps/05_quantum_grover_qasm.sutra build/grover.qasm
./sutractl emit examples/08_karaka_ir.sutra build/trace.kir

# Verify bit-for-bit self-hosting (sutra == sutra2 == sutra3) & tests
./sutractl self-host
./sutractl test
```

Direct compiler CLI flags (`./sutra --help`): *(no args)* (stdin → stdout), `--version` (`Sutra v7.2.0`), `--help`/`-h`, `--libs`, `--check [<file>]`, `--check-json [<file>]` (`--check --json`).

## Sutra v7.2.0 + Sutra Studio Highlights

- **Universal Offline PWA (`site/`):** `manifest.json`, cache-first `sw.js`, and `site/studio.html` turn the hosted [Download Center](https://ksraj20009.github.io/sutra-lang/) into an installable offline app for **Android (Chrome)**, **iOS (Safari Share → Add to Home Screen)**, **Chromebook**, **Windows**, and **macOS** — paired with automatic OS detection and an honest 6-platform download grid.
- **Upgraded Plain White/Black Sutra Studio (`studio/`):** Zero-build offline HTML/CSS/JS workspace (`#ffffff` white default / `#0c0c0c` black toggle, sharp 0–2 px borders, zero gradients/pills, vector master `assets/sutra_logo.svg` + high-DPI 512/192/maskable PNGs) backed by the native pure-Sutra server (`studio/sutra_studio.sutra`, 1,858 lines → `studio/sutra-studio`, **87,480 bytes** static x86-64 ELF64, zero libc, 12 routes + `/favicon.ico` on `127.0.0.1:7420`):
  - **Desktop & Chromebook (`> 900px`):** persisted resizable split panes (incl. `rsDefs` above docked `.defs.sutra`), native `<dialog closedby="any">` **Command Palette (`Ctrl+K` / `Cmd+K`)**, keyboard shortcuts (`Ctrl+Enter` Run, `Ctrl+S` Save, `Ctrl+Shift+C` Check, `Ctrl+\`` Terminal), and status bar (`Ln:Col`, `target`, clickable `E/W` counts, `compile ms`, `Defs`).
  - **Mobile & Tablet (`<= 900px`):** fixed bottom navigation bar (**Files/Libs**, **Code**, **Console**, **Preview**) with safe-area insets and `44×44px` touch targets, quick-insert syntax toolbar (`allow `, `to `, `when `, `show `, `set `, `give back `, `:`, 4-space indent), and offline `localStorage` draft autosave.
  - **`Files | Libs` sidebar & Preview:** OS directory browser + searchable 16-library browser (`Insert use` & `Open`), parallel mirror with opt-in Local AI Bridge (`Scoped Mirror Only` default), safety-gated terminal drawer (OFF by default), and sandboxed `<iframe>` HTML/WASM preview.
- **Smarter Compiler & Expanded Experimental ARM64:**
  - **Strided & countdown loops:** `for i from 0 to 10 step 2:` and `for j from 5 to 1 step -2:` (plus read-only `keep`/`define` loop-var protection).
  - **Quick-fix diagnostics (`E001`–`E009`, `W001`):** suggests `use "stdlib/<lib>.sutra"` for missing stdlib exports, guides Python/JS/C keywords & punctuation typos, and emits `W001` warnings for unused mutable locals (`"ok":true`, exit `0`).
  - **Expanded `target arm64` (`EM_AARCH64=183`):** now emits literal `say`/`show`/`print`, integer variables (`set`/`make`), `plus`/`minus` arithmetic, and a shared signed 64-bit `itoa64` routine (`udiv`/`msub`, `svc #0` syscalls `64`/`93`). *(Opcode-checked without `qemu-aarch64`.)*
- **16 Pure-Sutra Standard Libraries (`stdlib/` + `stdlib/catalog.json`):** Zero-dependency modules covering math, text, JSON, OS syscalls, ELF64 `.so` FFI, `.defs.sutra` starters, statistics, data structures, unit tests, non-cryptographic hashes, wall-clock timers, AI/SSE2 wrappers, quantum validation, robotics/hardware control, CSV formatting, and web/HTML/JSON/URL escaping.

## Cross-Platform Installers (Honest Support)

No fake `.exe`, `.dmg`, or `.apk` binaries are shipped.

| Platform | Status | How to Use |
| --- | --- | --- |
| **Linux x86-64** | **Native binary** | Run [`install/linux/install.sh`](install/linux/install.sh) or download `sutra-v7.2.0-linux-x86_64.tar.gz` / `.zip` |
| **Windows 10/11** | **WSL2 + offline PWA** | Use [`install/windows/`](install/windows/) (`sutra-windows.ps1`, `sutra-studio.bat`) or install the hosted PWA; native PE32+ `.exe` is on the roadmap |
| **macOS** | **Container + Safari PWA** | Use [`install/macos/install_macos.sh`](install/macos/install_macos.sh) (auto-detects OrbStack / Colima / Docker `--platform linux/amd64`) or Safari **File → Add to Dock**; native Mach-O is on the roadmap |
| **Chromebook** | **Crostini + Chrome PWA** | x86-64 Crostini runs [`install/linux/install.sh`](install/linux/install.sh) natively; ARM Chromebooks install the offline Chrome PWA |
| **Android** | **Offline PWA + WASM** | Install from Chrome (**⋮ → Install app**) or open `sutra-studio-offline.html` (see [`install/android-termux/INSTALL.md`](install/android-termux/INSTALL.md)); no `.apk` yet |
| **iOS (iPhone / iPad)** | **Safari Offline PWA** | Open in Safari → **Share → Add to Home Screen** (see [`install/ios/INSTALL.md`](install/ios/INSTALL.md)); no App Store app yet |

## 16 Pure-Sutra Standard Libraries (`stdlib/`)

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
| **Quantum** | `quantum.sutra` | `q_is_close`, `q_bell_valid`, `q_norm_ok` | `allow quantum` *(pairing)* |
| **Hardware** | `hardware.sutra` | `pid_step`, `slew_limit`, `deadband`, `pwm_clamp`, `bit_is_set` | `allow hw` *(pairing)* |
| **DB** | `db.sutra` | `csv_escape_into`, `csv_row_int_str_int` | none |
| **Web** | `json.sutra` | `json_get` | none |
| **Web** | `web.sutra` | `html_tag_into`, `json_pair_str`, `json_pair_int`, `url_encode_into` | none |
| **FFI** | `so_loader.sutra` | `so_load`, `so_sym` | `allow file`, `allow ffi` |

All metadata lives in [`stdlib/catalog.json`](stdlib/catalog.json) (none of the stdlib files grant top-level `allow` statements, so callers keep full sandbox/`deny` control).

## Honest Status Matrix

### Verified Core (Native / Executed)
| Domain | Status | Notes |
| --- | --- | --- |
| **Native x86-64 ELF64 (`target elf`)** | **Verified (native)** | Direct machine-code emission, zero libc, zero section headers |
| **Bit-for-bit self-hosting** | **Verified** | `sutra == sutra2 == sutra3` (**368,856 bytes**, `Sutra v7.2.0`, `needs_library == 0`) |
| **16 pure-Sutra stdlib modules + `--libs`** | **Verified (native)** | `stdlib/catalog.json`, `./sutra --libs`, `./sutractl libs`, Studio `Files \| Libs` |
| **Multi-error diagnostics & smart hints** | **Verified** | `--check` / `--check-json`, `E001`–`E009` + `W001`, stdlib & newcomer quick-fixes |
| **OS syscalls, CLI args & env** | **Verified (native)** | `getdents64`, `mkdirat`, `unlinkat`, `renameat`, `faccessat`, `getcwd`, `chdir`, `argc`/`argv`/`envp` |
| **Conversational syntax & `.defs.sutra`** | **Verified (native)** | `use defs`, `define`, `keep`, `make`, `when`, `for ... step`, `repeat N times`, `ask user`, `"{var}"` interpolation |
| **Kāraka-IR (`target ir`)** | **Verified** | 36 `kir_dhatu` opcodes, 15 `kir_karana` capability slots |
| **Capability sandboxing** | **Verified (native)** | *Utsarga–Apavāda* (`deny` overrides `allow`), incl. `file`, `folder`, `env`, `os`, `db`, `net`, `ffi`, `quantum`, `hw` |
| **Dynamic heap & `shared map`** | **Verified (native)** | Linux `sys_mmap` growing buffer + FNV-1a auto-rehashing map |
| **Error recovery (`try:`/`if it fails:`)** | **Verified (native)** | Catches divide-by-zero, overflow, bounds, recursion, OOM |
| **OOP (`trait`, `from`, methods)** | **Verified (native)** | Prefix inheritance, static trait enforcement, `do m on obj` |
| **Persistent DB + `target sql`** | **Verified (native + SQL)** | Binary `SDB1` format + `sqlite3` (or Python `sqlite3` fallback) verified SQL DDL/DML |
| **AI / Tensor ops** | **Verified (native SSE2)** | `dot`, `cosine`, `relu`, `sigmoid`, `matmul`, `nearest` |
| **HTTP Server & TCP Client** | **Verified (native)** | `serve parallel`, fragmented-POST `rt_http_read`, `http method/path/body`, `reply status/file`, `fetch` |
| **Reactive UI / Binary WASM** | **Verified** | `target html` single-file UI, binary `target wasm` (`i64`, conditionals, recursion) |
| **C-ABI & ELF64 `.so` FFI** | **Verified (native)** | Raw `.bin` FFI + pure-Sutra ELF64 `.so` loader (`stdlib/so_loader.sutra`) |
| **Real-time robotics loops** | **Verified (native)** | `clock_gettime`/`clock_nanosleep` monotonic deadlines + determinism check |
| **Quantum computing + `target qasm`** | **Verified (native + QASM)** | Exact SSE2 state-vector sim (`h`/`x`/`y`/`z`/`s`/`t`/`cnot`/`cz`/`swap`/`qmeas`), OpenQASM 3.0 |
| **Tooling (`sutractl`, REPL, Watch, Studio, PWA)** | **Verified** | Classic white/black Studio (`87,480` B server), `Ctrl+K` palette, mobile bottom bar + quick-insert + autosave, offline PWA |

### Experimental / Emitted-Only (See [`experimental/README.md`](experimental/README.md))
| Target | Status | Notes |
| --- | --- | --- |
| **ARM64 (`target arm64`)** | **Emitted + opcode-checked only** | Static AArch64 ELF64 (`EM_AARCH64=183`): strings, int vars, `plus`/`minus`, signed `itoa64` (no `qemu-aarch64` on host) |
| **Verilog RTL (`target verilog`)** | **Emitted only** | Verilog-2001 (`iverilog`/`verilator` not installed on host) |
| **GPU (`target cuda` / `wgsl`)** | **Emitted only** | CUDA C++ and WebGPU WGSL shaders (no GPU/`nvcc` on host) |

### Deferred
- **Pure-assembly TLS 1.3 / HTTPS** (raw TCP / plain HTTP only today).
- **Direct X11 / Wayland / Win32 pixel GUI** (UI uses HTML/CSS/JS over local HTTP, `target html`, or offline PWA).
- **Bare-metal kernel drivers** (user-space Linux syscalls only).

## Repository Layout

- `sutra` — Verified self-hosted Linux x86-64 compiler (**368,856 bytes**, `Sutra v7.2.0`)
- `src/sutra.sutra` — Full self-hosted compiler source (written in Sutra)
- `assets/` — High-DPI branding assets: `sutra_logo.svg` (vector master), `sutra_logo.png` (`512×512` light), `sutra_logo_dark.png` (`512×512` dark), `sutra_icon_192.png`, `sutra_icon_512.png` (maskable 80% safe-zone), `sutra_icon.png`
- `sutractl` — CLI runner (`run`, `build`, `emit`, `libs`, `check`, `watch`, `repl`, `studio`, `self-host`, `test`)
- `studio/` — Sutra Studio (`sutra_studio.sutra`, 1,858 lines → `sutra-studio`, **87,480 bytes** static ELF64; plain white/black `ui/index.html`; `desktop_launcher.py`)
- `stdlib/` — 16 pure-Sutra libraries + `catalog.json`
- `apps/` — 13 showcase apps (incl. `12_arm64_hello.sutra` and `13_os_file_manager.sutra`)
- `examples/` — Core demos + original `examples/v3/` programs
- `site/` — OS auto-detecting download center (`index.html`), installable offline PWA (`studio.html`, `manifest.json`, `sw.js`), and synced branding assets
- `install/` — Honest cross-platform installers (`linux/`, `windows/`, `macos/`, `android-termux/`, `ios/`)
- `docs/` — [`grammar_ebnf.md`](docs/grammar_ebnf.md), [`language_spec.md`](docs/language_spec.md), [`karaka_ir.md`](docs/karaka_ir.md)
- `experimental/README.md` — Explicit scope boundary for experimental & deferred items
- `tests/run_tests.sh` — Portable automated test suite (`HOME`-safe, Python fallbacks for optional tools)
- `seed/sutra-v3` — Archived v3 bootstrap binary (not required for ongoing self-hosting)
