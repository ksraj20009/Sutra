# Using Sutra v6 on Android, Phones, Tablets & Chromebooks

> **Status note:** There is **no native Android `.apk`** and **no full native ARM64/Termux compiler build** yet. The Linux x86-64 compiler binary (`sutra`) cannot execute directly on ARM64 Android CPUs. Sutra's `target arm64` emitter is currently experimental / emitted-only (see [`experimental/README.md`](../../experimental/README.md)).

## Option 1: Offline Browser Studio (Recommended Today)

1. Download `sutra-studio-offline.html` from <https://github.com/ksraj20009/sutra-lang/releases/latest>.
2. Open the file in Chrome, Firefox, or Brave on your phone, tablet, or Chromebook.
3. No server, account, or internet connection is required afterward. You can write `.sutra` + `.defs.sutra` code, run offline checks, and preview HTML/WASM output.

## Option 2: Live Browser WebAssembly Demo

Visit the static download site (GitHub Pages) to run the real 131-byte Sutra-compiled WebAssembly module (`fib`, `fact`, `quad_plus_one`) directly in your mobile browser.

## Option 3: Termux / Chromebook Notes

- **Chromebook (x86-64 Linux Crostini):** You can run the standard Linux x86-64 installer (`install/linux/install.sh`) directly inside the Linux container.
- **Android Termux (ARM64):** Only the static browser tools and WASM playback run natively on ARM64 today. Native execution of the x86-64 compiler would require user-space emulation (e.g., `box64`/`qemu-x86_64`), which is not bundled or supported by Sutra v6.
