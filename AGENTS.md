---
summary: Guardrails for developing, styling, verifying, and shipping the Sutra programming language.
---

# Sutra Workspace Rules

1. **Plain, Natural Desktop Aesthetic (UI & Site):** Default to **plain white** (`#ffffff` / `#f3f3f3`, `#111111` ink) with a **plain matte black** toggle (`#0c0c0c` / `#151515`, `#e6e6e6` ink). Sharp 0–2px borders, 1px neutral hairlines, calm classic syntax colors. No dark-navy/slate tones, gradients, glowing dots, soft shadows, or heavy rounded web pills.
2. **Pure Self-Hosted Core (Zero Runtime Deps):** Keep the compiler (`src/sutra.sutra`), Studio server (`studio/sutra_studio.sutra`), and standard library (`stdlib/*.sutra`) pure Sutra compiled directly to static Linux x86-64 ELF64 (zero Python/Node/C/libc runtime dependency). Keep `needs_library == 0` inside `src/sutra.sutra` (no decimal literals or unquoted `ask`, `decimal`, `decimals`, `whole`, `round`, `root`). Avoid reserved words as variable names, and prefer explicit `mov`/`add` over complex SIB `lea` encodings (`r8`, `r12`, `r13`, `r14`).
3. **Honest Capabilities & No Fake Artifacts:** Never publish fake `.exe`/`.dmg`/`.apk` files, never claim an unmounted MCP server (e.g., Stitch) or disconnected cloud provider ran, and keep emitted-only targets (`arm64`, `cuda`, `wgsl`, `verilog`) explicitly separated from natively executed x86-64 features.
4. **Always Check Existing Repos First:** Before creating a GitHub repo or pushing, inspect `gh repo list ksraj20009` to avoid duplicate or misplaced repos.
5. **Mandatory Verification Before Completion:** Run `./sutractl self-host` (`sutra == sutra2 == sutra3`), `bash tests/run_tests.sh`, and (when changing UI or packaging) verify `studio/ui/index.html` in a headless/live browser with `0` console errors plus clean tarball extraction with `sha256sum -c`.
