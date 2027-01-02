#!/usr/bin/env bash
set -euo pipefail

REPO="${SUTRA_REPO:-ksraj20009/sutra-lang}"
INSTALL_DIR="${SUTRA_HOME:-$HOME/.local/share/sutra}"
BIN_DIR="${SUTRA_BIN_DIR:-$HOME/.local/bin}"
RELEASE_TAG="${SUTRA_VERSION:-latest}"
LOCAL_SRC=""
FORCE_DOWNLOAD=0

usage() {
    cat << 'USAGE'
Sutra v10.0.0 Installer (Linux x86-64 & Chromebook Crostini)
Usage:
  ./install/linux/install.sh [options]

Options:
  --from-local <dir>   Install from a local extracted Sutra directory
  --release <tag>      Download a specific release tag (default: latest)
  --download           Download from GitHub Releases even inside a repo checkout
  --prefix <dir>       Install files under <dir> (default: $HOME/.local/share/sutra)
  --bin-dir <dir>      Place symlinks in <dir> (default: $HOME/.local/bin)
  -h, --help           Show this help message
USAGE
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --from-local)
            shift
            [ "$#" -gt 0 ] || { echo "Error: --from-local requires a directory" >&2; exit 1; }
            LOCAL_SRC="$1"
            shift
            ;;
        --release)
            shift
            [ "$#" -gt 0 ] || { echo "Error: --release requires a tag" >&2; exit 1; }
            RELEASE_TAG="$1"
            shift
            ;;
        --download)
            FORCE_DOWNLOAD=1
            shift
            ;;
        --prefix)
            shift
            [ "$#" -gt 0 ] || { echo "Error: --prefix requires a directory" >&2; exit 1; }
            INSTALL_DIR="$1"
            shift
            ;;
        --bin-dir)
            shift
            [ "$#" -gt 0 ] || { echo "Error: --bin-dir requires a directory" >&2; exit 1; }
            BIN_DIR="$1"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Error: Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

OS_NAME="$(uname -s)"
ARCH_NAME="$(uname -m)"
if [ "$OS_NAME" != "Linux" ] || [ "$ARCH_NAME" != "x86_64" ]; then
    echo "Error: Native Sutra v10.0.0 binaries are built for Linux x86_64 (detected: ${OS_NAME} ${ARCH_NAME})." >&2
    echo "Alternatives:" >&2
    echo "  - Windows: use install/windows/sutra-windows.ps1 (WSL2) or sutra-studio-offline.html" >&2
    echo "  - macOS:   use install/macos/install_macos.sh (Docker/Colima/OrbStack) or sutra-studio-offline.html" >&2
    echo "  - Phone/ARM64: open sutra-studio-offline.html in any browser (see install/android-termux/INSTALL.md)" >&2
    exit 1
fi

SUTRA_TMP_DIR=""
cleanup_tmp() {
    if [ -n "${SUTRA_TMP_DIR:-}" ]; then
        rm -rf "$SUTRA_TMP_DIR"
        SUTRA_TMP_DIR=""
    fi
}
trap cleanup_tmp EXIT INT TERM

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
AUTO_LOCAL=""
if [ "$FORCE_DOWNLOAD" -eq 0 ] && [ -z "$LOCAL_SRC" ]; then
    CAND_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
    if [ -f "$CAND_ROOT/sutra" ] && [ -f "$CAND_ROOT/sutractl" ]; then
        AUTO_LOCAL="$CAND_ROOT"
    fi
fi

SRC_DIR=""
if [ -n "$LOCAL_SRC" ]; then
    SRC_DIR="$LOCAL_SRC"
elif [ -n "$AUTO_LOCAL" ]; then
    SRC_DIR="$AUTO_LOCAL"
