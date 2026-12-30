<p align="left">
  <img src="assets/sutra_logo.png" alt="Sutra logo" width="72">
</p>

# Sutra v7 + Sutra Studio

A self-hosted, plain-English programming language compiled through a single **5-stage Pāṇinian pipeline** (`padaccheda` → `anvaya` → `shodhana` → `anuvada` → `prayoga`) and a unified **Kāraka-IR (K-IR)**, paired with **Sutra Studio** — a classic, zero-build plain white/black offline IDE.

**Zero external dependencies at compile time or runtime.** The compiler (`./sutra`, **363,093 bytes**, `Sutra v7.1.0`) is a statically linked Linux x86-64 ELF64 binary written entirely in Sutra itself (`src/sutra.sutra`)—no Python, no C compiler, no assembler, no linker, and no libc needed.

**Links & Downloads:** [GitHub (`ksraj20009/sutra-lang`)](https://github.com/ksraj20009/sutra-lang) · [Sutra (`ksraj20009/Sutra`)](https://github.com/ksraj20009/Sutra) · [Download Site (GitHub Pages)](https://ksraj20009.github.io/sutra-lang/) · [Latest Release](https://github.com/ksraj20009/sutra-lang/releases/latest)

## Quick Start

```bash
chmod +x sutra sutractl

# Run native showcase apps (including v6/v7 zero-libc OS file manager)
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

Direct compiler CLI flags (`./sutra --help`): *(no args)* (stdin → stdout), `--version` (`Sutra v7.1.0`), `--help`/`-h`, `--libs`, `--check [<file>]`, `--check-json [<file>]` (`--check --json`).

## Sutra v7 + Sutra Studio Highlights

- **Smarter Compiler & Concise Loops (v7.1.0):**
  - **Strided & countdown loops:** `for i from 0 to 10 step 2:` and `for j from 5 to 1 step -2:` (plus read-only `keep` loop-var protection).
  - **Missing-stdlib quick-fix hints:** calling any of the 16 `stdlib/*.sutra` exports without importing emits `E004` with `add: use "stdlib/<lib>.sutra"`.
  - **Python/JS/C newcomer & typo hints:** helpful plain-English guidance on `import`, `def`, `return`, `elif`, `let`/`var`, `const`, `class`/`struct`, `echo`/`printf`, `break`, `pass`, `wile`/`whn`/`esle`, and punctuation (`=`, `/`, `;`, `{`, `}`, `!`, `[`, `]`, `+`, `*`, `<`, `>`, `&`, `|`).
  - **Unused-local warning (`W001`):** warns on mutable locals set but never read (skipping `_`-prefixed names, inputs, `for` counters, and `keep` constants) while keeping `"ok":true` and exit `0` in `--check` mode.
- **16 Pure-Sutra Standard Libraries (`stdlib/` + `stdlib/catalog.json`):** Zero-dependency domain modules covering math, text, JSON, OS syscalls, ELF64 `.so` FFI, companion `.defs.sutra` starters, statistics, data structures, unit testing, non-cryptographic hashes, wall-clock timers, AI/SSE2 wrappers, quantum validation, robotics/hardware control, CSV formatting, and web/HTML/JSON/URL escaping. Discoverable via `./sutra --libs`, `./sutractl libs`, `GET /api/libraries`, and Studio's `Files | Libs` browser.
- **Classic Plain White/Black Sutra Studio (`studio/`):** Zero-build offline HTML/CSS/JS workspace (`studio/ui/index.html`, plain `#ffffff` white default / `#0c0c0c` black toggle, sharp 0–2 px borders, zero gradients/pills, responsive mobile layout at `<= 900px`, minimalist monochrome **S + thread line** inline SVG emblem) backed by the native pure-Sutra server (`studio/sutra_studio.sutra`, 1,858 lines → `studio/sutra-studio`, **87,474 bytes** static x86-64 ELF64 recompiled cleanly by `Sutra v7.1.0`, zero libc; 61/61 API & security checks passed) serving 12 routes incl. `GET /api/libraries` (plus `GET /favicon.ico`) on `127.0.0.1:7420`:
  - **`Files | Libs` sidebar:** OS directory browser (`Workspace` default / `Full OS` toggle) + searchable, category-filtered 16-library browser with **`Insert use`** and **`Open`** buttons.
  - **Editor & Side-File Stack:** `.sutra` editor with 0 px-aligned line gutter, squigglies, autocomplete, docked `.defs.sutra` panel, live console, line-by-line parallel code mirror with opt-in Local AI Bridge (`Scoped Mirror Only` default vs `Direct File Read + Diff Patch`), and safety-gated terminal drawer (`Enable Terminal` OFF by default).
  - **Inbuilt Browser & Preview:** renders `target html` (`srcdoc`), `target wasm` (`b64`), and local server URLs inside a **sandboxed `<iframe>`** (`sandbox="allow-scripts allow-forms"`, no `allow-same-origin`). External sites sending `X-Frame-Options`/CSP block framing inside browser-hosted IDEs; use optional `studio/desktop_launcher.py` (`./sutractl studio --desktop`) for standalone window mode (`pywebview` → Chromium/Chrome/Edge `--app=` → `webbrowser.open()`).
- **Companion `.defs.sutra` & Conversational Syntax:** `use defs`, top-level `define ... as ...`, read-only `keep ... as ...` (`E005` on reassignment), `make ... be ...`, `when ...:`, `repeat N times:`, and `ask user ... into ...`.
- **Multi-Error JSON Diagnostics (`--check-json` / `target check`):** collects up to 64 structured errors & warnings (`E001`–`E009`, `W001`) with line, column, severity, message, and smart quick-fix/Levenshtein hints.
- **Zero-Libc Linux OS Syscalls & HTTP Helpers:** `args count`, `arg <i> into`, `env <key> into`, `current folder into`, `change folder`, `list files in` (`getdents64`), `make folder` (`mkdirat`), `delete file` (`unlinkat` + `AT_REMOVEDIR`), `rename file` (`renameat`), `file exists` (`faccessat`), dynamic `write ... to file`, `rt_http_read` fragmented-POST loop, `http method/path/body from`, `reply html`, `reply status ... text ... with`, and `reply file`.

## Why Sutra Is Built Like Python / JS (Actually More Self-Contained)

Sutra borrows the **ergonomic readability** of Python (plain indentation, conversational keywords, built-in REPL/watch, batteries-included `stdlib/`) and the **instant single-file portability** of JS/browser tooling (zero-build HTML preview + single-file WebAssembly output), while shipping **even fewer moving parts**:
- No VM, interpreter, garbage collector, `npm`, `pip`, `node_modules`, or C toolchain required on Linux x86-64.
- One **363 KB** self-hosted static binary compiles directly to standalone native machine code (plus `ir`, `sql`, `html`, `wasm`, `qasm`, and `check`).
- Capabilities (`allow` / `deny` with *Utsarga–Apavāda* precedence) enforce sandboxing **at compile time** instead of bolting it on at runtime.

## Cross-Platform Installers (Honest Support)

| Platform | Status | How to Use |
| --- | --- | --- |
| **Linux x86-64** | **Native binary** | Run [`install/linux/install.sh`](install/linux/install.sh) or download `sutra-v7.1.0-linux-x86_64.tar.gz` / `.zip` |
| **Windows 10/11** | **WSL2 + offline HTML** | Use [`install/windows/`](install/windows/) (`sutra-windows.ps1`, `sutra-studio.bat`); native PE32+ `.exe` is *not built yet* |
| **macOS** | **Container + offline HTML** | Use [`install/macos/`](install/macos/) (`install_macos.sh` via Docker/Colima/OrbStack `linux/amd64`); native Mach-O is *not built yet* |
| **Android / Phone / Chromebook** | **Offline browser Studio** | Open `sutra-studio-offline.html` or the [GitHub Pages WASM demo](https://ksraj20009.github.io/sutra-lang/) (see [`install/android-termux/INSTALL.md`](install/android-termux/INSTALL.md)); native APK / ARM64 compiler is *not built yet* |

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
| **Bit-for-bit self-hosting** | **Verified** | `sutra == sutra2 == sutra3` (**363,093 bytes**, `Sutra v7.1.0`, `needs_library == 0`) |
| **16 pure-Sutra stdlib modules + `--libs`** | **Verified (native)** | `stdlib/catalog.json`, `./sutra --libs`, `./sutractl libs`, Studio `Files \| Libs` |
| **Multi-error diagnostics & smart hints** | **Verified** | `--check` / `--check-json`, `E001`–`E009` + `W001`, stdlib & newcomer quick-fixes |
| **OS syscalls, CLI args & env** | **Verified (native)** | `getdents64`, `mkdirat`, `unlinkat`, `renameat`, `faccessat`, `getcwd`, `chdir`, `argc`/`argv`/`envp` |
| **Conversational syntax & `.defs.sutra`** | **Verified (native)** | `use defs`, `define`, `keep`, `make`, `when`, `for ... step`, `repeat N times`, `ask user`, `"{var}"` interpolation |
| **Kāraka-IR (`target ir`)** | **Verified** | 36 `kir_dhatu` opcodes, 15 `kir_karana` capability slots |
| **Capability sandboxing** | **Verified (native)** | *Utsarga–Apavāda* (`deny` overrides `allow`), incl. `file`, `folder`, `env`, `os`, `db`, `net`, `ffi`, `quantum`, `hw` |
| **Dynamic heap & `shared map`** | **Verified (native)** | Linux `sys_mmap` growing buffer + FNV-1a auto-rehashing map |
| **Error recovery (`try:`/`if it fails:`)** | **Verified (native)** | Catches divide-by-zero, overflow, bounds, recursion, OOM |
| **OOP (`trait`, `from`, methods)** | **Verified (native)** | Prefix inheritance, static trait enforcement, `do m on obj` |
| **Persistent DB + `target sql`** | **Verified (native + SQL)** | Binary `SDB1` format + `sqlite3`-verified SQL DDL/DML |
| **AI / Tensor ops** | **Verified (native SSE2)** | `dot`, `cosine`, `relu`, `sigmoid`, `matmul`, `nearest` |
| **HTTP Server & TCP Client** | **Verified (native)** | `serve parallel`, fragmented-POST `rt_http_read`, `http method/path/body`, `reply status/file`, `fetch` |
| **Reactive UI / Binary WASM** | **Verified** | `target html` single-file UI, binary `target wasm` (`i64`, conditionals, recursion) |
| **C-ABI & ELF64 `.so` FFI** | **Verified (native)** | Raw `.bin` FFI + pure-Sutra ELF64 `.so` loader (`stdlib/so_loader.sutra`) |
| **Real-time robotics loops** | **Verified (native)** | `clock_gettime`/`clock_nanosleep` monotonic deadlines + determinism check |
| **Quantum computing + `target qasm`** | **Verified (native + QASM)** | Exact SSE2 state-vector sim (`h`/`x`/`y`/`z`/`s`/`t`/`cnot`/`cz`/`swap`/`qmeas`), OpenQASM 3.0 |
| **Tooling (`sutractl`, REPL, Watch, Studio)** | **Verified** | Classic white/black Studio (`87,474` B server, 61/61 API checks), offline HTML, desktop launcher |

### Experimental / Emitted-Only (See [`experimental/README.md`](experimental/README.md))
| Target | Status | Notes |
| --- | --- | --- |
| **ARM64 (`target arm64`)** | **Emitted + opcode-checked only** | Static AArch64 ELF64 (`EM_AARCH64=183`, literal output; no `qemu-aarch64` on host) |
| **Verilog RTL (`target verilog`)** | **Emitted only** | Verilog-2001 (`iverilog`/`verilator` not installed on host) |
| **GPU (`target cuda` / `wgsl`)** | **Emitted only** | CUDA C++ and WebGPU WGSL shaders (no GPU/`nvcc` on host) |

### Deferred (Not Implemented in Sutra v7)
- **Pure-assembly TLS 1.3 / HTTPS** (raw TCP / plain HTTP only today).
- **Direct X11 / Wayland / Win32 pixel GUI** (UI uses HTML/CSS/JS over local HTTP or `target html`, plus optional `desktop_launcher.py`).
- **Bare-metal kernel drivers** (user-space Linux syscalls only).

### Note on "Clovia"
No component, file, directory, or reference named **"Clovia"** existed anywhere in this repository; nothing was removed pending clarification from the user.

## Safe Stitch MCP Setup Note

If you want to connect Google Stitch MCP for optional UI design exploration in your local editor config, configure the remote endpoint `https://stitch.googleapis.com/mcp` inside `~/.gemini/config/mcp_config.json` using an environment variable or local credential store—**never paste API keys directly into chat or commit them to Git**.

## Repository Layout

- `sutra` — Verified self-hosted Linux x86-64 compiler (**363,093 bytes**, `Sutra v7.1.0`)
- `src/sutra.sutra` — Full self-hosted compiler source (written in Sutra)
- `assets/` — Official branding assets: `sutra_logo.png` (embedded above, simple S + thread line), `sutra_icon.png` (inverted dark favicon/app icon), and `sutra_studio_concept.jpg` (layout reference wireframe)
- `sutractl` — v7 CLI runner (`run`, `build`, `emit`, `libs`, `check`, `watch`, `repl`, `studio`, `self-host`, `test`)
- `studio/` — Sutra Studio (`sutra_studio.sutra`, 1,858 lines → `sutra-studio`, **87,474 bytes** static x86-64 ELF64, 12 routes incl. `GET /api/libraries` plus `GET /favicon.ico`, compile-time `STUDIO_PORT=7420`; plain white/black `ui/index.html`; `desktop_launcher.py`)
- `stdlib/` — 16 pure-Sutra libraries + `catalog.json`
- `apps/` — 13 showcase apps (incl. `13_os_file_manager.sutra` zero-libc OS file manager)
- `examples/` — v4/v5/v6 demos + original `examples/v3/` programs
- `site/` — Plain white/black static download page + embedded 131-byte WASM demo (`sutra_logo.png`, `sutra_icon.png`)
- `install/` — Honest cross-platform installers (`linux/`, `windows/`, `macos/`, `android-termux/`)
- `docs/` — [`grammar_ebnf.md`](docs/grammar_ebnf.md), [`language_spec.md`](docs/language_spec.md), [`karaka_ir.md`](docs/karaka_ir.md)
- `experimental/README.md` — Explicit scope boundary for experimental & deferred items
- `tests/run_tests.sh` — **128 automated tests** — see `tests/run_tests.sh`
- `seed/sutra-v3` — Archived v3 bootstrap binary (not required for ongoing self-hosting)
