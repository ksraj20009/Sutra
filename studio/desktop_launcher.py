#!/usr/bin/env python3
"""Optional standalone desktop window launcher for Sutra Studio.

Starts ``studio/sutra-studio`` (unless a server is already reachable on the
target port or ``--no-server`` is passed), waits until ``127.0.0.1:<port>``
responds, and opens Sutra Studio in:

1. ``pywebview`` native window (if installed), else
2. Chromium / Google Chrome / Microsoft Edge ``--app=`` standalone window, else
3. Default browser via ``webbrowser.open()`` (plus printing the URL).

Zero required third-party packages — uses only the Python standard library.
"""

from __future__ import annotations

import argparse
import atexit
import os
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import webbrowser
from pathlib import Path
from typing import Optional

DEFAULT_HOST = "127.0.0.1"
DEFAULT_PORT = 7420
DEFAULT_WAIT_TIMEOUT = 15.0

STUDIO_DIR = Path(__file__).resolve().parent
REPO_ROOT = STUDIO_DIR.parent
DEFAULT_BINARY = STUDIO_DIR / "sutra-studio"
DEFAULT_UI_HTML = STUDIO_DIR / "ui" / "index.html"

_server_proc: Optional[subprocess.Popen[bytes]] = None
_browser_proc: Optional[subprocess.Popen[bytes]] = None
_shutting_down = False


def _stop_process(proc: Optional[subprocess.Popen[bytes]], label: str) -> None:
    if proc is None or proc.poll() is not None:
        return
    try:
        proc.terminate()
    except OSError:
        return
    try:
        proc.wait(timeout=3.0)
    except subprocess.TimeoutExpired:
        print(f"[launcher] {label} did not exit after SIGTERM; sending SIGKILL.", file=sys.stderr)
        try:
            proc.kill()
            proc.wait(timeout=2.0)
        except OSError:
            pass


def _cleanup() -> None:
    global _shutting_down
    if _shutting_down:
        return
    _shutting_down = True
    _stop_process(_browser_proc, "desktop browser window")
    _stop_process(_server_proc, "sutra-studio server")


def _handle_signal(signum: int, _frame: object) -> None:
    sig_name = signal.Signals(signum).name if signum in signal.Signals._value2member_map_ else str(signum)
    print(f"\n[launcher] Caught {sig_name}; stopping Sutra Studio…", file=sys.stderr)
    _cleanup()
    raise SystemExit(128 + signum)


def _is_port_open(host: str, port: int, timeout: float = 0.4) -> bool:
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return True
    except OSError:
        return False


