# Sutra v7 Language & Studio Specification

For the formal grammar, token rules, K-IR mapping, and `E001`–`E009` diagnostic schema, see [`grammar_ebnf.md`](./grammar_ebnf.md).

## Targets

### Verified Core Targets
```sutra
target elf       # default (0): standalone Linux x86-64 ELF64 binary (zero libc)
target ir        # (1): human-readable Kāraka-IR frame dump
target qasm      # (3): OpenQASM 3.0 quantum circuit output
target html      # (4): single-file offline reactive HTML/CSS/JS app
target sql       # (5): SQL DDL/DML output (CREATE/INSERT/SELECT/DELETE)
target wasm      # (6): binary WebAssembly module (i64, if/else, recursion)
target check     # (10): multi-error structured JSON diagnostics
```

### Experimental / Emitted-Only Targets
See [`../experimental/README.md`](../experimental/README.md) for verification gaps:
```sutra
target verilog     # (2): Verilog-2001 RTL (multi-bit buses, bitwise ops, FSM state/when/next; CI: iverilog + verilator)
target verilog_tb  # (11): Auto-generated Verilog-2001 testbench (_tb.v) for chip modules
target arm64       # (7): standalone static AArch64 ELF64 (strings, int vars, arith, if/when, while/for, actions; CI: qemu-aarch64)
target cuda        # (8): CUDA C++ GPU kernels (relu, sigmoid, matmul; emitted only)
target wgsl        # (9): WebGPU WGSL compute shaders (relu, sigmoid; emitted only)
```

## Compiler CLI Flags (`./sutra`, `400,232` bytes)
- *(no args)* — reads Sutra source from `stdin`, writes compiled output to `stdout` (backward compatible).
- `--version` — prints `Sutra v10.0.0` (exit `0`).
- `--help` / `-h` — prints `Sutra v10.0.0 - self-hosted native compiler` usage summary (exit `0`).
- `--libs` — native zero-libc `sys_getdents64` listing of sorted `*.sutra` modules inside `stdlib/` (least-privilege `allow folder "stdlib"`, exit `0`; prints `could not open stdlib directory` to `stderr` and exits `1` if missing).
- `--check [<file>]` — multi-error check mode (`line N:C [E00X|W001] message (hint: ...)` to `stderr`; exit `0` when clean or warnings-only, `1` on errors).
- `--check-json [<file>]` / `--check --json [<file>]` — emits `{"ok":bool,"errors":[{"line":N,"col":C,"severity":"error|warning","code":"E00X|W001","message":"...","hint":"..."}]}` to `stdout` (exit `0`; `"ok":true` when only `W001` warnings exist).

## `sutractl` v7 Commands
- `./sutractl run <file.sutra>` — compiles and executes (auto-composes companion `<basename>.defs.sutra` if present).
- `./sutractl build <file.sutra> <out>` — compiles to a standalone binary.
- `./sutractl emit <file.sutra> <out>` — emits target artifact (`ir`, `sql`, `html`, `wasm`, `qasm`, or experimental targets).
- `./sutractl libs` — lists bundled standard libraries via `"$SUTRA" --libs` (with fallback listing `stdlib/*.sutra` on older binaries).
- `./sutractl check [--json] <file.sutra>` — live multi-error check with companion `.defs.sutra` line remapping.
- `./sutractl watch <file.sutra>` — polls main + companion `.defs.sutra` every `0.4s` (pure bash/`stat`); live-checks, then builds/runs with `compile_ms` / `run_ms` when clean.
- `./sutractl repl` — interactive `sutra> ` shell with session history, persistent temp `.defs.sutra` + body buffers, multi-line `:` blocks, and `:help`, `:defs [line]`, `:show`, `:check`, `:clear [all|defs|body]`, `:save <path>`, `:quit`. Bad lines are rejected before committing.
- `./sutractl studio [--port 7420] [--desktop]` — starts Sutra Studio (`studio/sutra-studio`, building from `studio/sutra_studio.sutra` if missing) or launches the standalone desktop wrapper (`python3 studio/desktop_launcher.py --port <port>`).
- `./sutractl self-host` — verifies bit-for-bit reproducible rebuild (`sutra == sutra2 == sutra3`).
- `./sutractl test` — runs the automated test suite (`tests/run_tests.sh`, 128 automated tests).

