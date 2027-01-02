#!/usr/bin/env bash
set -euo pipefail

REPO="${SUTRA_REPO:-ksraj20009/sutra-lang}"
IMAGE="${SUTRA_DOCKER_IMAGE:-ubuntu:24.04}"
WORKDIR="$(pwd)"
ARCH="$(uname -m)"

cat << 'MSG'
Sutra v10.0.0 macOS Helper (Container Runner)
Note: Native macOS Mach-O binaries (Intel or Apple Silicon) are NOT built yet.
Options:
  1. Run the native Linux x86-64 compiler via OrbStack, Colima, or Docker (--platform linux/amd64).
  2. Install Sutra Studio as an offline PWA: open https://ksraj20009.github.io/sutra-lang/
     in Safari -> File -> Add to Dock (or download sutra-studio-offline.html).
MSG
echo

RUNTIME=""
if command -v orb >/dev/null 2>&1 && command -v docker >/dev/null 2>&1; then
    RUNTIME="OrbStack"
elif command -v colima >/dev/null 2>&1 && command -v docker >/dev/null 2>&1; then
    RUNTIME="Colima"
elif command -v docker >/dev/null 2>&1; then
    RUNTIME="Docker"
fi

if [ -z "$RUNTIME" ]; then
    echo "No container runtime (OrbStack, Colima, or Docker) was found." >&2
    echo "Install one of:" >&2
    echo "  - OrbStack (recommended on Apple Silicon): brew install orbstack" >&2
    echo "  - Colima:         brew install colima docker && colima start --arch x86_64" >&2
    echo "  - Docker Desktop: https://www.docker.com/products/docker-desktop/" >&2
    echo "Or open https://ksraj20009.github.io/sutra-lang/ in Safari -> File -> Add to Dock." >&2
    exit 1
fi

echo "Detected container runtime: ${RUNTIME} (host arch: ${ARCH})"
if ! docker info >/dev/null 2>&1; then
    if [ "$RUNTIME" = "OrbStack" ]; then
        echo "OrbStack daemon is not running. Start it with:  open -a OrbStack" >&2
    elif [ "$RUNTIME" = "Colima" ]; then
        echo "Colima is not running. Start it with:  colima start --arch x86_64" >&2
    else
        echo "Docker daemon is not running. Start Docker Desktop first." >&2
    fi
    exit 1
fi

if [ "$#" -eq 0 ]; then
    set -- ./sutractl help
fi

if [ -f "$WORKDIR/sutra" ] && [ -f "$WORKDIR/sutractl" ]; then
    echo "Running local Sutra v10.0.0 checkout via ${RUNTIME} (${IMAGE}, --platform linux/amd64)..."
    exec docker run --rm -it --platform linux/amd64 -v "$WORKDIR:/work" -w /work "$IMAGE" "$@"
else
    echo "No local Sutra checkout in ${WORKDIR}."
    echo "To run Sutra v10.0.0 interactively in a linux/amd64 container:"
    echo "  docker run --rm -it --platform linux/amd64 -p 7420:7420 -v \"\$PWD:/work\" -w /work ${IMAGE} bash -lc \\"
    echo "    'apt-get update && apt-get install -y curl ca-certificates && curl -fsSL https://raw.githubusercontent.com/${REPO}/main/install/linux/install.sh | bash -s -- --download && exec bash'"
fi