def _is_http_ready(url: str, timeout: float = 1.0) -> bool:
    req = urllib.request.Request(url, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return 200 <= resp.status < 500
    except urllib.error.HTTPError as exc:
        # Server responded with HTTP status (e.g., 404/405), so it is alive.
        return 200 <= exc.code < 500
    except (urllib.error.URLError, OSError):
        return False


def _wait_for_server(
    host: str,
    port: int,
    proc: Optional[subprocess.Popen[bytes]],
    timeout: float,
) -> bool:
    url = f"http://{host}:{port}/"
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if proc is not None and proc.poll() is not None:
            print(
                f"[launcher] ERROR: studio/sutra-studio exited early with code {proc.returncode}.",
                file=sys.stderr,
            )
            return False
        if _is_port_open(host, port) and _is_http_ready(url):
            return True
        time.sleep(0.15)
    return False


def _find_app_browser() -> Optional[str]:
    candidates = [
        "chromium",
        "chromium-browser",
        "google-chrome",
        "google-chrome-stable",
        "microsoft-edge",
        "microsoft-edge-stable",
        "msedge",
        "brave-browser",
    ]
    for name in candidates:
        found = shutil.which(name)
        if found:
            return found

    if sys.platform == "darwin":
        mac_paths = [
            "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
            "/Applications/Chromium.app/Contents/MacOS/Chromium",
            "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
            "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser",
        ]
        for path in mac_paths:
            if os.path.isfile(path) and os.access(path, os.X_OK):
                return path
    elif sys.platform == "win32":
        win_roots = [
            os.environ.get("PROGRAMFILES", ""),
            os.environ.get("PROGRAMFILES(X86)", ""),
            os.environ.get("LOCALAPPDATA", ""),
        ]
        rel_paths = [
            r"Google\Chrome\Application\chrome.exe",
            r"Microsoft\Edge\Application\msedge.exe",
            r"Chromium\Application\chrome.exe",
        ]
        for root in win_roots:
            if not root:
                continue
            for rel in rel_paths:
                full = os.path.join(root, rel)
                if os.path.isfile(full):
                    return full
    return None


def _start_server(binary: Path, host: str, port: int, extra_args: list[str]) -> Optional[subprocess.Popen[bytes]]:
    if not binary.is_file():
        print(f"[launcher] WARNING: server binary not found at {binary}", file=sys.stderr)
        print("[launcher] Build or start it with: ./sutractl studio", file=sys.stderr)
        return None
    if not os.access(binary, os.X_OK):
        print(f"[launcher] WARNING: {binary} is not executable (try: chmod +x {binary})", file=sys.stderr)
        return None

    env = os.environ.copy()
    env["SUTRA_STUDIO_HOST"] = host
    env["SUTRA_STUDIO_PORT"] = str(port)

    cmd = [str(binary), *extra_args]
    print(f"[launcher] Starting Sutra Studio backend: {' '.join(cmd)}")
    try:
        return subprocess.Popen(cmd, cwd=str(REPO_ROOT), env=env)
    except OSError as exc:
        print(f"[launcher] ERROR: failed to start {binary}: {exc}", file=sys.stderr)
        return None


def _open_with_pywebview(url: str, title: str, width: int, height: int) -> bool:
    try:
        import webview  # type: ignore[import-not-found]
    except ImportError:
        return False
    print(f"[launcher] Opening native window via pywebview -> {url}")
    webview.create_window(title, url, width=width, height=height, min_size=(960, 640))
    webview.start()
    return True


def _open_with_app_browser(browser_path: str, url: str, width: int, height: int) -> int:
    global _browser_proc
    print(f"[launcher] Opening standalone app window via {browser_path} -> {url}")
    with tempfile.TemporaryDirectory(prefix="sutra-studio-profile-") as profile_dir:
        cmd = [
            browser_path,
            f"--app={url}",
            f"--window-size={width},{height}",
            f"--user-data-dir={profile_dir}",
            "--no-first-run",
            "--no-default-browser-check",
        ]
        _browser_proc = subprocess.Popen(
            cmd,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        return _browser_proc.wait()


def _open_fallback_browser(url: str, keep_alive: bool) -> None:
    print(f"[launcher] Sutra Studio URL: {url}")
    try:
        opened = webbrowser.open(url)
        if not opened:
            print("[launcher] Could not auto-open browser; please open the URL above manually.")
    except Exception as exc:  # noqa: BLE001
        print(f"[launcher] Browser open warning: {exc}")
        print("[launcher] Please open the URL above manually.")

    if keep_alive:
        print("[launcher] Press Ctrl+C to stop the Sutra Studio server.")
        try:
            while _server_proc is None or _server_proc.poll() is None:
                time.sleep(0.5)
        except KeyboardInterrupt:
            pass


def parse_args(argv: Optional[list[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Launch Sutra Studio backend and open a standalone desktop window."
    )
    parser.add_argument("--host", default=DEFAULT_HOST, help=f"Bind host (default: {DEFAULT_HOST})")
    parser.add_argument("--port", type=int, default=DEFAULT_PORT, help=f"Backend port (default: {DEFAULT_PORT})")
    parser.add_argument("--binary", type=Path, default=DEFAULT_BINARY, help="Path to studio/sutra-studio binary")
    parser.add_argument("--timeout", type=float, default=DEFAULT_WAIT_TIMEOUT, help="Startup wait timeout in seconds")
    parser.add_argument("--width", type=int, default=1440, help="Window width (default: 1440)")
    parser.add_argument("--height", type=int, default=900, help="Window height (default: 900)")
    parser.add_argument("--no-server", action="store_true", help="Do not launch studio/sutra-studio; connect to an existing server")
    parser.add_argument("--browser-only", action="store_true", help="Skip pywebview and --app= window; use webbrowser.open()")
    parser.add_argument("--offline-ui", action="store_true", help="If backend binary is missing, open studio/ui/index.html in Offline Demo mode")
    parser.add_argument("--server-arg", action="append", default=[], help="Extra argument passed to studio/sutra-studio (repeatable)")
    return parser.parse_args(argv)


def main(argv: Optional[list[str]] = None) -> int:
    global _server_proc

    args = parse_args(argv)
    if not (1 <= args.port <= 65535):
        print(f"[launcher] ERROR: invalid port {args.port}", file=sys.stderr)
        return 2

    atexit.register(_cleanup)
    signal.signal(signal.SIGINT, _handle_signal)
    if hasattr(signal, "SIGTERM"):
        signal.signal(signal.SIGTERM, _handle_signal)

    url = f"http://{args.host}:{args.port}/"
    started_server = False

    if _is_port_open(args.host, args.port) and _is_http_ready(url):
        print(f"[launcher] Detected existing Sutra Studio server at {url}")
    elif args.no_server:
        print(f"[launcher] ERROR: --no-server set, but nothing is listening at {url}", file=sys.stderr)
        return 1
    else:
        _server_proc = _start_server(args.binary, args.host, args.port, args.server_arg)
        if _server_proc is None:
            if args.offline_ui and DEFAULT_UI_HTML.is_file():
                url = DEFAULT_UI_HTML.resolve().as_uri()
                print(f"[launcher] Falling back to Offline Demo UI: {url}")
            else:
                return 1
        else:
            started_server = True
            print(f"[launcher] Waiting for {url} (up to {args.timeout:.1f}s)…")
            if not _wait_for_server(args.host, args.port, _server_proc, args.timeout):
                print(f"[launcher] ERROR: timed out waiting for Sutra Studio at {url}", file=sys.stderr)
                _cleanup()
                return 1
            print(f"[launcher] Backend ready at {url}")

    try:
        if args.browser_only:
            _open_fallback_browser(url, keep_alive=started_server)
            return 0

        if _open_with_pywebview(url, "Sutra Studio v6", args.width, args.height):
            return 0

        browser = _find_app_browser()
        if browser:
            rc = _open_with_app_browser(browser, url, args.width, args.height)
            return 0 if rc in (0, None) else rc

        _open_fallback_browser(url, keep_alive=started_server)
        return 0
    finally:
        _cleanup()


if __name__ == "__main__":
    raise SystemExit(main())