## Standard Library (16 Pure-Sutra Modules + `stdlib/catalog.json`)
None of the modules grant top-level `allow` capabilities so callers retain explicit sandbox and `deny` control:
- **Core:** `text.sutra`, `defs_starter.defs.sutra`
- **Math:** `math.sutra`, `stats.sutra`
- **Data:** `data_structures.sutra` (stack/queue/search/sort), `hash.sutra` (non-cryptographic overflow-safe FNV-1a-style, DJB2, additive checksum)
- **Test:** `test.sutra` (`allow screen`; `assert_true` expects integer `1`/`0`)
- **OS:** `os.sutra` (`allow os`, `allow env`), `time.sutra` (`allow program "date"` for `date +%s%3N`)
- **AI:** `ai.sutra` (`allow ai`)
- **Quantum:** `quantum.sutra` (pair with `allow quantum`)
- **Hardware:** `hardware.sutra` (pair with `allow hw` for `realtime`/`chip`)
- **DB:** `db.sutra` (RFC-4180 CSV escaping/formatting)
- **Web:** `json.sutra`, `web.sutra` (HTML escaping, JSON pairs, percent URL encoding)
- **FFI:** `so_loader.sutra` (`allow file`, `allow ffi`)

## Capabilities & Policy Overrides (*Utsarga–Apavāda*)
```sutra
allow screen
allow input
allow file "note.txt"
allow folder "/tmp/work"
allow env
allow os
allow program "date"
allow port 8080
allow db "school.sdb"
allow net
allow ai
allow hw
allow quantum
allow ffi "libdyn.so"

deny file "note.txt"      # Specific deny always overrides allow (incl. allow os)
deny folder "/tmp/secret"
deny env
deny os
deny program "sh"
deny port 8080
deny db "secret.sdb"
```
Dynamic (non-literal) file/folder paths require `allow os` (with no `deny os`). Literal paths reject `..` escapes and check `deny file`/`deny folder` first.

## Core Syntax, Companion `.defs.sutra`, & Conversational Aliases
- **Imports**: `use "stdlib/stats.sutra"` and `use defs "stdlib/defs_starter.defs.sutra"` (Linux `sys_openat`/`sys_read`, cycle-guarded). Calling any stdlib export without importing emits `E004` with `add: use "stdlib/<lib>.sutra"`.
- **Constants & Read-Only Bindings**:
  - `define PORT as 7420` (top-level lexical constant usable in expressions, buffer sizes, ports, `repeat`, and file paths; column 0 only).
  - `keep APP_NAME as "Studio"` or `keep "APP_NAME" as "Studio"` (read-only binding; reassignment or redefinition fails with `E005`, including as a `for` loop counter).
- **Conversational Aliases & Loops**:
  - `make count be 0` (= `set count to 0`, `create count to 0`)
  - `when count is at least 1:` / `otherwise when ...:` / `else when ...:` (= `if`/`otherwise if`)
  - `for i from 0 to 10 step 2:` / `for j from 5 to 1 step -2:` (optional contextual `step` for ascending or countdown loops)
  - `repeat 3 times:` (bounded loop using a fresh hidden counter)
  - `ask user "Name: " into name` (also `ask user number` / `ask user decimal`)
  - `show` / `print` (= `say`), `else` (= `otherwise`), `exit loop` (= `leave`)
