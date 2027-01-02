# Sutra v8 Unified Kāraka-IR (K-IR)

Every Sutra program passes through the single 5-stage Pāṇinian pipeline inside [`src/sutra.sutra`](../src/sutra.sutra) (`Sutra v10.0.0`, **501,527 bytes** static Linux x86-64 ELF64, `needs_library == 0`):

1. **Padaccheda (Split)** — Tokenizes plain-English source into exact words, numbers, decimals, strings, layout indents, and line/column spans (`col` tracked alongside `line_no`, `begin`, `span`); loads `use` and `use defs` imports via `sys_openat`/`sys_read` with cycle protection.
2. **Anvaya (Understand)** — Parses declarations, conversational aliases (`make`/`when`/`repeat`/`ask user`), `define`/`keep` bindings, expressions (rejecting unbracketed mixed precedence with `E006`), and domain blocks into the unified **Kāraka Frame** table (`kir_*`).
3. **Śodhana (Verify)** — Checks types, definite assignment, read-only `define`/`keep` immutability (`E005`), `for` vs `shared` loop-variable collisions, trait compliance, real-time determinism rules, and *Utsarga–Apavāda* capability security (`E007`). In `check_mode` (`target check` / `--check` / `--check-json`), accumulates up to **64** structured diagnostics (`E001`–`E009`, `W001`) with Levenshtein nearest-name hints instead of halting on the first error.
4. **Anuvāda (Translate)** — Emits the selected target (`out_target = 0..11`) from the same compiler pipeline:
   - **Verified Core:**
     - `target elf` (`0`, default): standalone static Linux x86-64 ELF64 binary (zero libc, zero section headers).
     - `target ir` (`1`): human-readable Kāraka-IR frame dump (`# Sutra v10.0.0 Unified Karaka-IR (K-IR) Dump`).
     - `target qasm` (`3`): OpenQASM 3.0 quantum circuit.
     - `target html` (`4`): single-file offline reactive HTML/CSS/JS application.
     - `target sql` (`5`): standard SQL DDL/DML (`CREATE TABLE`, `INSERT INTO`, `DELETE FROM`, `SELECT ... WHERE ...`).
     - `target wasm` (`6`): spec-compliant WebAssembly binary (`.wasm`) with `i64` arithmetic, conditionals, and recursion.
     - `target check` (`10`): structured multi-error JSON diagnostics (`{"ok":bool,"errors":[...]}`).
   - **Cross-Toolchain & Experimental** (see [`../experimental/README.md`](../experimental/README.md)):
     - `target verilog` (`2`) / `target verilog_tb` (`11`): Verilog-2001 RTL (`module`, multi-bit buses, bitwise ops, FSM `state`/`when`/`next`) and matching auto-generated `_tb.v` testbench (`iverilog` + `verilator` in CI).
     - `target arm64` (`7`): standalone static Linux AArch64 ELF64 (`EM_AARCH64=183`, `svc #0` syscalls `64`/`93`: strings, int vars, arithmetic, `if`/`when`/`otherwise`, `while`/`for`, `to` actions + `give back`, `itoa64`; `qemu-aarch64` in CI).
     - `target cuda` (`8`): CUDA C++ GPU kernels (`sutra_relu`, `sutra_sigmoid`, `sutra_matmul`).
     - `target wgsl` (`9`): WebGPU WGSL compute shaders (`sutra_relu`, `sutra_sigmoid`).
5. **Prayoga (Execute)** — Runs natively on Linux x86-64 with zero external runtime dependencies: direct Linux syscalls (`getdents64` incl. built-in `--libs` under least-privilege `allow folder "stdlib"`, `mkdirat`, `unlinkat`, `renameat`, `faccessat`, `getcwd`, `chdir`), prologue `argc`/`argv`/`envp` capture, `sys_mmap` dynamic heap & hash map, SSE2 floats/tensors/quantum state-vector simulation with projective collapse, `clock_nanosleep` monotonic real-time loops, persistent `.sdb` tables, concurrent forking HTTP sockets with `Content-Length`-looping `rt_http_read`, raw TCP `fetch`, and System V AMD64 `.bin`/ELF64 `.so` FFI.

## Kāraka Frame Schema

