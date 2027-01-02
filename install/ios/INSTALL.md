# Using Sutra v10.0.0 on iOS (iPhone & iPad)

> **Honest status note:** There is **no native iOS App Store `.ipa` binary** and **no on-device native ARM64 compiler** yet. Sutra runs natively on Linux x86-64 ELF64 (and emits experimental AArch64 ELF64 binaries for Linux). On iPhone and iPad, **Sutra Studio** runs as an installable **offline Progressive Web App (PWA)** backed by WebAssembly in Safari.

## Install Sutra Studio as an Offline Home-Screen App

1. Open **Safari** on your iPhone or iPad and visit:
   <https://ksraj20009.github.io/sutra-lang/>
2. Tap the **Share** button (square with upward arrow).
3. Scroll down and tap **Add to Home Screen**.
4. Confirm the name **Sutra** and tap **Add**.
5. Launch **Sutra** from your Home Screen. It opens standalone without browser chrome and caches itself via its Service Worker for offline coding.

## What Works Offline on iOS

- Full plain white/black **Sutra Studio** editor with touch-friendly bottom navigation (**Files/Libs**, **Code**, **Console**, **Preview**).
- Quick-insert syntax bar above the keyboard (`allow `, `to `, `when `, `show `, `set `, `give back `, `:`, 4-space indent).
- Automatic `localStorage` draft saving so switching apps never loses your code.
- Offline syntax checks, companion `.defs.sutra` editing, all 16 bundled library references, HTML preview, and the real Sutra-compiled **WebAssembly (`target wasm`)** playground (`fib`, `fact`, `quad_plus_one`).

## Need Native x86-64 Compilation?

Use Sutra on **Linux x86-64**, **Windows (WSL2)**, **macOS (OrbStack/Colima/Docker)**, or a **Chromebook (Linux Crostini)** to compile native binaries and serve the local Studio backend (`http://127.0.0.1:7420`).