else
    command -v curl >/dev/null 2>&1 || { echo "Error: curl is required to download Sutra releases." >&2; exit 1; }
    command -v tar >/dev/null 2>&1 || { echo "Error: tar is required to extract Sutra releases." >&2; exit 1; }
    SUTRA_TMP_DIR="$(mktemp -d)"

    if [ "$RELEASE_TAG" = "latest" ]; then
        API_URL="https://api.github.com/repos/${REPO}/releases/latest"
        echo "Checking latest release from https://github.com/${REPO}/releases/latest ..."
        TAR_URL="$(curl -fsSL "$API_URL" | grep -oE '"browser_download_url": *"[^"]*linux-x86_64\.tar\.gz"' | head -n 1 | cut -d'"' -f4 || true)"
        SUM_URL="$(curl -fsSL "$API_URL" | grep -oE '"browser_download_url": *"[^"]*SHA256SUMS\.txt"' | head -n 1 | cut -d'"' -f4 || true)"
    else
        TAR_URL="https://github.com/${REPO}/releases/download/${RELEASE_TAG}/sutra-${RELEASE_TAG}-linux-x86_64.tar.gz"
        SUM_URL="https://github.com/${REPO}/releases/download/${RELEASE_TAG}/SHA256SUMS.txt"
    fi

    [ -n "$TAR_URL" ] || { echo "Error: Could not find a Linux x86_64 release tarball for ${REPO} (${RELEASE_TAG})." >&2; exit 1; }
    TAR_NAME="$(basename "$TAR_URL")"
    echo "Downloading ${TAR_NAME} ..."
    curl -fsSL "$TAR_URL" -o "$SUTRA_TMP_DIR/$TAR_NAME"

    if [ -n "$SUM_URL" ] && command -v sha256sum >/dev/null 2>&1; then
        if curl -fsSL "$SUM_URL" -o "$SUTRA_TMP_DIR/SHA256SUMS.txt" 2>/dev/null; then
            EXPECTED="$(awk -v f="$TAR_NAME" '$2 == f || $2 == ("./" f) {print $1}' "$SUTRA_TMP_DIR/SHA256SUMS.txt" | head -n 1)"
            if [ -n "$EXPECTED" ]; then
                ACTUAL="$(sha256sum "$SUTRA_TMP_DIR/$TAR_NAME" | awk '{print $1}')"
                if [ "$EXPECTED" != "$ACTUAL" ]; then
                    echo "Error: SHA-256 mismatch for ${TAR_NAME}!" >&2
                    exit 1
                fi
                echo "Verified SHA-256 checksum for ${TAR_NAME}."
            fi
        fi
    fi

    tar -C "$SUTRA_TMP_DIR" -xzf "$SUTRA_TMP_DIR/$TAR_NAME"
    SRC_DIR="$(find "$SUTRA_TMP_DIR" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
fi

[ -n "$SRC_DIR" ] && [ -f "$SRC_DIR/sutra" ] && [ -f "$SRC_DIR/sutractl" ] || {
    echo "Error: Invalid Sutra source directory: ${SRC_DIR}" >&2
    exit 1
}

echo "Installing Sutra v7 to ${INSTALL_DIR} ..."
rm -rf "$INSTALL_DIR"
mkdir -p "$INSTALL_DIR" "$BIN_DIR"

cp "$SRC_DIR/sutra" "$SRC_DIR/sutractl" "$INSTALL_DIR/"
[ -f "$SRC_DIR/README.md" ] && cp "$SRC_DIR/README.md" "$INSTALL_DIR/"
[ -f "$SRC_DIR/LICENSE" ] && cp "$SRC_DIR/LICENSE" "$INSTALL_DIR/"

for d in studio stdlib examples apps experimental docs install assets; do
    if [ -d "$SRC_DIR/$d" ]; then
        cp -R "$SRC_DIR/$d" "$INSTALL_DIR/"
    fi
done

find "$INSTALL_DIR" \( -name '__pycache__' -o -name '*.pyc' \) -exec rm -rf {} + 2>/dev/null || true
chmod +x "$INSTALL_DIR/sutra" "$INSTALL_DIR/sutractl"
[ -f "$INSTALL_DIR/studio/sutra-studio" ] && chmod +x "$INSTALL_DIR/studio/sutra-studio"
[ -f "$INSTALL_DIR/studio/desktop_launcher.py" ] && chmod +x "$INSTALL_DIR/studio/desktop_launcher.py"

ln -sf "$INSTALL_DIR/sutra" "$BIN_DIR/sutra"
ln -sf "$INSTALL_DIR/sutractl" "$BIN_DIR/sutractl"

echo "Installed:"
echo "  sutra    -> $BIN_DIR/sutra"
echo "  sutractl -> $BIN_DIR/sutractl"
echo "  files    -> $INSTALL_DIR"
echo
if [ -x "$BIN_DIR/sutra" ]; then
    "$BIN_DIR/sutra" --version || true
fi
case ":${PATH}:" in
    *":${BIN_DIR}:"*) ;;
    *)
        echo
        echo "Note: ${BIN_DIR} is not currently in your PATH. Add this to your shell profile:"
        echo "  export PATH=\"${BIN_DIR}:\$PATH\""
        ;;
esac
