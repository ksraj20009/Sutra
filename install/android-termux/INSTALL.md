# Using Sutra v10.0.0 on Android, Phones, Tablets & Chromebooks

> **Status note:** There is **no native Android `.apk`** and **no full native ARM64/Termux compiler build** yet. The Linux x86-64 compiler binary (`sutra`) cannot execute directly on ARM64 Android CPUs. Sutra's `target arm64` emitter is currently experimental / emitted-only (see [`experimental/README.md`](../../experimental/README.md)).

## Option 1: Installable Offline PWA (Recommended Today)

1. Open **Chrome**, **Brave**, or **Edge** on your Android phone, tablet, or Chromebook and visit:
   <https://ksraj20009.github.io/sutra-lang/>
2. Tap **Install Sutra Studio** (or menu **⋮ → Add to Home screen / Install app**).
3. Launch **Sutra** standalone with zero internet connection afterward — full plain white/black editor, bottom navigation (**Files/Libs**, **Code**, **Console**, **Preview**), quick-insert syntax toolbar, `localStorage` autosave, all 16 library references, HTML preview, and WebAssembly playback.
4. Prefer a standalone file? Download `sutra-studio-offline.html` from <https://github.com/ksraj20009/sutra-lang/releases/latest>.

## Option 2: Live Browser WebAssembly Demo

Visit the static download site (GitHub Pages) to run the real 131-byte Sutra-compiled WebAssembly module (`fib`, `fact`, `quad_plus_one`) directly in your mobile browser.

## Option 3: Termux / Chromebook Notes

- **Chromebook (x86-64 Linux Crostini):** You can run the standard Linux x86-64 installer (`install/linux/install.sh`) directly inside the Linux container, OR install the Chrome PWA on ARM Chromebooks.
- **Android Termux (ARM64):** Only the static browser tools and WASM playback run natively on ARM64 today. Sutra v10.0.0 expands `target arm64` ELF64 codegen (`EM_AARCH64=183`) to literal strings, integer variables, `plus`/`minus`/`times`, `if`/`when`/`otherwise`, `while`/`for` loops, `to` actions with `give back`, and signed 64-bit integer printing (`itoa64`), though a full self-hosted Termux compiler build is not shipped yet.
