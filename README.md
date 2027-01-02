<p align="left">
  <img src="assets/sutra_logo.png" alt="Sutra logo" width="72">
</p>

# Sutra v8.0.0 + Sutra Studio

A self-hosted, plain-English programming language compiled through a single **5-stage Pāṇinian pipeline** (`padaccheda` → `anvaya` → `shodhana` → `anuvada` → `prayoga`) and a unified **Kāraka-IR (K-IR)**, paired with **Sutra Studio** (calm 3-zone white/black offline desktop & mobile PWA IDE) and the **universal `sutra.wasm` Browser Playground**.

**Zero external dependencies at compile time or runtime.** The compiler (`./sutra`, **400,232 bytes**, `Sutra v8.0.0`) is a statically linked Linux x86-64 ELF64 binary written entirely in Sutra itself (`src/sutra.sutra`)—no Python, no C compiler, no assembler, no linker, and no libc needed.

**Links & Downloads:** [GitHub (`ksraj20009/sutra-lang`)](https://github.com/ksraj20009/sutra-lang) · [Sutra (`ksraj20009/Sutra`)](https://github.com/ksraj20009/Sutra) · [Live Playground (`sutra.wasm`)](https://ksraj20009.github.io/sutra-lang/playground.html) · [Download Center & Offline PWA](https://ksraj20009.github.io/sutra-lang/) · [Latest Release](https://github.com/ksraj20009/sutra-lang/releases/latest)

## Quick Start

```bash
chmod +x sutra sutractl

# Run native showcase apps (including AI agent sandbox & zero-libc OS file manager)
./sutractl run apps/15_ai_agent_sandbox.sutra
./sutractl run apps/13_os_file_manager.sutra
./sutractl run apps/02_neural_net_xor.sutra
./sutractl run apps/05_quantum_lab.sutra
./sutractl run apps/07_robotics_pid.sutra

# Run live AI agent sandbox benchmark (Sutra static ELF64 vs Python 3)
bash scripts/bench_sandbox.sh

# List all 16 bundled pure-Sutra libraries (native zero-libc --libs)
./sutra --libs
./sutractl libs

# Live check (warnings W001 exit 0 with ok:true), watch mode, & interactive REPL
./sutractl check apps/15_ai_agent_sandbox.sutra
./sutractl check --json apps/15_ai_agent_sandbox.sutra
./sutractl watch apps/13_os_file_manager.sutra
./sutractl repl

# Launch Sutra Studio (local IDE on http://127.0.0.1:7420)
./sutractl studio
./sutractl studio --port 7420 --desktop

# Emit verified targets from the unified Kāraka-IR
./sutractl emit apps/14_chip_mac_array.sutra build/mac_array.v
sed 's/^target verilog$/target verilog_tb/' apps/14_chip_mac_array.sutra | ./sutra > build/mac_array_tb.v
./sutractl emit apps/01_todo_sql.sutra build/todos.sql
./sutractl emit src/sutra_vm_wasm.sutra build/sutra.wasm
./sutractl emit apps/10_habit_tracker_ui.sutra build/habits.html
./sutractl emit apps/05_quantum_grover_qasm.sutra build/grover.qasm
./sutractl emit examples/08_karaka_ir.sutra build/trace.kir

# Verify bit-for-bit self-hosting (sutra == sutra2 == sutra3) & tests
./sutractl self-host
./sutractl test
```

Direct compiler CLI flags (`./sutra --help`): *(no args)* (stdin → stdout), `--version` (`Sutra v8.0.0`), `--help`/`-h`, `--libs`, `--check [<file>]`, `--check-json [<file>]` (`--check --json`).

## Sutra v8.0.0 Highlights

- **Stronger Core Language (`src/sutra.sutra`):**
  - First-class text concatenation via `plus` (zero-syscall lazily allocated `.bss` ring), `shared list of text <name> size <N>` (`for each` iteration), expression interpolation (`"{a plus b}"`, `"{a times 3}"`, `"{first plus last}"`), and explicit compile errors when a `for`/`for each` loop variable collides with a `shared` variable.
  - `sutractl check` keeps `W001` unused-variable warnings non-fatal (`"ok": true`, exit `0`).
- **Real Hardware & Chip Design Engine (`target verilog` + `target verilog_tb`):**
  - `chip` blocks support multi-bit buses (`input`/`output`/`register`/`wire size N`), bitwise operators (`bit_and`, `bit_or`, `bit_xor`, `bit_not`, `shift_left`, `shift_right`), `times`, FSM `state`/`when`/`next`, and automatic Verilog-2001 testbench generation (`_tb.v`).
  - Showcased in [`apps/14_chip_mac_array.sutra`](apps/14_chip_mac_array.sutra) (4-lane multiply-accumulate AI accelerator chip; linted and simulated with `verilator` & `iverilog` in CI).
- **Expanded ARM64 Codegen (`target arm64`, `EM_AARCH64=183`):**
  - Now supports literal `say`/`show`/`print`, int variables, `plus`/`minus`/`times`, `if`/`when`/`otherwise`, `while`/`for` loops, `to` actions with `give back` and recursion, and signed 64-bit `itoa64` — executed under `qemu-aarch64` in CI.
- **Universal `sutra.wasm` & Live Browser Playground (`site/`):**
  - Self-hosted [`src/sutra_vm_wasm.sutra`](src/sutra_vm_wasm.sutra) compiles directly to [`site/sutra.wasm`](site/sutra.wasm) (**1,303 bytes**, **31 exports**, zero C/LLVM/Emscripten).
  - [`site/playground.html`](site/playground.html) runs Sutra directly in any browser on **Windows, macOS, Android, iOS, and ChromeOS** with zero install and works offline via `sw.js`.
- **Decluttered 3-Zone Sutra Studio (`studio/`):**
  - Plain `#ffffff` white default / `#0c0c0c` matte black toggle, `#FF5A1F` accent strictly on `Run` and active tabs, slim collapsible `Files | Libs` sidebar, `.defs.sutra` hidden until toggled, single collapsible bottom drawer (`Console | Preview | Diagnostics`), iOS Safari backdrop-dismissable `Ctrl+K` palette, mobile 4-tab bar + 1-row quick-insert bar, offline `localStorage` autosave, backed by pure-Sutra `studio/sutra-studio` (**87,607 bytes** static ELF64).
- **Multi-OS GitHub Actions CI (`.github/workflows/ci.yml`):**
  - Tests `ubuntu-latest` (`self-host`, full suite, `iverilog`/`verilator` MAC sim, `qemu-aarch64`, `sutra.wasm`, `bench_sandbox.sh`), `macos-latest` (shell/catalog/WASM/JS), and `windows-latest` (`pwsh` installer parser + catalog/WASM/JS).

## Commercial Wedge: Zero-Dependency AI Agent Sandbox

Sutra compiles untrusted AI-generated code into tiny static binaries enforcing *Utsarga–Apavāda* capability rules (`deny` overrides `allow`) at compile time — no Docker daemon, no Python VM, and no libc. Measured live with `bash scripts/bench_sandbox.sh` on [`apps/15_ai_agent_sandbox.sutra`](apps/15_ai_agent_sandbox.sutra):

| Metric | Sutra v8.0.0 (Static ELF64) | Python 3 (Host) | Docker Container (Ref.) |
| --- | --- | --- | --- |
| **Binary / Runtime Size** | **`12,949 bytes`** (~12.6 KB, 0 shared libs) | System interpreter + stdlib | Tens–hundreds MB image* |
| **Avg Cold-Start (20 runs)** | **`0.46 ms`** (host-measured) | `23.45 ms` (**51.2× slower**) | ~100–500+ ms* |
| **Compile-Time Blocking** | `file write`, `net fetch`, `subprocess`, `deny override` → **4/4 BLOCKED** | Unblocked by default | Runtime namespace/seccomp |

*\*Docker numbers are general external reference estimates; Docker was not run inside this host.*

## Cross-Platform Installers (Honest Support)

No fake `.exe`, `.dmg`, or `.apk` binaries are shipped.

| Platform | Status | How to Use |
| --- | --- | --- |
| **Linux x86-64** | **Native binary** | Run [`install/linux/install.sh`](install/linux/install.sh) or download `sutra-v8.0.0-linux-x86_64.tar.gz` / `.zip` |
| **Windows 10/11** | **WSL2 + WASM/PWA** | Use [`install/windows/`](install/windows/) (`sutra-windows.ps1`, `sutra-studio.bat`), the `sutra.wasm` Playground, or hosted PWA; native PE32+ `.exe` deferred |
| **macOS** | **Container + WASM/PWA** | Use [`install/macos/install_macos.sh`](install/macos/install_macos.sh) (OrbStack / Colima / Docker `--platform linux/amd64`), Playground, or Safari **Add to Dock**; native Mach-O deferred |
| **Chromebook** | **Crostini + WASM/PWA** | x86-64 Crostini runs [`install/linux/install.sh`](install/linux/install.sh) natively; ARM Chromebooks use the Playground / offline Chrome PWA |
| **Android** | **Offline PWA + WASM** | Open the `sutra.wasm` Playground, install from Chrome (**⋮ → Install app**), or see [`install/android-termux/INSTALL.md`](install/android-termux/INSTALL.md); no `.apk` yet |
| **iOS (iPhone / iPad)** | **Safari PWA + WASM** | Open the Playground or **Share → Add to Home Screen** (see [`install/ios/INSTALL.md`](install/ios/INSTALL.md)); no App Store app yet |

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
| **Bit-for-bit self-hosting** | **Verified** | `sutra == sutra2 == sutra3` (**400,232 bytes**, `Sutra v8.0.0`, `needs_library == 0`) |
| **Text concat, text lists, expr interp** | **Verified (native)** | `plus` concat, `shared list of text`, `"{a plus b}"`, `for` vs `shared` collision error |
| **16 pure-Sutra stdlib modules + `--libs`** | **Verified (native)** | `stdlib/catalog.json`, `./sutra --libs`, `./sutractl libs`, Studio `Files \| Libs` |
| **Multi-error diagnostics & smart hints** | **Verified** | `--check` / `--check-json`, `E001`–`E009` + non-fatal `W001`, stdlib & newcomer quick-fixes |
| **OS syscalls, CLI args & env** | **Verified (native)** | `getdents64`, `mkdirat`, `unlinkat`, `renameat`, `faccessat`, `getcwd`, `chdir`, `argc`/`argv`/`envp` |
| **Kāraka-IR (`target ir`)** | **Verified** | Unified IR across 12 targets (`out_target = 0..11`) |
| **Capability sandboxing** | **Verified (native)** | *Utsarga–Apavāda* (`deny` overrides `allow`), AI agent benchmark (`12,949 B`, `0.46 ms`) |
| **Dynamic heap, `shared map`, `try:`** | **Verified (native)** | `sys_mmap` growing buffer/FNV-1a map + runtime trap recovery |
| **OOP, DB/SQL, AI/SSE2, HTTP/TCP, FFI, Robotics, Quantum** | **Verified (native)** | `trait`/`from`, `SDB1`+SQL, SSE2 tensors & quantum sim, `serve parallel`, `.bin`/`.so` FFI, `clock_nanosleep` |
| **Universal `sutra.wasm` + Playground + Studio PWA** | **Verified** | `1,303` B self-hosted `sutra.wasm` (31 exports), decluttered 3-zone Studio (`87,607` B server), offline PWA |

### Cross-Toolchain CI & Experimental (See [`experimental/README.md`](experimental/README.md))
| Target | Status | Notes |
| --- | --- | --- |
| **Verilog RTL + TB (`target verilog` / `verilog_tb`)** | **CI: `iverilog` + `verilator` / local: emitted** | Multi-bit buses, bitwise ops, FSM states, auto-generated `_tb.v` (`apps/14_chip_mac_array.sutra`) |
| **ARM64 (`target arm64`)** | **CI: `qemu-aarch64` / local: opcode-checked** | Static AArch64 ELF64 (`EM_AARCH64=183`): strings, vars, arith, `if`/`when`, `while`/`for`, `to` actions + `give back`, `itoa64` |
| **GPU (`target cuda` / `wgsl`)** | **Emitted only** | CUDA C++ and WebGPU WGSL shaders (no GPU/`nvcc` on host) |

### Deferred
- **Native Windows PE32+ `.exe` & macOS Mach-O emitters.**
- **Pure-assembly TLS 1.3 / HTTPS** (raw TCP / plain HTTP only today).
- **Direct X11 / Wayland / Win32 pixel GUI** (UI uses HTML/CSS/JS over local HTTP, `target html`, or offline PWA).
- **Bare-metal kernel drivers** (user-space Linux syscalls only).

## Repository Layout

- `sutra` — Verified self-hosted Linux x86-64 compiler (**400,232 bytes**, `Sutra v8.0.0`)
- `src/sutra.sutra` — Full self-hosted compiler source (written in Sutra)
- `src/sutra_vm_wasm.sutra` — Pure-Sutra source compiling to `site/sutra.wasm` (`1,303` bytes, 31 exports)
- `assets/` — High-DPI branding assets: `sutra_logo.svg`, `sutra_logo.png`, `sutra_logo_dark.png`, `sutra_icon_192.png`, `sutra_icon_512.png`, `sutra_icon.png`
- `sutractl` — CLI runner (`run`, `build`, `emit`, `libs`, `check`, `watch`, `repl`, `studio`, `self-host`, `test`)
- `studio/` — Sutra Studio (`sutra_studio.sutra`, 1,858 lines → `sutra-studio`, **87,607 bytes** static ELF64; calm 3-zone `ui/index.html`; `desktop_launcher.py`)
- `stdlib/` — 16 pure-Sutra libraries + `catalog.json`
- `apps/` — 15 showcase apps (incl. `14_chip_mac_array.sutra` and `15_ai_agent_sandbox.sutra`)
- `scripts/bench_sandbox.sh` — Live AI agent sandbox cold-start/size/blocking benchmark
- `site/` — Download center (`index.html`), live browser playground (`playground.html`, `sutra.wasm`), offline PWA (`studio.html`, `manifest.json`, `sw.js`), and synced branding assets
- `install/` — Honest cross-platform installers (`linux/`, `windows/`, `macos/`, `android-termux/`, `ios/`)
- `docs/` — [`grammar_ebnf.md`](docs/grammar_ebnf.md), [`language_spec.md`](docs/language_spec.md), [`karaka_ir.md`](docs/karaka_ir.md)
- `experimental/README.md` — Explicit scope boundary for experimental & deferred items
- `tests/run_tests.sh` — Portable automated test suite (`HOME`-safe, `pipefail`-safe, Python fallbacks, `gcc`-guarded FFI)
- `seed/sutra-v3` — Archived v3 bootstrap binary (not required for ongoing self-hosting)
