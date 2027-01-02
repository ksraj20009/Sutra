# Installing Sutra v10.0.0 on macOS

> **Status note:** Sutra v10.0.0 **emits** standalone Mach-O 64-bit binaries (`target macos_arm64` and `target macos_x64`, with `macos_arm64` ad-hoc signed and CI-executed on `macos-latest`). The full self-hosted compiler executable itself runs on Linux x86-64 (via OrbStack/Colima/Docker on macOS) or in the browser (`sutra.wasm`).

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