- **Smart Diagnostics & Newcomer Hints**: `E001` suggests Sutra equivalents for `=`, `/`, `;`, `{`, `}`, `!`, `[`, `]`, `+`, `*`, `<`, `>`, `&`, `|`; `E003` recognizes Python/JS/C words (`import`, `def`, `return`, `elif`, `let`, `var`, `const`, `class`, `struct`, `echo`, `printf`, `break`, `pass`, etc.); `E004` detects missing `stdlib/*.sutra` imports; `W001` flags unused mutable local variables (skipping `_`-prefixed names, params, loop counters, and `keep` constants).
- **String Interpolation**: `show "Hello {name}, score={score}, gpa={gpa}!"` (interpolates variables and `keep` bindings; lexical `define` constants, JSON literals like `"{\"ok\":true}"`, and non-identifier braces remain literal).
- **Actions**: `to double with n:`, zero-arg `to magic:`, typed `to text greeting:`, `to decimal half with decimal x:`, plus `text`, `list`, `decimal`, `decimals`, `bytes` parameter annotations. Note: parameter names cannot collide with existing `shared` or action names.
- **Error Safety**: `try:` / `if it fails:` catches runtime traps (divide-by-zero, overflow, bounds, recursion, sqrt negative, OOM).
- **Dynamic Memory**: `shared heap h size 64` (Linux `sys_mmap`, doubles automatically) and `shared map m` (`sys_mmap` FNV-1a hash map, auto-rehashes).
- **Strict Ambiguity Refusal (`E006`)**: bracket mixed `plus`/`times`, `and`/`or`, chained comparisons, and nested calls.

## Zero-Libc OS Syscalls, CLI Args & Environment
Entry prologue saves `argc` (`0x10011850`), `argv` (`0x10011858`), and `envp` (`0x10000000`):
```sutra
allow os
allow env
shared text buf size 512

make n be args count
arg 0 into buf
env "HOME" into buf
current folder into buf
make folder "/tmp/demo"               # sys_mkdirat (258, 0755) -> status
write "hi" to file "/tmp/demo/a.txt"
list files in "/tmp/demo" into buf    # sys_getdents64 (217) -> status = count or -1
make exists be file exists "/tmp/demo/a.txt"   # sys_faccessat (269) -> 1/0
rename file "/tmp/demo/a.txt" to "/tmp/demo/b.txt"  # sys_renameat (264) -> status
delete file "/tmp/demo/b.txt"         # sys_unlinkat (263, AT_REMOVEDIR fallback) -> status
change folder "/tmp"                  # sys_chdir (80) -> status
```
Pure-Sutra wrappers live in [`../stdlib/os.sutra`](../stdlib/os.sutra) and are showcased in [`../apps/13_os_file_manager.sutra`](../apps/13_os_file_manager.sutra).

## OOP, Persistent DB/SQL, AI, Web/HTTP/WASM, FFI, Hardware & Quantum
- **OOP (`trait`, `thing from`, methods):** prefix inheritance, static trait enforcement, `do method on obj [with arg1, arg2]`.
- **Persistent DB & SQL:** `shared table`, `insert into`, `delete from ... where`, `save table`/`load table` (binary `SDB1`), `select from`, and `target sql` (`sqlite3`-verified).
- **AI / Tensor (`allow ai`, native SSE2):** `dot`, `cosine`, `relu`, `sigmoid`, `matmul`, `nearest` (plus [`../stdlib/ai.sutra`](../stdlib/ai.sutra)).
- **Web / UI / HTTP / TCP / WASM:** `ui page` (`target html`), `serve` / `serve parallel` (forking workers + `wait4` reaper + fragmented-POST `rt_http_read`), `http method/path/body from`, `reply html/json/plain/missing/status/file`, plain-TCP `fetch` (`allow net`), and binary `target wasm` (`i64` arithmetic, conditionals, recursion).
- **C-ABI & ELF64 `.so` FFI (`allow ffi`):** raw `.bin` `ffi`, `map_exec`, `call_addr`, and `stdlib/so_loader.sutra`. Forbidden inside `realtime` loops.
- **Hardware / RTL & Real-Time Robotics (`allow hw`):** `chip` (emitted-only Verilog-2001) and `realtime every <ms> ms for <cycles> cycles:` (monotonic `clock_gettime`/`clock_nanosleep`).
- **Quantum Computing (`allow quantum`):** `quantum <1..8> qubits:` (`h`, `x`, `y`, `z`, `s`, `t`, `cnot`, `cz`, `swap`, `measure`), `target qasm` (OpenQASM 3.0), native SSE2 state-vector simulator (`qprob`, `qprob1`, projective `qmeas`).

