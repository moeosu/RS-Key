[CmdletBinding()]
param(
    [switch]$Upgrade
)
$ErrorActionPreference = "Stop"
$kitRoot = Split-Path -Parent $PSScriptRoot
$hostTools = Join-Path $kitRoot "host-tools"
$venv = Join-Path $kitRoot ".rsk-venv"
if (-not (Get-Command py.exe -ErrorAction SilentlyContinue)) {
    throw "Python Launcher (py.exe) is required. Install Python 3.10 or newer from python.org and enable the launcher."
}
if (-not (Test-Path (Join-Path $hostTools "pyproject.toml"))) {
    throw "Bundled host-tools source is missing: $hostTools"
}
if (-not (Test-Path $venv)) {
    & py.exe -3 -m venv $venv
    if ($LASTEXITCODE -ne 0) { throw "Could not create the RS-Key CLI virtual environment." }
}
$python = Join-Path $venv "Scripts\python.exe"
& $python -m pip install --upgrade pip
if ($LASTEXITCODE -ne 0) { throw "Could not upgrade pip." }
$installArgs = @("-m", "pip", "install")
if ($Upgrade) { $installArgs += "--upgrade" }
$installArgs += $hostTools
& $python @installArgs
if ($LASTEXITCODE -ne 0) { throw "Could not install RS-Key host CLI dependencies." }
$cmd = @'
@echo off
set "PATH=%~dp0;%~dp0.rsk-venv\Scripts;%PATH%"
"%~dp0.rsk-venv\Scripts\rsk.exe" %*
'@
Set-Content -LiteralPath (Join-Path $kitRoot "rsk.cmd") -Value $cmd -Encoding ASCII
& (Join-Path $kitRoot "rsk.cmd") --help
if ($LASTEXITCODE -ne 0) { throw "Installed rsk CLI failed its help smoke test." }
Write-Host "RS-Key host CLI installed. Use .\rsk.cmd from this kit directory."
Write-Warning "USB provisioning still requires the RP2350 to be in BOOTSEL mode and a compatible Windows USB driver. This installer does not write OTP or change device security state."
