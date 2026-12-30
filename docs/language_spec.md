# Sutra v5 Language Specification (Quick Reference)

## Targets
```sutra
target elf       # default: standalone Linux x86-64 ELF64 binary
target ir        # human-readable Karaka-IR frame dump
target verilog   # Verilog-2001 RTL module output
target qasm      # OpenQASM 3.0 quantum circuit output
target html      # self-contained reactive HTML/CSS/JS app
target sql       # SQL DDL/DML output (CREATE/INSERT/SELECT/DELETE)
target wasm      # binary WebAssembly module (i64, if/else, recursion)
target arm64     # standalone statically linked AArch64 ELF64 (literal say/show/print)
target cuda      # CUDA C++ GPU kernels (relu, sigmoid, matmul)
target wgsl      # WebGPU WGSL compute shaders (relu, sigmoid)
```

## Capabilities & Policy Overrides
```sutra
allow screen
allow input
allow file "note.txt"
allow program "date"
allow port 8080
allow db "school.sdb"
allow net
allow ai
allow hw
allow quantum
allow ffi "libdyn.so"

deny file "note.txt"     # Utsarga-Apavada: specific deny overrides allow
deny program "sh"
deny port 8080
deny db "secret.sdb"
```

## Core Syntax & v4/v5 Additions
- Imports: `use "stdlib/math.sutra"` (loaded via Linux `sys_openat`/`sys_read`, cycle-guarded).
- Aliases: `create` = `set`, `show`/`print` = `say`, `else` = `otherwise`, `exit loop` = `leave`.
- String interpolation: `show "Hello {name}, score={score}, gpa={gpa}!"` (interpolates local/shared vars; leaves JSON literals like `"{\"ok\":true}"` untouched).
- Actions:
  - `to double with n:` / `give back n times 2`
  - Zero-arg returning actions: `to magic: give back 42`
  - Text return type: `to text greeting: give back "namaste"`
  - Decimal return type: `to decimal half with decimal x: give back x divided by 2`
- Error safety: `try:` / `if it fails:` catches runtime traps (divide-by-zero, overflow, bounds, recursion, sqrt negative, out of memory).
- Dynamic memory:
  - `shared heap h size 64` (backed by Linux `sys_mmap`, doubles automatically on `add`).
  - `shared map m` (`sys_mmap` FNV-1a hash map, auto-rehashes; `set entry k of m to v`, `entry k of m`, `has entry k in m`, `size of m`, `clear m`).
- Strict ambiguity refusal: bracket mixed `plus`/`times`, `and`/`or`, chained comparisons, and nested calls.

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
Call methods with `do speak on rover` (or `do method on obj with arg1, arg2`). Missing trait methods fail at compile time with `BLOCKED:`.

## Persistent DB & SQL
```sutra
allow db "todos.sdb"
allow file "todos.sdb"
shared table todos with id, text task, done
insert into todos values 1, "Write Sutra v5", 1
delete from todos where id is 1
save table todos to file "todos.sdb"
load table todos from file "todos.sdb"
select from todos where done is 0
```
Works natively on x86-64 (binary `SDB1` on-disk format across processes) AND emits standard SQL (`CREATE TABLE`, `INSERT INTO`, `DELETE FROM`, `SELECT * FROM ... WHERE ...`) under `target sql`.

## AI / Tensor (Native SSE2)
Requires `allow ai`:
- `dot of a, b` → `decimal`
- `cosine of a, b` → `decimal`
- `relu of x` → `decimal`
- `sigmoid of x` → `decimal` (range-reduced degree-7 Taylor `exp` in SSE2)
- `matmul a, b into c size r, k, n`
- `nearest q in docs count m dims d` → best cosine-similarity index (`0..m-1`)

## Web / UI / HTTP / TCP Client / WASM
- `ui page "Title":` with `ui heading`, `ui text`, `ui state <name> to <n>`, `ui button "Label" adds <n> to <state>` → `target html`.
- `serve on port N into request:` and `serve parallel on port N into request:` (forking worker processes + `wait4(-1, NULL, WNOHANG, NULL)` reaper).
- Responses: `reply page` (`text/html`), `reply json data` (`application/json`), `reply plain data` (`text/plain`), and `reply missing data` (HTTP `404 Not Found`).
- Native TCP/HTTP client (`allow net`): `fetch "127.0.0.1" port 8084 path "/api/status" into resp`.
- `target wasm` compiles integer `to` actions directly into a binary `.wasm` module (`i64` arithmetic, comparisons, `if`/`otherwise`, and recursion).

## C-ABI & Dynamic ELF64 `.so` FFI
Requires `allow ffi "path"`.
- Raw `.bin`: `set r to ffi "cfunc.bin" with 6, 4, 7`.
- Low-level primitives (guarded by `allow ffi` and forbidden inside `realtime` loops):
  - `map_exec of <bytes_or_text>` → maps a copy via `sys_mmap(PROT_RWX)` and returns base address.
  - `call_addr <ptr> [with a, b, c]` → System V AMD64 call (16-byte aligned stack, up to 3 integer args in `rdi`/`rsi`/`rdx`, return in `rax`).
- Pure-Sutra ELF64 loader: `use "stdlib/so_loader.sutra"` (`so_load of "lib.so"`, `so_sym of "fn_name"`).

## Hardware / RTL & Real-Time Robotics
Requires `allow hw`.
- `chip <name>:` (`input`, `output`, `register`, `wire`, `on clock:`) → Verilog-2001 under `target verilog`.
- `realtime every <ms> ms for <cycles> cycles:` runs with absolute monotonic `clock_gettime`/`clock_nanosleep` deadlines and exposes `rt_cycle`. Non-deterministic operations are statically rejected.

## Quantum Computing
Requires `allow quantum`.
- `quantum <1..8> qubits:` with `h`, `x`, `y`, `z`, `s`, `t`, `cnot`, `cz`, `swap`, `measure`.
- Under `target qasm`: emits OpenQASM 3.0.
- Under default ELF64: executes an exact complex double-precision SSE2 state-vector simulator with `qprob of <basis_idx>`, `qprob1 of <qubit>`, and projective measurement collapse + renormalization via `qmeas of <qubit>` (deterministic LCG PRNG).
