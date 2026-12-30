# Sutra v4 Language Specification (Quick Reference)

## Targets
```sutra
target elf       # default: standalone Linux x86-64 ELF64 binary
target ir        # human-readable Karaka-IR frame dump
target verilog   # Verilog-2001 RTL module output
target qasm      # OpenQASM 3.0 quantum circuit output
target html      # self-contained reactive HTML/CSS/JS app
target sql       # SQL DDL/DML output
target wasm      # binary WebAssembly module for integer actions
```

## Capabilities & Policy Overrides
```sutra
allow screen
allow input
allow file "note.txt"
allow program "date"
allow port 8080
allow db "school.db"
allow net
allow ai
allow hw
allow quantum
allow ffi "cfunc.bin"

deny file "note.txt"     # Utsarga-Apavada: specific deny overrides allow
deny program "sh"
deny port 8080
deny db "secret.db"
```

## Core Syntax & v4 Additions
- Imports: `use "stdlib/math.sutra"` (loaded via Linux `sys_openat`/`sys_read`, cycle-guarded).
- Aliases: `create` = `set`, `show`/`print` = `say`, `else` = `otherwise`, `exit loop` = `leave`.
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

## SQL / Table DB
```sutra
allow db "school.db"
shared table users with id, text name, score
insert into users values 1, "Asha", 92
select from users where score is at least 80
```
Works natively on x86-64 AND emits standard SQL under `target sql`.

## AI / Tensor (Native SSE2)
Requires `allow ai`:
- `dot of a, b` → `decimal`
- `cosine of a, b` → `decimal`
- `relu of x` → `decimal`
- `sigmoid of x` → `decimal` (range-reduced degree-7 Taylor `exp` in SSE2)
- `matmul a, b into c size r, k, n`
- `nearest q in docs count m dims d` → best cosine-similarity index (`0..m-1`)

## Web / UI / HTTP / WASM
- `ui page "Title":` with `ui heading`, `ui text`, `ui state <name> to <n>`, `ui button "Label" adds <n> to <state>` → `target html`.
- `serve on port N into request:` supports `reply page` (`text/html`), `reply json data` (`application/json`), and `reply plain data` (`text/plain`).
- `target wasm` compiles integer `to` actions directly into a binary `.wasm` module (`i64` ops: `plus`, `minus`, `times`, `divided by`, `remainder`).

## C-ABI FFI
Requires `allow ffi "path.bin"`. Loads raw position-independent System V AMD64 machine code into `sys_mmap(PROT_READ|PROT_WRITE|PROT_EXEC)` and invokes it with up to 4 integer arguments (`rdi`, `rsi`, `rdx`, `rcx`, 16-byte aligned stack, return in `rax`).

## Hardware / RTL & Real-Time Robotics
Requires `allow hw`.
- `chip <name>:` (`input`, `output`, `register`, `wire`, `on clock:`) → Verilog-2001 under `target verilog`.
- `realtime every <ms> ms for <cycles> cycles:` runs with absolute monotonic `clock_gettime`/`clock_nanosleep` deadlines and exposes `rt_cycle`. Non-deterministic operations are statically rejected.

## Quantum Computing
Requires `allow quantum`.
- `quantum <1..8> qubits:` with `h`, `x`, `y`, `z`, `cnot`, `measure`.
- Under `target qasm`: emits OpenQASM 3.0.
- Under default ELF64: executes an exact complex double-precision SSE2 state-vector simulator (`qprob of <basis_idx>`, `qprob1 of <qubit>`).
