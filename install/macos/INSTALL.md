# Installing Sutra v8.0.0 on macOS

> **Status note:** Native macOS Mach-O binaries (x86-64 or Apple Silicon) are **not built yet**. Sutra v8.0.0 currently targets Linux x86-64 ELF64 natively.

## Option 1: Docker / Colima / OrbStack (Full Native Linux Compiler)

1. Install a container runtime with `linux/amd64` support:
   - **Colima:** `brew install colima docker && colima start`
   - **OrbStack:** <https://orbstack.dev/>
   - **Docker Desktop:** <https://www.docker.com/products/docker-desktop/>
2. From an extracted Sutra release folder (or cloned repo), run:
   ```bash
   chmod +x install/macos/install_macos.sh
   ./install/macos/install_macos.sh ./sutractl run examples/01_core_v4.sutra
   ```
   Or start an interactive shell and download the latest release inside Ubuntu 24.04:
   ```bash
   docker run --rm -it --platform linux/amd64 -p 7420:7420 -v "$PWD:/work" -w /work ubuntu:24.04 bash -lc \
     'apt-get update && apt-get install -y curl ca-certificates && curl -fsSL https://raw.githubusercontent.com/ksraj20009/sutra-lang/main/install/linux/install.sh | bash -s -- --download && exec bash'
   ```

## Option 2: Offline Browser Studio (No Container Needed)

- Download `sutra-studio-offline.html` from <https://github.com/ksraj20009/sutra-lang/releases/latest> (or open `studio/ui/index.html`).
- Works directly in Safari, Chrome, or Firefox with zero install for editing, `.defs.sutra` side-files, offline checks, and HTML/WASM preview.
