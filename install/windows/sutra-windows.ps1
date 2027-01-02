# Sutra v10.0.0 Windows Helper (WSL2)
# Note: Native Windows .exe (PE32+) binaries are NOT built yet.
# This script installs the native Linux x86-64 Sutra v10.0.0 release inside WSL2.

param(
    [string]$Release = "latest",
    [string]$Repo = "ksraj20009/sutra-lang"
)

Write-Host "Sutra v10.0.0 Windows Setup Helper"
Write-Host "Note: Native Windows .exe (PE32+) is not built yet."
Write-Host "Sutra runs natively inside WSL2 (Linux x86-64) or offline in any browser (sutra-studio-offline.html)."
Write-Host ""

$wsl = Get-Command wsl.exe -ErrorAction SilentlyContinue
if (-not $wsl) {
    Write-Host "WSL2 is not installed." -ForegroundColor Yellow
    Write-Host "Install WSL2 with Ubuntu from an elevated PowerShell prompt:"
    Write-Host "  wsl --install -d Ubuntu"
    Write-Host ""
    Write-Host "Or open sutra-studio-offline.html (or studio\ui\index.html) directly in your browser with no install."
    exit 1
}

$distros = & wsl.exe -l -q 2>$null
if (-not $distros) {
    Write-Host "WSL is present, but no Linux distribution is installed yet." -ForegroundColor Yellow
    Write-Host "Run:  wsl --install -d Ubuntu"
    exit 1
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Resolve-Path (Join-Path $scriptDir "..\..") -ErrorAction SilentlyContinue
$localInstaller = if ($repoRoot) { Join-Path $repoRoot "install\linux\install.sh" } else { "" }

if ($localInstaller -and (Test-Path $localInstaller)) {
    $wslRoot = (& wsl.exe wslpath -u "$($repoRoot.Path)").Trim()
    Write-Host "Installing local Sutra checkout from $wslRoot inside WSL2..."
    & wsl.exe bash "$wslRoot/install/linux/install.sh" --from-local "$wslRoot"
} else {
    Write-Host "Downloading and installing Sutra ($Release) from github.com/$Repo inside WSL2..."
    $url = "https://raw.githubusercontent.com/$Repo/main/install/linux/install.sh"
    & wsl.exe bash -lc "curl -fsSL '$url' | SUTRA_REPO='$Repo' SUTRA_VERSION='$Release' bash -s -- --download"
}

if ($LASTEXITCODE -ne 0) {
    Write-Host "WSL2 installation exited with code $LASTEXITCODE." -ForegroundColor Red
    exit $LASTEXITCODE
}

Write-Host ""
Write-Host "Done. Run Sutra inside WSL2 with:"
Write-Host "  wsl sutra --version"
Write-Host "  wsl sutractl studio"
