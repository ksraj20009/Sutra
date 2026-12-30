#!/usr/bin/env bash
set -euo pipefail

REPO="${SUTRA_REPO:-ksraj20009/sutra-lang}"
IMAGE="${SUTRA_DOCKER_IMAGE:-ubuntu:24.04}"
WORKDIR="$(pwd)"

cat << 'MSG'
Sutra v6 macOS Helper (Container Runner)
Note: Native macOS Mach-O binaries are NOT built yet.
Options:
  1. Run the native Linux x86-64 compiler inside Docker, Colima, or OrbStack (linux/amd64).
  2. Open sutra-studio-offline.html (or studio/ui/index.html) directly in Safari/Chrome/Firefox.
MSG
echo

if ! command -v docker >/dev/null 2>&1; then
    echo "Docker CLI not found." >&2
    echo "Install one of:" >&2
    echo "  - Colima:         brew install colima docker && colima start --arch x86_64" >&2
    echo "  - OrbStack:       https://orbstack.dev/" >&2
    echo "  - Docker Desktop: https://www.docker.com/products/docker-desktop/" >&2
    echo "Or open sutra-studio-offline.html directly in your browser (zero install)." >&2
    exit 1
fi

if [ "$#" -eq 0 ]; then
    set -- ./sutractl help
fi

if [ -f "$WORKDIR/sutra" ] && [ -f "$WORKDIR/sutractl" ]; then
    echo "Running in local checkout via ${IMAGE} (--platform linux/amd64)..."
    exec docker run --rm -it --platform linux/amd64 -v "$WORKDIR:/work" -w /work "$IMAGE" "$@"
else
    echo "No local Sutra checkout in ${WORKDIR}."
    echo "To run Sutra v6 interactively in a linux/amd64 container:"
    echo "  docker run --rm -it --platform linux/amd64 -p 7420:7420 -v \"\$PWD:/work\" -w /work ${IMAGE} bash -lc \\"
    echo "    'apt-get update && apt-get install -y curl ca-certificates && curl -fsSL https://raw.githubusercontent.com/${REPO}/main/install/linux/install.sh | bash -s -- --download && exec bash'"
fi