| Slot | Sanskrit Role | Meaning |
| --- | --- | --- |
| `kir_dhatu` | *Dhātu* | Action opcode (`1..36`, listed below) |
| `kir_kartr` | *Kartṛ* | Subject / actor / declared name token |
| `kir_karman` | *Karman* | Primary object / target token |
| `kir_karana` | *Karaṇa* | Instrument / **capability** (`0..15`, listed below) |
| `kir_samp` | *Sampradāna* | Destination / operation subtype / numeric parameter |
| `kir_apad` | *Apādāna* | Source / count / secondary numeric parameter |
| `kir_adhi` | *Adhikaraṇa* | Locus / mode / gate kind / table index |
| `kir_line` | — | 1-based source line number |

### Dhātu Opcodes (`kir_dhatu`)

| ID | Opcode | ID | Opcode | ID | Opcode |
| --- | --- | --- | --- | --- | --- |
| 1 | `CAP_ALLOW` | 13 | `HTTP_REPLY` | 25 | `HW_MODULE` |
| 2 | `CAP_DENY` | 14 | `BRANCH` | 26 | `HW_RULE` |
| 3 | `DECL_SHARED` | 15 | `LOOP` | 27 | `RT_LOOP` |
| 4 | `DECL_THING` | 16 | `CALL` | 28 | `Q_BLOCK` |
| 5 | `DECL_ACTION` | 17 | `RETURN` | 29 | `Q_GATE` |
| 6 | `BIND` | 18 | `STOP` | 30 | `Q_MEASURE` |
| 7 | `UPDATE` | 19 | `DB_TABLE` | 31 | `TRY_BLOCK` |
| 8 | `IO_OUT` | 20 | `DB_INSERT` | 32 | `TRAIT_DECL` |
| 9 | `IO_IN` | 21 | `DB_SELECT` | 33 | `MAP_OP` |
| 10 | `FILE_OP` | 22 | `AI_OP` | 34 | `HEAP_OP` |
| 11 | `PROC_EXEC` | 23 | `UI_NODE` | 35 | `TARGET_SEL` |
| 12 | `HTTP_SERVE` | 24 | `FFI_CALL` | 36 | `USE_IMPORT` |

### Karaṇa Capability Slots (`kir_karana`)

`0` `none` · `1` `cap:screen` · `2` `cap:input` · `3` `cap:file` · `4` `cap:program` · `5` `cap:port` · `6` `cap:db` · `7` `cap:net` · `8` `cap:ai` · `9` `cap:hw` · `10` `cap:quantum` · `11` `cap:ffi` · `12` `cap:heap` · `13` `cap:env` · `14` `cap:os` · `15` `cap:folder`

## Capability Precedence (*Utsarga–Apavāda*)

General grants (`allow file "x"`, `allow folder "d"`, `allow env`, `allow os`, `allow port 8080`, `allow program "p"`, `allow db "d"`, `allow net`, `allow ffi "lib.so"`) are **always overridden** by specific denials (`deny file "x"`, `deny folder "d"`, `deny env`, `deny os`, `deny port 8080`, `deny program "p"`, `deny db "d"`).

- Dynamic (non-literal) OS/file paths require `allow os` (with no `deny os`).
- Literal paths check `deny file` / `deny folder` first, reject `..` directory escapes, then match exact/prefix grants or `allow os`.
- The compiler itself declares least-privilege `allow folder "stdlib"` to power `--libs`.
- Any privileged operation without a matching grant (or blocked by `deny`) fails statically with `E007` (`BLOCKED:`).

Inside `realtime every N ms for M cycles:`, non-deterministic operations (`while`, `run`, `ask`, `write`, `save`, `load`, `serve`, `fetch`, `insert`, `ffi`, `call_addr`, `map_exec`) are statically rejected with `BLOCKED: non-deterministic operation forbidden inside realtime loop`.

## Multi-Error Diagnostics & Compiler Buffers

See [`grammar_ebnf.md`](./grammar_ebnf.md#11-diagnostic-error-codes-e001e009) for the complete `E001`–`E009` table and JSON output format. Static buffer capacities in `src/sutra.sutra`: `source` 800 KB, `code` 1.2 MB, `outbuf` 500 KB, `use_scratch` 200 KB, token arrays (`kind`/`begin`/`span`/`value`/`col`/`after_point`) 120k entries, `lines` 20k, `labels`/`fixes` 60k, `strs` 10k, `g`/`f`/`v` 1.2k, `p` 4k, `def` 400, diagnostics 64.
