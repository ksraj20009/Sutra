@echo off
setlocal
rem Sutra Studio Offline Browser Launcher for Windows
rem Note: Native Windows .exe (PE32+) is not built yet.
rem For native compilation on Windows, use install\windows\sutra-windows.ps1 (WSL2).

set "SCRIPT_DIR=%~dp0"
if exist "%SCRIPT_DIR%sutra-studio-offline.html" (
    start "" "%SCRIPT_DIR%sutra-studio-offline.html"
    exit /b 0
)
if exist "%SCRIPT_DIR%..\..\sutra-studio-offline.html" (
    start "" "%SCRIPT_DIR%..\..\sutra-studio-offline.html"
    exit /b 0
)
if exist "%SCRIPT_DIR%..\..\studio\ui\index.html" (
    start "" "%SCRIPT_DIR%..\..\studio\ui\index.html"
    exit /b 0
)

echo Sutra Studio offline HTML file was not found next to this script.
echo Download sutra-studio-offline.html from https://github.com/ksraj20009/sutra-lang/releases/latest
pause
exit /b 1