## Sutra Studio v10.0 (Plain White/Black Local & Offline PWA IDE)
Served on `http://127.0.0.1:7420` by `studio/sutra_studio.sutra` (1,858 lines → `studio/sutra-studio`, **89,228 bytes** static x86-64 ELF64, recompiled cleanly by `Sutra v10.0.0`; compile-time `STUDIO_PORT=7420`):
- **Classic zero-build UI (`studio/ui/index.html` & `site/studio.html`):** plain `#ffffff` white default / `#0c0c0c` black toggle, sharp 0–2 px borders, zero gradients/pills, high-DPI monochrome `S` + line emblem, installable offline PWA (`site/manifest.json`, cache-first `site/sw.js`).
- **Desktop & Chromebook (`> 900px`):** persisted resizable split panes (including horizontal `rsDefs` resizer above docked `.defs.sutra`), native `<dialog closedby="any">` Command Palette (`Ctrl+K` / `Cmd+K`), keyboard shortcuts (`Ctrl+Enter` Run, `Ctrl+S` Save, `Ctrl+Shift+C` Check), and status bar (`Ln:Col`, active target, clickable `E`/`W` diagnostics count, compile time in `ms`).
- **Mobile & Tablet (`<= 900px`):** touch-friendly bottom navigation bar (**Files/Libs**, **Code**, **Console**, **Preview**) with safe-area insets and `44×44px` coarse-pointer targets, quick-insert Sutra syntax toolbar (`allow`, `to`, `when`, `show`, `set`, `give back`, `:`, `Tab(4)`), and offline `localStorage` draft autosave.
- **Workspace features:** `Files | Libs` sidebar (`Workspace` default / `Full OS` toggle + searchable/filterable 16-library browser with `Insert use` & `Open`), 0 px-aligned `.sutra` editor + docked `.defs.sutra` panel, live console, parallel code mirror with opt-in Local AI Bridge (`Scoped Mirror Only` default vs `Direct File Read + Diff Patch`; built-in hints fallback when offline), safety-gated terminal drawer (`Enable Terminal` OFF by default).
- **Inbuilt Browser & Live Preview:** renders `target html` (`srcdoc`, `sandbox="allow-scripts allow-forms"` without `allow-same-origin`), interactive `target wasm` runner (`b64`), and separate-origin local server URLs inside a sandboxed `<iframe>`. External websites sending `X-Frame-Options`/CSP block framing inside browser-hosted IDEs; use `studio/desktop_launcher.py` (`./sutractl studio --desktop`) for standalone window mode (`pywebview` → Chromium/Chrome/Edge `--app=` → `webbrowser.open()`).
- **12 Routes (plus `GET /favicon.ico`):** `GET /` (`/index.html`), `GET /api/files?dir=`, `GET /api/libraries`, `POST /api/file/{read,save,new,delete}`, `POST /api/check`, `POST /api/run`, `POST /api/emit`, `POST /api/exec`, `POST /api/ai/ask`. Compiles relative to workspace root (or validated parent dir for `../` imports).

## Deferred Items
- **Deferred:** Pure-assembly TLS 1.3/HTTPS, direct X11/Wayland/Win32 pixel GUI, native PE32+ `.exe` / Mach-O emitters, and bare-metal kernel drivers (see [`../experimental/README.md`](../experimental/README.md)).
