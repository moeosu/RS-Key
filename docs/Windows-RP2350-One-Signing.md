# RS-Key Windows signing kit — configurable RP2350 builds

This workflow builds a selected RS-Key firmware configuration and packages a Windows `picotool.exe` for local Secure Boot signing. Firmware is compiled in GitHub Actions; the private signing key is generated and kept on the Windows PC.

## 1. Choose the build before starting the Action

Open the repository's **Actions** tab, select **RP2350-One Windows signing kit**, then click **Run workflow**. After this change is merged, GitHub's **Use workflow from** selector defaults to the repository's default branch, `main`; before the merge, choose `rp2350-windows-signing-main-default` or `setup/windows-rp2350-one-signing` to test the updated workflow. The manual form exposes the hardware and firmware build settings before the run starts.

The default selections are:

| Input | Default |
|---|---|
| `BOARD` | `waveshare-one` |
| `VIDPID` | `Yubikey5` |
| Cargo feature checkboxes | all unchecked (empty `FEATURES`) |
| No default features | off |
| Partition table | on (recommended) |

### Cargo feature checkboxes

Every feature has its own checkbox in the **Run workflow** form. Selected checkboxes are combined into the `FEATURES` list; leave them all unchecked for the default build.

| Checkbox | Cargo feature |
|---|---|
| Advertise PQC algorithms | `advertise-pqc` |
| Strong PIN policy | `strong-pin` |
| Token2 PIN+ policy | `pinplus` |
| FIPS-style profile | `fips-profile` |
| Always require user verification | `always-uv` |
| Strict physical presence | `strict-up` |
| Strict configuration writes | `strict-config` |
| CTAP largeBlob extension | `largeblob-ext` |
| Trusted display | `display` |
| Experimental previewSign | `preview-sign` |
| No-touch test mode | `no-touch` |
| FIDO conformance profile | `fido-conformance` |
| Enterprise attestation conformance RP ID | `ea-conformance-rpid` |
| Primitive benchmark commands (test only) | `bench` |
| Key-generation benchmark commands (test only) | `keygen-bench` |
| Core 1 statistics commands (test only) | `core1-stats` |

Some options have interactions: `pinplus` takes precedence over `strong-pin`; `fido-conformance` includes `strict-up`; and `ea-conformance-rpid` also enables the FIDO conformance profile. `display` requires compatible display hardware and `LED_KIND=none`. `no-touch` and the benchmark features are intended for testing, not normal deployment. For details, see [Build options](build.md).

The workflow also accepts all documented board-specific compile-time environment parameters through grouped JSON inputs. Enter a JSON object in the relevant field; omit keys to retain the board or firmware default. Values may be JSON strings, numbers or booleans.

### USB settings JSON

Keys: `USB_VID`, `USB_PID`, `USB_MANUFACTURER`, `USB_PRODUCT`.

Example:

```json
{"USB_VID":"0x1050","USB_PID":"0x0407","USB_PRODUCT":"RS-Key compatible"}
```

Explicit USB values override the selected `VIDPID` preset.

### Firmware and memory JSON

Keys: `FW_VERSION`, `XOSC_DELAY_MULT`, `FLASH_SIZE`, `KVMAIN`.

Example:

```json
{"FW_VERSION":"5.8.0","XOSC_DELAY_MULT":128,"FLASH_SIZE":"4M","KVMAIN":"1408K"}
```

Keep flash geometry consistent with the target board and with any previously provisioned device.

### Board I/O JSON

The combined `board_io_settings_json` field accepts LED, physical-presence and wake settings.

Keys: `LED_KIND`, `LED_PIN`, `LED_ORDER`, `LED_POWER_PIN`, `MAX_LEDS`, `LED_IDLE_MS`, `LED_PROCESSING_MS`, `LED_TOUCH_MS`, `LED_BOOT_MS`, `USR_LED_PIN`, `USR_LED_ACTIVE_HIGH`, `PRESENCE_PIN`, `PRESENCE_ACTIVE_HIGH`, `WAKE_PIN`, `WAKE_ACTIVE_HIGH`.

Timing values use the documented `ON,OFF` millisecond form, for example `"LED_TOUCH_MS":"1000,100"`.

### Display JSON

Keys: `PK_DISPLAY_SPI_FREQ_HZ`, `PK_DISPLAY_CS`, `PK_DISPLAY_DC`, `PK_DISPLAY_RST`, `PK_DISPLAY_BL_PIN`, `PK_DISPLAY_BL_PWM_SLICE`, `PK_DISPLAY_BL_PWM_CHANNEL`, `DISPLAY_TP_CHIP`, `PK_DISPLAY_TP_RST`, `PK_DISPLAY_I2C_FREQ_HZ`, `PK_DISPLAY_INVERT_COLORS`, `PK_DISPLAY_COLOR_ORDER`.

