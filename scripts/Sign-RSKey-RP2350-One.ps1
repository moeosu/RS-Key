[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$PrivateKey,
    [string]$InputDirectory = "",
    [string]$OutputDirectory = "",
    [ValidateRange(0, 255)][int]$Major = 1,
    [ValidateRange(0, 255)][int]$Minor = 0,
    # Leave at -1 to omit rollback metadata. Set it only when following
    # the device's documented anti-rollback provisioning plan.
    [int]$Rollback = -1
)
$ErrorActionPreference = "Stop"
$kitRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($InputDirectory)) { $InputDirectory = $kitRoot }
if ([string]::IsNullOrWhiteSpace($OutputDirectory)) { $OutputDirectory = Join-Path $kitRoot "signed" }
$firmwareElf = Join-Path $InputDirectory "firmware.elf"
$wipeElf = Join-Path $InputDirectory "rsk-wipe.elf"
$keyPath = (Resolve-Path -LiteralPath $PrivateKey).Path
foreach ($required in @($firmwareElf, $wipeElf)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Required input not found: $required" }
}
$picotoolPath = Join-Path $kitRoot "picotool.exe"
if (-not (Test-Path -LiteralPath $picotoolPath -PathType Leaf)) {
    $picotool = Get-Command picotool.exe -ErrorAction Stop
    $picotoolPath = $picotool.Source
}
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
function Invoke-CheckedNative {
    param([Parameter(Mandatory = $true)][string]$Executable, [Parameter(Mandatory = $true)][string[]]$Arguments)
    & $Executable @Arguments
    if ($LASTEXITCODE -ne 0) { throw ("Command failed with exit code {0}: {1}" -f $LASTEXITCODE, $Executable) }
}
$firmwareSignedElf = Join-Path $OutputDirectory "firmware-signed.elf"
$firmwareSignedUf2 = Join-Path $OutputDirectory "firmware-signed.uf2"
$wipeSignedElf = Join-Path $OutputDirectory "rsk-wipe-signed.elf"
$wipeSignedUf2 = Join-Path $OutputDirectory "rsk-wipe-signed.uf2"
$otpJson = Join-Path $OutputDirectory "otp_secureboot.json"
$versionArgs = @("--major", "$Major", "--minor", "$Minor")
$rollbackArgs = @()
if ($Rollback -ge 0) { $rollbackArgs = @("--rollback", "$Rollback") }
Write-Host "Signing combined TrustZone firmware ELF..."
$firmwareArgs = @("seal", "--sign", "--hash", $firmwareElf, "-t", "elf", $firmwareSignedElf, "-t", "elf", $keyPath, $otpJson) + $versionArgs + $rollbackArgs
Invoke-CheckedNative -Executable $picotoolPath -Arguments $firmwareArgs
Write-Host "Converting signed firmware ELF to UF2..."
Invoke-CheckedNative -Executable $picotoolPath -Arguments @("uf2", "convert", $firmwareSignedElf, "-t", "elf", $firmwareSignedUf2)
Write-Host "Signing rsk-wipe ELF..."
$wipeArgs = @("seal", "--sign", "--hash", $wipeElf, "-t", "elf", $wipeSignedElf, "-t", "elf", $keyPath) + $versionArgs + $rollbackArgs
Invoke-CheckedNative -Executable $picotoolPath -Arguments $wipeArgs
Write-Host "Converting signed rsk-wipe ELF to UF2..."
Invoke-CheckedNative -Executable $picotoolPath -Arguments @("uf2", "convert", $wipeSignedElf, "-t", "elf", $wipeSignedUf2)
Write-Host "Inspecting signed firmware UF2..."
Invoke-CheckedNative -Executable $picotoolPath -Arguments @("info", "-a", $firmwareSignedUf2)
Write-Host "Inspecting signed rsk-wipe UF2..."
Invoke-CheckedNative -Executable $picotoolPath -Arguments @("info", "-a", $wipeSignedUf2)
$hashFile = Join-Path $OutputDirectory "SHA256SUMS"
Get-ChildItem -LiteralPath $OutputDirectory -File |
    Where-Object { $_.Name -ne "SHA256SUMS" } |
    Get-FileHash -Algorithm SHA256 |
    ForEach-Object { "{0}  {1}" -f $_.Hash.ToLowerInvariant(), (Split-Path -Leaf $_.Path) } |
    Set-Content -LiteralPath $hashFile -Encoding ASCII
Write-Host "Signed files are in: $OutputDirectory"
Write-Warning "This script only creates files. It does not flash the board, write OTP, or enable Secure Boot. Do not flash rsk-wipe unless you intentionally want to erase the device."
