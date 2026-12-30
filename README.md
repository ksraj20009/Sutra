# Sutra v6 + Sutra Studio

A self-hosted, plain-English programming language compiled through a single **5-stage Pāṇinian pipeline** (`padaccheda` → `anvaya` → `shodhana` → `anuvada` → `prayoga`) and a unified **Kāraka-IR (K-IR)**, paired with **Sutra Studio** — a zero-build, offline Spyder-style IDE served locally.

**Zero external dependencies at compile time or runtime.** The compiler (`./sutra`, `341,378` bytes, `Sutra v6.0.0`) is a statically linked Linux x86-64 ELF64 binary written entirely in Sutra itself (`src/sutra.sutra`)—no Python, no C compiler, no assembler, no linker, and no libc needed.

## Quick Start

```bash
chmod +x sutra sutractl

# Run native showcase apps (including v6 zero-libc OS file manager)
./sutractl run apps/13_os_file_manager.sutra
./sutractl run apps/02_neural_net_xor.sutra
./sutractl run apps/05_quantum_lab.sutra
./sutractl run apps/07_robotics_pid.sutra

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

Direct compiler CLI flags: `./sutra` (stdin → stdout), `--version` (`Sutra v6.0.0`), `--help`/`-h`, `--check [<file>]`, `--check-json [<file>]` (`--check --json`).

## Sutra v6 + Sutra Studio Highlights

- **Companion `.defs.sutra` side-files & conversational syntax:** `use defs`, top-level `define ... as ...`, read-only `keep ... as ...` (`E005` on reassignment), `make ... be ...`, `when ...:`, `repeat N times:`, and `ask user ... into ...`.
- **Multi-error JSON diagnostics (`--check-json` / `target check`):** collects up to 64 structured errors (`E001`–`E009`) with line, column, severity, message, and Levenshtein nearest-name hints.
- **Zero-libc Linux OS syscalls & CLI args/env:** `args count`, `arg <i> into`, `env <key> into`, `current folder into`, `change folder`, `list files in` (`getdents64`), `make folder` (`mkdirat`), `delete file` (`unlinkat` + `AT_REMOVEDIR`), `rename file` (`renameat`), `file exists` (`faccessat`), and dynamic `write ... to file`, all gated by `allow os`/`allow env`/`allow folder` and `deny` overrides.
- **HTTP server helpers for pure-Sutra web apps:** `rt_http_read` loops `sys_read` across fragmented TCP packets until `Content-Length` completes; `http method/path/body from`, `reply html`, and `reply status ... text ... with` / `reply file ...` serve APIs and UIs natively.
- **Sutra Studio (`studio/`):** zero-build HTML/CSS/JS workspace (`studio/ui/index.html`) backed by the native pure-Sutra server (`studio/sutra_studio.sutra`, 1,772 lines → `studio/sutra-studio`, **83,825 bytes** static x86-64 ELF64, zero libc; 56/56 API & security tests passed) serving 11 HTTP routes plus `GET /favicon.ico` on `127.0.0.1:7420` (`GET /` / `/index.html`, `GET /favicon.ico`, `GET /api/files`, `POST /api/file/{read,save,new,delete}`, `/api/check`, `/api/run`, `/api/emit`, `/api/exec`, `/api/ai/ask`; `STUDIO_PORT=7420` is a compile-time constant; compiles relative to workspace root or validated parent dir for `../` imports):
  - File explorer (`Workspace` default / `Full OS` toggle), `.sutra` editor with squigglies & autocomplete, docked `.defs.sutra` panel, live console, line-by-line parallel code mirror with opt-in Local AI Bridge (`Scoped Mirror Only` default vs `Direct File Read + Diff Patch`), and safety-gated terminal drawer (`Enable Terminal` OFF by default).
  - **Inbuilt Browser & Preview:** renders `target html` (`srcdoc`), `target wasm` (`b64`), and local server URLs inside a **sandboxed `<iframe>`** (`sandbox="allow-scripts allow-forms"`, no `allow-same-origin`). External sites sending `X-Frame-Options`/CSP block framing inside browser-hosted IDEs; use optional `studio/desktop_launcher.py` (`./sutractl studio --desktop`) for standalone window mode (`pywebview` → Chromium/Chrome/Edge `--app=` → `webbrowser.open()`).

## Honest Status Matrix

### Verified Core (Native / Executed)
| Domain | Status | Notes |
| --- | --- | --- |
| **Native x86-64 ELF64 (`target elf`)** | **Verified (native)** | Direct machine-code emission, zero libc, zero section headers |
| **Bit-for-bit self-hosting** | **Verified** | `sutra == sutra2 == sutra3` (`341,378` bytes, `needs_library == 0`) |
| **Multi-error diagnostics (`target check`)** | **Verified** | `--check` / `--check-json`, `E001`–`E009`, up to 64 errors + hints |
| **OS syscalls, CLI args & env** | **Verified (native)** | `getdents64`, `mkdirat`, `unlinkat`, `renameat`, `faccessat`, `getcwd`, `chdir`, `argc`/`argv`/`envp` |
| **Conversational syntax & `.defs.sutra`** | **Verified (native)** | `use defs`, `define`, `keep`, `make`, `when`, `repeat N times`, `ask user`, `"{var}"` interpolation |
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
| **Tooling (`sutractl`, REPL, Watch, Studio UI)** | **Verified** | `check`, `watch`, `repl`, `studio [--desktop]`, offline zero-build UI + launcher |

### Experimental / Emitted-Only (See [`experimental/README.md`](experimental/README.md))
| Target | Status | Notes |
| --- | --- | --- |
| **ARM64 (`target arm64`)** | **Emitted + opcode-checked only** | Static AArch64 ELF64 (`EM_AARCH64=183`, literal output; no `qemu-aarch64` on host) |
| **Verilog RTL (`target verilog`)** | **Emitted only** | Verilog-2001 (`iverilog`/`verilator` not installed on host) |
| **GPU (`target cuda` / `wgsl`)** | **Emitted only** | CUDA C++ and WebGPU WGSL shaders (no GPU/`nvcc` on host) |

### Deferred (Not Implemented in Sutra v6)
- **Pure-assembly TLS 1.3 / HTTPS** (raw TCP / plain HTTP only today).
- **Direct X11 / Wayland / Win32 pixel GUI** (UI uses HTML/CSS/JS over local HTTP or `target html`, plus optional `desktop_launcher.py`).
- **Bare-metal kernel drivers** (user-space Linux syscalls only).

### Note on "Clovia"
No component, file, directory, or reference named **"Clovia"** existed anywhere in this repository; nothing was removed pending clarification from the user.

## Repository Layout

- `sutra` — Verified self-hosted Linux x86-64 compiler (`341,378` bytes, `Sutra v6.0.0`)
- `src/sutra.sutra` — Full self-hosted compiler source (written in Sutra)
- `sutractl` — v6 CLI runner (`run`, `build`, `emit`, `check`, `watch`, `repl`, `studio`, `self-host`, `test`)
- `studio/` — Sutra Studio (`sutra_studio.sutra`, 1,772 lines → `sutra-studio`, `83,825` bytes static x86-64 ELF64, 11 HTTP routes + `GET /favicon.ico` on `127.0.0.1:7420`, compile-time `STUDIO_PORT=7420`; zero-build `ui/index.html`; `desktop_launcher.py`)
- `stdlib/` — Pure-Sutra standard library:
  - `os.sutra` (`os_arg_count`, `os_get_arg`, `os_get_env`, `os_cwd`, `os_chdir`, `os_list_dir`, `os_has_file`, `os_ensure_folder`, `os_write_file`, `os_rename`, `os_delete`, `os_join_path`, `os_entry_count`)
  - `defs_starter.defs.sutra` (starter companion `.defs.sutra` template with `define`, `keep`, and helpers)
  - `math.sutra`, `text.sutra`, `json.sutra`, `so_loader.sutra`
- `apps/` — 13 showcase apps (incl. `13_os_file_manager.sutra` zero-libc OS file manager)
- `examples/` — v4/v5/v6 demos + original `examples/v3/` programs
- `docs/` — [`grammar_ebnf.md`](docs/grammar_ebnf.md), [`language_spec.md`](docs/language_spec.md), [`karaka_ir.md`](docs/karaka_ir.md)
- `experimental/README.md` — Explicit scope boundary for experimental & deferred items
- `tests/run_tests.sh` — 109 automated tests passing (Sections 1–19: 74, Section 20 v6 core/CLI/OS: 19, Section 21 Sutra Studio backend/UI: 16)
- `seed/sutra-v3` — Archived v3 bootstrap binary (not required for ongoing self-hosting)
