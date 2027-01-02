@echo off
setlocal
rem Sutra Studio v10.0.0 Offline Browser Launcher for Windows
rem Note: Native Windows .exe (PE32+) is not built yet.
rem For native compilation on Windows, use install\windows\sutra-windows.ps1 (WSL2)
rem or install the offline PWA from https://ksraj20009.github.io/sutra-lang/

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
echo Open https://ksraj20009.github.io/sutra-lang/ to install the offline PWA
echo or download sutra-studio-offline.html from https://github.com/ksraj20009/sutra-lang/releases/latest
pause
exit /b 1
