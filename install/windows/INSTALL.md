# Installing Sutra v10.0.0 on Windows

> **Status note:** Sutra v10.0.0 **emits** standalone Windows x86-64 PE32+ `.exe` binaries (`target win64`, CI-executed on `windows-latest`) from Linux/WSL2. The full self-hosted compiler executable itself runs on Linux x86-64 (via WSL2 on Windows) or in the browser (`sutra.wasm`).

You have two real, working options on Windows today:

## Option 1: WSL2 (Full Native Compiler, REPL, Watch, and Studio Server)

1. If you do not have WSL2 yet, run in an elevated PowerShell window and reboot if prompted:
   ```powershell
   wsl --install -d Ubuntu
   ```
2. Run the helper script from this folder:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install\windows\sutra-windows.ps1
   ```
   Or manually inside Ubuntu WSL2:
   ```bash
   curl -fsSL https://raw.githubusercontent.com/ksraj20009/sutra-lang/main/install/linux/install.sh | bash -s -- --download
   ```
3. Run Sutra inside WSL2:
   ```bash
   ~/.local/bin/sutra --version
   ~/.local/bin/sutractl studio
   ```
   Then open `http://127.0.0.1:7420` in your Windows browser.

## Option 2: Offline Browser Studio (No Install, No WSL2)

- Download `sutra-studio-offline.html` from <https://github.com/ksraj20009/sutra-lang/releases/latest> (or use `studio/ui/index.html` from an extracted release archive).
- Double-click `sutra-studio.bat` or open the `.html` file directly in Edge, Chrome, or Firefox.
- You get the offline editor, `.defs.sutra` split pane, local diagnostic hints, and built-in HTML/WASM preview without installing WSL2. Native ELF execution requires WSL2.
