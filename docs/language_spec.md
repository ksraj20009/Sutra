# Sutra v6 Language & Studio Specification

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
target verilog   # (2): Verilog-2001 RTL module output (emitted only)
target arm64     # (7): standalone static AArch64 ELF64 (literal say/show/print; opcode-checked only)
target cuda      # (8): CUDA C++ GPU kernels (relu, sigmoid, matmul; emitted only)
target wgsl      # (9): WebGPU WGSL compute shaders (relu, sigmoid; emitted only)
```

## Compiler CLI Flags (`./sutra`)
- *(no args)* — reads Sutra source from `stdin`, writes compiled output to `stdout` (backward compatible).
- `--version` — prints `Sutra v6.0.0` (exit `0`).
- `--help` / `-h` — prints usage summary (exit `0`).
- `--check [<file>]` — multi-error check mode (`line N:C [E00X] message (hint: ...)` to `stderr`; exit `0` clean, `1` on errors).
- `--check-json [<file>]` / `--check --json [<file>]` — emits `{"ok":bool,"errors":[{"line":N,"col":C,"severity":"error","code":"E00X","message":"...","hint":"..."}]}` to `stdout` (exit `0`).

## `sutractl` v6 Commands
- `./sutractl run <file.sutra>` — compiles and executes (auto-composes companion `<basename>.defs.sutra` if present).
- `./sutractl build <file.sutra> <out>` — compiles to a standalone binary.
- `./sutractl emit <file.sutra> <out>` — emits target artifact (`ir`, `sql`, `html`, `wasm`, `qasm`, or experimental targets).
- `./sutractl check [--json] <file.sutra>` — live multi-error check with companion `.defs.sutra` line remapping.
- `./sutractl watch <file.sutra>` — polls main + companion `.defs.sutra` every `0.4s` (pure bash/`stat`); live-checks, then builds/runs with `compile_ms` / `run_ms` when clean.
- `./sutractl repl` — interactive `sutra> ` shell with session history, persistent temp `.defs.sutra` + body buffers, multi-line `:` blocks, and `:help`, `:defs [line]`, `:show`, `:check`, `:clear [all|defs|body]`, `:save <path>`, `:quit`. Bad lines are rejected before committing.
- `./sutractl studio [--port 7420] [--desktop]` — starts Sutra Studio (`studio/sutra-studio`, building from `studio/sutra_studio.sutra` if missing) or launches the standalone desktop wrapper (`python3 studio/desktop_launcher.py --port <port>`).
- `./sutractl self-host` — verifies bit-for-bit reproducible rebuild (`sutra == sutra2 == sutra3`).
- `./sutractl test` — runs the automated test suite (`tests/run_tests.sh`).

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

## Core Syntax, Companion `.defs.sutra`, & v6 Conversational Aliases
- **Imports**: `use "stdlib/os.sutra"` and `use defs "stdlib/defs_starter.defs.sutra"` (Linux `sys_openat`/`sys_read`, cycle-guarded).
- **Constants & Read-Only Bindings**:
  - `define PORT as 7420` (top-level lexical constant usable in expressions, buffer sizes, ports, `repeat`, and file paths; column 0 only).
  - `keep APP_NAME as "Studio"` or `keep "APP_NAME" as "Studio"` (read-only binding; reassignment or redefinition fails with `E005`).
- **Conversational Aliases**:
  - `make count be 0` (= `set count to 0`, `create count to 0`)
  - `when count is at least 1:` / `otherwise when ...:` / `else when ...:` (= `if`/`otherwise if`)
  - `repeat 3 times:` (bounded loop using a fresh hidden counter)
  - `ask user "Name: " into name` (also `ask user number` / `ask user decimal`)
  - `show` / `print` (= `say`), `else` (= `otherwise`), `exit loop` (= `leave`)
- **String Interpolation**: `show "Hello {name}, score={score}, gpa={gpa}!"` (interpolates simple variable identifiers `{var}`; JSON literals like `"{\"ok\":true}"` and non-identifier braces remain literal).
- **Actions**:
  - `to double with n:` / `give back n times 2`
  - Zero-arg returning actions: `to magic: give back 42`
  - Typed return/params: `to text greeting:`, `to decimal half with decimal x:`
- **Error Safety**: `try:` / `if it fails:` catches runtime traps (divide-by-zero, overflow, bounds, recursion, sqrt negative, OOM).
- **Dynamic Memory**:
  - `shared heap h size 64` (Linux `sys_mmap`, doubles automatically on `add`).
  - `shared map m` (`sys_mmap` FNV-1a hash map, auto-rehashes; `set entry k of m to v`, `entry k of m`, `has entry k in m`, `size of m`, `clear m`).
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
make folder "/tmp/demo"         # sys_mkdirat (258, 0755) -> status
write "hi" to file "/tmp/demo/a.txt"
list files in "/tmp/demo" into buf   # sys_getdents64 (217) -> status = count or -1
make exists be file exists "/tmp/demo/a.txt"   # sys_faccessat (269) -> 1/0
rename file "/tmp/demo/a.txt" to "/tmp/demo/b.txt"  # sys_renameat (264) -> status
delete file "/tmp/demo/b.txt"   # sys_unlinkat (263, AT_REMOVEDIR fallback) -> status
change folder "/tmp"            # sys_chdir (80) -> status
```
Pure-Sutra wrappers are provided in [`stdlib/os.sutra`](../stdlib/os.sutra) and showcased in [`apps/13_os_file_manager.sutra`](../apps/13_os_file_manager.sutra).

