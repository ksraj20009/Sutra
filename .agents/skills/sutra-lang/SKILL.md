---
name: sutra-lang
description: Write, live-check, compile, run, test, and self-host programs in the Sutra programming language using ./sutra and ./sutractl.
---

# Using Sutra in This Workspace

1. **Check before running (multi-error JSON diagnostics):**
   `./sutra --check-json <file.sutra>` (or `./sutractl check --json <file.sutra>`, which auto-loads companion `<file>.defs.sutra` and remaps line numbers).
2. **Compile & run natively:**
   `./sutractl run <file.sutra> [args...]` (or `./sutra < file.sutra > out && chmod +x out && ./out`).
   Never pass `<file.sutra>` as a positional arg to `./sutra` when compiling — `./sutra` reads source from **stdin** and writes ELF64/target bytes to **stdout**!
3. **Self-host compiler after editing `src/sutra.sutra`:**
   ```bash
   mkdir -p build
   ./sutra < src/sutra.sutra > build/s1 && chmod +x build/s1
   build/s1 < src/sutra.sutra > build/s2 && chmod +x build/s2
   build/s2 < src/sutra.sutra > build/s3 && chmod +x build/s3
   cmp build/s2 build/s3 && cp build/s3 sutra
   ./sutractl self-host
   ```
4. **Key Sutra syntax & pitfalls:**
   - Declare required capabilities (`allow file`, `allow folder`, `allow env`, `allow os`, `allow net`, `allow port`, `allow db`, `allow ai`, `allow hw`, `allow quantum`, `allow ffi`); specific `deny` overrides `allow`.
   - Use `is more than` / `is less than` / `is at least` / `is at most` / `is` / `is not`. Bracket mixed `plus`/`times` and `and`/`or`.
   - Avoid `stop` for loop breaks (it exits the program; use `leave` or a boolean loop flag).
   - Decimal literals allow at most 8–9 digits after `.`.
   - `serve parallel` requires a compile-time constant port (`define PORT as 7420`).
   - Run full regression suite: `bash tests/run_tests.sh`.
