# Sutra v5 Unified Kāraka-IR (K-IR)

Every Sutra program passes through the 5-stage pipeline inside `src/sutra.sutra`:

1. **Padaccheda (Split)** — Tokenizes plain-English source into exact words, numbers, decimals, text, and marks; loads multi-file `use "..."` imports with cycle protection.
2. **Anvaya (Understand)** — Parses declarations, expressions, and domain blocks into a unified **Kāraka Frame** table (`kir_*`).
3. **Śodhana (Verify)** — Checks types, definite assignment, trait compliance, real-time determinism rules, and capability security.
4. **Anuvāda (Translate)** — Emits the chosen target from the same compiler pipeline:
   - Default (`target elf`): standalone static Linux x86-64 ELF64 binary.
   - `target ir`: human-readable Kāraka-IR trace.
   - `target verilog`: Verilog-2001 RTL (`module`, `input`/`output`, `wire`, `always @(posedge clk)`).
   - `target qasm`: OpenQASM 3.0 circuit (`qubit[]`, `bit[]`, `h`, `x`, `y`, `z`, `s`, `t`, `cx`, `cz`, `swap`, `measure`).
   - `target html`: self-contained reactive HTML/CSS/JS app.
   - `target sql`: standard SQL DDL/DML (`CREATE TABLE`, `INSERT INTO`, `DELETE FROM`, `SELECT ... WHERE ...`).
   - `target wasm`: spec-compliant WebAssembly binary (`.wasm`) with `i64` arithmetic, comparisons, `if`/`otherwise`, and recursion.
   - `target arm64`: standalone static Linux AArch64 ELF64 (`EM_AARCH64=183`, `svc #0` syscalls `64`/`93`).
   - `target cuda`: CUDA C++ GPU kernels (`sutra_relu`, `sutra_sigmoid`, `sutra_matmul`) + K-IR `AI_OP` annotations.
   - `target wgsl`: WebGPU WGSL compute shaders (`sutra_relu`, `sutra_sigmoid`).
5. **Prayoga (Execute)** — Runs natively on Linux x86-64 with zero external runtime dependencies (direct OS syscalls, `sys_mmap` dynamic heap, SSE2 floats/tensors/quantum simulation with projective collapse, `clock_nanosleep` real-time loops, persistent `.sdb` tables, concurrent forking HTTP sockets, raw TCP `fetch`, and System V AMD64 `.bin`/ELF64 `.so` FFI).

## Kāraka Frame Schema

| Slot | Sanskrit Role | Meaning |
| --- | --- | --- |
| `kir_dhatu` | *Dhātu* | Action opcode (`CAP_ALLOW`, `BIND`, `DB_TABLE`, `DB_QUERY`, `AI_OP`, `HW_MODULE`, `RT_LOOP`, `Q_GATE`, `Q_MEAS`, `FFI_CALL`, etc.) |
| `kir_kartr` | *Kartṛ* | Subject / actor / declared name token |
| `kir_karman` | *Karman* | Primary object / target token |
| `kir_karana` | *Karaṇa* | Instrument / **capability** (`cap:screen`, `cap:input`, `cap:file`, `cap:program`, `cap:port`, `cap:db`, `cap:net`, `cap:ai`, `cap:hw`, `cap:quantum`, `cap:ffi`, `cap:heap`) |
| `kir_samp` | *Sampradāna* | Destination / operation subtype / numeric parameter |
| `kir_apad` | *Apādāna* | Source / count / secondary numeric parameter |
| `kir_adhi` | *Adhikaraṇa* | Locus / mode / gate kind / table index |

## Capability Precedence (*Utsarga–Apavāda*)

General grants (`allow file "x"`, `allow port 8080`, `allow program "p"`, `allow db "d"`, `allow net`, `allow ffi "lib.so"`) are always overridden by specific denials (`deny file "x"`, `deny port 8080`, `deny program "p"`, `deny db "d"`). Any privileged operation without its matching `allow` fails statically at compile time with `BLOCKED:`.

Inside `realtime every N ms for M cycles:`, non-deterministic operations (`while`, `run`, `ask`, `write`, `save`, `load`, `serve`, `fetch`, `insert`, `ffi`, `call_addr`, `map_exec`) are statically rejected with `BLOCKED: non-deterministic operation forbidden inside realtime loop`.
