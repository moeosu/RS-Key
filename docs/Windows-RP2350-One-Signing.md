# Windows signing kit — Waveshare RP2350-One

This kit is built by GitHub Actions for the **Waveshare RP2350-One (RP2350, 4 MiB flash)**. The cloud build produces unsigned firmware and a matching `rsk-wipe` ELF. Windows receives a locally runnable, ECDSA-patched `picotool.exe`.

## 1. Get the kit

The workflow runs automatically when this branch is updated:

- Repository: https://github.com/moeosu/RS-Key
- Open **Actions** and select **RP2350-One Windows signing kit**.
- Open the run for branch `setup/windows-rp2350-one-signing`.
- Download the artifact **RS-Key RP2350-One Windows signing kit** and extract the ZIP.

The package contains `firmware.elf`, `firmware.uf2`, `rsk-wipe.elf`, `picotool.exe`, and two PowerShell scripts. The packaged `picotool.exe` is built without USB device commands; it supports offline sealing, hashing, conversion and image inspection, not flashing.

## 2. Generate the signing key on Windows 10

Install OpenSSL 3 for Windows and make sure `openssl.exe` is on `PATH`. Open PowerShell in the extracted kit directory and run:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\New-RSKey-SigningKey.ps1
```

The script creates `%USERPROFILE%\.rs-key-secrets\rp2350-one\secure_boot_key.pem` and `secure_boot_pub.pem`.

The private PEM is intentionally generated locally. The current picotool signing path expects an unencrypted PEM, so protect it with BitLocker, limit access to your Windows account, and keep an offline backup. **Never put the private key in the repository, GitHub Actions secrets, workflow artifacts, or a cloud drive.**

## 3. Sign locally

From the extracted kit directory:

```powershell
.\scripts\Sign-RSKey-RP2350-One.ps1 -PrivateKey "$HOME\.rs-key-secrets\rp2350-one\secure_boot_key.pem"
```

The default command signs the combined firmware ELF and matching `rsk-wipe` ELF with image version 1.0 and omits rollback metadata. It writes signed ELF/UF2 files and `otp_secureboot.json` into `signed\`, inspects both UF2 files, and writes SHA-256 checksums.

Use `-Major`, `-Minor`, and, only when following the device's anti-rollback plan, `-Rollback` to set explicit metadata. Do not guess a rollback value.

## 4. Important device-state notes

- Secure Boot is currently **not enabled** on your board. Signing files does not enable it and does not write OTP fuses.
- Do not run provisioning or fuse-writing commands until you have read [Production setup](https://github.com/moeosu/RS-Key/blob/main/docs/production.md) in full, backed up the signing key, and verified recovery images.
- Keep the unsigned originals too.
- `rsk-wipe-signed.uf2` is a flash-erasing utility. Do not load it unless you deliberately intend to erase the device.
- The workflow never receives your private key and does not sign in the cloud. Signing happens only on your Windows PC.

For board wiring and the 4 MiB layout, see [Hardware](https://github.com/moeosu/RS-Key/blob/main/docs/hardware.md).