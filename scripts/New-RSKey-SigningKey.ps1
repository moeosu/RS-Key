[CmdletBinding()]
param([string]$KeyDirectory = (Join-Path $HOME ".rs-key-secrets\rp2350-one"))
$ErrorActionPreference = "Stop"
$openssl = Get-Command openssl -ErrorAction Stop
$opensslPath = $openssl.Source
if ([string]::IsNullOrWhiteSpace($opensslPath)) { $opensslPath = $openssl.Name }
New-Item -ItemType Directory -Force -Path $KeyDirectory | Out-Null
$privateKey = Join-Path $KeyDirectory "secure_boot_key.pem"
$publicKey = Join-Path $KeyDirectory "secure_boot_pub.pem"
if ((Test-Path -LiteralPath $privateKey) -or (Test-Path -LiteralPath $publicKey)) {
    throw "A key file already exists in '$KeyDirectory'. Choose a new directory or back up and remove the existing files deliberately."
}
Write-Host "Generating a secp256k1 Secure Boot key..."
& $opensslPath ecparam -name secp256k1 -genkey -noout -out $privateKey
if ($LASTEXITCODE -ne 0) { throw "OpenSSL failed to generate the private key." }
& $opensslPath ec -in $privateKey -pubout -out $publicKey
if ($LASTEXITCODE -ne 0) {
    Remove-Item -LiteralPath $privateKey -Force -ErrorAction SilentlyContinue
    throw "OpenSSL failed to derive the public key."
}
Write-Host ""
Write-Host "Key pair created:"
Write-Host "  Private key: $privateKey"
Write-Host "  Public key:  $publicKey"
Write-Warning "The private PEM is unencrypted because the pinned picotool signing flow requires it. Keep it on this PC, store it on BitLocker-protected storage, and make an offline backup. Never commit or upload it."