## OOP (`trait`, `thing from`, methods)
```sutra
trait speaker:
    needs speak

thing animal:
    age
    text name size 30

thing dog from animal follows speaker:
    energy
    to speak with self:
        say name of self
```
Invoke with `do speak on rover` (or `do method on obj with arg1, arg2`). Missing trait methods fail at compile time with `E007`/`BLOCKED:`.

## Persistent DB & SQL
```sutra
allow db "todos.sdb"
allow file "todos.sdb"
shared table todos with id, text task, done
insert into todos values 1, "Write Sutra v6", 1
delete from todos where id is 1
save table todos to file "todos.sdb"
load table todos from file "todos.sdb"
select from todos where done is 0
```
Works natively via binary `SDB1` format and emits standard SQL under `target sql` (`sqlite3`-verified).

## AI / Tensor (Native SSE2)
Requires `allow ai`: `dot of a, b`, `cosine of a, b`, `relu of x`, `sigmoid of x`, `matmul a, b into c size r, k, n`, `nearest q in docs count m dims d`.

## Web / UI / HTTP / TCP Client / WASM
- `ui page "Title":` with `ui heading`, `ui text`, `ui state <name> to <n>`, `ui button "Label" adds <n> to <state>` → `target html`.
- `serve on port N into request:` and `serve parallel on port N into request:` (forking workers + `wait4(-1, NULL, WNOHANG, NULL)` reaper; `rt_http_read` loops `sys_read` until full `Content-Length` body is received).
- Request helpers: `http method from req into dst`, `http path from req into dst`, `http body from req into dst`.
- Response helpers: `reply html x` (or `reply x`), `reply json x`, `reply plain x`, `reply missing x` (404), `reply status <code> text <ctype> with <body>`, `reply file <path> [text <ctype>]` (auto MIME, 404 if missing).
- Native TCP/HTTP client (`allow net`): `fetch "127.0.0.1" port 8084 path "/api/status" into resp`. (Plain HTTP only; TLS 1.3/HTTPS is deferred.)
- `target wasm`: compiles integer `to` actions directly to binary `.wasm`.

## Sutra Studio (Zero-Build Local IDE)
Served on `http://127.0.0.1:7420` by the native Sutra backend (`studio/sutra_studio.sutra`) and zero-build UI (`studio/ui/index.html`):
- **Explorer** (`Workspace` default / `Full OS` toggle), **Main `.sutra` Editor** (syntax highlighting, live squiggles, `.defs.sutra` autocomplete), **Docked `.defs.sutra` Panel**, **Live Console** (`stdout`, `stderr`, exit badge, `compile_ms`/`run_ms`), **Parallel Code Mirror + Opt-in Local AI Bridge** (`Scoped Mirror Only` default vs `Direct File Read + Diff Patch` with Apply/Reject; works offline with built-in hints when no local Ollama endpoint is running), and **Safety-Gated Terminal Drawer** (`Enable Terminal` toggle OFF by default).
- **Inbuilt Browser & Live Preview:** renders `target html` (`srcdoc`, `sandbox="allow-scripts allow-forms"` without `allow-same-origin`), interactive `target wasm` runner (`b64`), and separate-origin local server URLs inside a sandboxed `<iframe>`. External websites that send `X-Frame-Options` or restrictive CSP headers cannot load inside a browser-hosted iframe; use the optional `studio/desktop_launcher.py` (`./sutractl studio --desktop`) for standalone window mode (`pywebview` → Chromium/Chrome/Edge `--app=` → `webbrowser.open()`).
- **REST Contract:** `GET /api/files?dir=`, `POST /api/file/read`, `POST /api/file/save`, `POST /api/file/new`, `POST /api/file/delete`, `POST /api/check`, `POST /api/run`, `POST /api/emit`, `POST /api/exec`, `POST /api/ai/ask`.

## C-ABI & Dynamic ELF64 `.so` FFI
Requires `allow ffi "path"`: raw `.bin` (`set r to ffi "cfunc.bin" with 6, 4, 7`), `map_exec of <bytes_or_text>`, `call_addr <ptr> [with a, b, c]`, and `stdlib/so_loader.sutra` (`so_load`, `so_sym`). Forbidden inside `realtime` loops.

## Hardware / RTL & Real-Time Robotics
Requires `allow hw`: `chip <name>:` (emitted-only Verilog-2001 under `target verilog`) and `realtime every <ms> ms for <cycles> cycles:` (monotonic `clock_gettime`/`clock_nanosleep`, static determinism checks).

## Quantum Computing
Requires `allow quantum`: `quantum <1..8> qubits:` with `h`, `x`, `y`, `z`, `s`, `t`, `cnot`, `cz`, `swap`, `measure`; emits OpenQASM 3.0 under `target qasm` and executes natively via SSE2 double-precision complex state-vector simulation (`qprob`, `qprob1`, projective `qmeas`).

## Deferred Items & Note on "Clovia"
- **Deferred:** Pure-assembly TLS 1.3/HTTPS, direct X11/Wayland/Win32 pixel GUI, and bare-metal kernel drivers (see [`../experimental/README.md`](../experimental/README.md)).
- **"Clovia" note:** No component, file, or reference named **"Clovia"** existed anywhere in this repository; nothing was removed pending clarification from the user.