Use the `display` feature as well as a compatible display board. The documented touch-controller values are `cst328` and `cst3530`.

### Test-only OTP JSON

Keys: `FAKE_MKEK`, `FAKE_DEVK`. Each value must be exactly 64 hexadecimal digits.

**Test only:** these substitute values are embedded in the firmware image. Never enter real device secrets or production OTP values here. Leave this field as `{}` for normal builds.

The complete parameter descriptions and valid ranges are in [Build options](build.md). The workflow validates the JSON keys, converts checked features into Cargo's comma-separated `FEATURES` value, and records the selected configuration in `build-config.json` inside the downloaded kit. Test-only OTP substitute values are redacted from that metadata.

When `main` or `setup/windows-rp2350-one-signing` is pushed, the workflow also runs automatically with the same defaults: `BOARD=waveshare-one`, `VIDPID=Yubikey5`, and all feature checkboxes unchecked (empty `FEATURES`).

## 2. Get the kit

After all three jobs succeed, open the run and download the artifact **RS-Key Windows signing kit**. Extract the ZIP. It contains `firmware.elf`, `firmware.uf2`, `rsk-wipe.elf`, `build-config.json`, `picotool.exe`, and the PowerShell scripts.

The kit now packages a Windows `picotool.exe` built with libusb USB support, plus `libusb-1.0.dll`, and the RS-Key host CLI source. The Windows runner verifies that `picotool help load` is available and that the version output does not report a no-USB build. USB access still depends on a compatible WinUSB/libusb driver binding for the RP2350 BOOTSEL interface; the kit does not install or change Windows device drivers.

## 3. Generate the signing key on Windows 10

Install OpenSSL 3 for Windows and make sure `openssl.exe` is on `PATH`. Open PowerShell in the extracted kit directory and run:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\New-RSKey-SigningKey.ps1
```

The script creates `%USERPROFILE%\.rs-key-secrets\rp2350-one\secure_boot_key.pem` and `secure_boot_pub.pem`.

The private PEM is intentionally generated locally. The current picotool signing path expects an unencrypted PEM, so protect it with BitLocker, limit access to your Windows account, and keep an offline backup. **Never put the private key in the repository, GitHub Actions inputs/secrets, workflow artifacts, or a cloud drive.**

## 4. Sign locally

From the extracted kit directory:

```powershell
.\scripts\Sign-RSKey-RP2350-One.ps1 -PrivateKey "$HOME\.rs-key-secrets\rp2350-one\secure_boot_key.pem"
```

The script signs the combined TrustZone ELF produced for the selected board/configuration and the matching `rsk-wipe` ELF with image version 1.0 and omits rollback metadata. It writes signed ELF/UF2 files and `otp_secureboot.json` into `signed\`, inspects both UF2 files, and writes SHA-256 checksums.

Use `-Major`, `-Minor`, and, only when following the device's anti-rollback plan, `-Rollback` to set explicit metadata. Do not guess a rollback value.

## 5. Install the Windows host CLI\n\nThe kit includes the `host-tools` Python package source. Install Python 3.12 with the Python Launcher (`py.exe`), connect to the internet for the Python dependencies, then run:\n\n```powershell\nSet-ExecutionPolicy -Scope Process Bypass\n.\\scripts\\Install-RSKey-HostTools.ps1\n```\n\nThis creates a local `.rsk-venv` in the extracted kit and a `rsk.cmd` launcher. The launcher adds the kit directory to `PATH`, so the bundled USB-enabled `picotool.exe` is found by the CLI. Check the CLI with `.\\rsk.cmd --help`. This installer does not communicate with the board or write OTP.\n\n## 6. Important device-state notes

- Signing files does not enable Secure Boot and does not write OTP fuses.
- Do not run provisioning or fuse-writing commands until you have read [Production setup](production.md) in full, backed up the signing key, and verified recovery images.
- Keep the unsigned originals too.
- `rsk-wipe-signed.uf2` is a flash-erasing utility. Do not load it unless you deliberately intend to erase the device.
- The workflow never receives your private signing key and does not sign in the cloud. Signing happens only on your Windows PC. The bundled `rsk` CLI can invoke USB commands, but irreversible provisioning commands must only be run after completing the production guide's preflight and recovery checks.

For board wiring and supported hardware settings, see [Hardware](hardware.md).
