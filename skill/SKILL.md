---
name: a33-rom-modder
description: Firmware-level Offline Custom OS modding workflow for the generic 7-inch Allwinner A33 tablet (AL-AX3-751S_V1.5, astar_y3-eng 5.1.1, U1.img) using Windows Antigravity IDE + WSL Ubuntu. Uses fast ADB root mini-patches with snapshot rollback for live testing, then builds one clean PhoenixSuit IMAGEWTY FINAL image from untouched source/U1.img.
---

# Allwinner A33 Tablet (`AL-AX3-751S_V1.5`) — Offline Custom OS Modding Skill

## 1. Live-Verified Hardware & System Profile (Ground Truth — Never Guess)
- **Motherboard / PCB:** ALONG `AL-AX3-751S_V1.5.` (`2015.05.04`)
- **Processor (SoC):** Allwinner A33 (`sun8i`, Quad-Core Cortex-A7, 32-bit `armeabi-v7a`, ARM Mali-400 MP2 GPU, integrated audio codec)
- **RAM:** **512 MB DDR3L** — single SK hynix `H5TC4G63CFR-PBA` (usable ~400–420 MB; `/dev/block/zram0` is **SUPPORTED** in kernel)
- **Storage:** **8 GB Raw NAND Flash** — SanDisk `SDTNRGAMA-008G` (TSOP-48; NOT eMMC)
- **Display:** **1024×600** physical resolution, **120 dpi**
- **PMIC:** X-Powers `AXP223`
- **Wi-Fi IC:** Espressif `ESP8089` (2.4 GHz 802.11 b/g/n ONLY; NO Bluetooth, NO 5 GHz, NO GPS, NO cellular)
- **Touch IC:** Silead `GSL1680` (`gslX680.ko`)
- **Sensors:** mCube `MC3236` 3-axis Accelerometer (`mc32x0.ko`) only
- **Base Firmware:** `source/U1.img` — `astar_y3-eng 5.1.1 LMY47V 20160628 test-keys` (`Allwinner/astar_y3/astar-y3:5.1.1/LMY47V/20160628:eng/test-keys`)
- **ADB Root Status:** **Native `adb root` WORKS (`uid=0(root)`, `context=u:r:su:s0`)**
- **Exact Partition Map (`/dev/block/by-name/`):**
  - `bootloader` -> `/dev/block/nanda` (127.7 MB, mounted at `/bootloader`)
  - `env` -> `/dev/block/nandb`
  - `boot` -> `/dev/block/nandc`
  - `system` -> `/dev/block/nandd` (2.0 GB total, ~468.5 MB used)
  - `misc` -> `/dev/block/nande`
  - `recovery` -> `/dev/block/nandf`
  - `cache` -> `/dev/block/nandg` (252.0 MB)
  - `metadata` -> `/dev/block/nandh`
  - `private` -> `/dev/block/nandi`
  - `alog` -> `/dev/block/nandj`
  - `UDISK` (`/data`) -> `/dev/block/nandk` (4.5 GB)

## 2. Target Use-Case & Offline Custom OS Goals
The tablet is being built as an **ultra-lean offline multi-purpose tablet** for:
1. **Classic 32-bit Android Games:** Dr. Driving, Hill Climb Racing, Subway Surfers (old v1.x), Candy Crush (old build), Shadow Fight 2 (old build).
2. **Old Fighting Games:** PS1 (`ePSXe` — Tekken 3, Bloody Roar 2) and Arcade (`MAME4droid` — KOF, Street Fighter, Cadillacs & Dinosaurs).
3. **Kindle-Style E-Book & PDF Reading:** `KOReader` / `ReadEra` (1024×600).
4. **PC 2nd Display & PC Hardware Monitoring:** `Spacedesk` (over USB cable via ADB reverse / USB tethering, or Wi-Fi) + lightweight live PC stats dashboard.
5. **Custom OS Feel:** Custom 1024×600 `bootlogo.bmp`, custom `bootanimation.zip`, and ultra-light Antigravity-built Custom OS Launcher APK replacing stock `Home`.

### Firmware-Level Disables (Mandatory for Offline Profile)
- **Camera:** FULL OFF (`config.disable_cameraservice=true`, remove camera apps/services, block camera sensor modules from loading in `init.sun8i.rc`).
- **GPS / Location:** FULL OFF (`config.disable_location=true`, remove location services).
- **Bluetooth / NFC / Telephony / SIM:** FULL OFF (`config.disable_bluetooth=true`, `config.disable_telephony=true`, `ro.radio.noril=yes`).
- **Wi-Fi (`ESP8089`):** Keep driver intact (`esp8089.ko`, `esp_prealloc.ko`, `esp_init_data.bin`), but set **default OFF** and disable aggressive background scanning (`wifi.supplicant_scan_interval=300`) so it uses zero RAM/battery when offline.
- **Google / China Bloat:** Strip completely down to the proven bootable minimal app baseline below.

### Proven Bootable Minimal App Baseline (Live-Verified on This Device)
Keep ONLY these core apps (plus our Custom OS Launcher replacing `Home` when ready):
- **`/system/app/`:** `CertInstaller`, `DocumentsUI`, `DownloadProviderUi`, `KeyChain`, `LatinIME`, `PackageInstaller`, `WebViewGoogle`
- **`/system/priv-app/`:** `DefaultContainerService`, `DownloadProvider`, `ExternalStorageProvider`, `Home` (or custom launcher), `InputDevices`, `MediaProvider`, `Settings`, `SettingsProvider`, `Shell`, `SystemUI`

## 3. Workspace Layout & Non-Negotiable Safety Rules
- `source/U1.img`: Untouched original firmware. **NEVER modify or overwrite.**
- `extracted_readonly/`: Clean unpacked reference copy of `U1.img`. **NEVER modify.**
- `work/`: Active working copy for firmware edits.
- `snapshots/`: Automatic rollback backups saved BEFORE every ADB mini-patch or major `work/` edit.
- `builds/`:
  - Fast live test patches: `builds/A33-patch-v<N>/` (`apply.sh` + `rollback.sh` + changed files only)
  - Final flashable image: `builds/A33-CustomOS-FINAL.img` (built ONCE from untouched `source/U1.img` after all patches are verified)
  - `builds/changelog.md`: Full log of every change, removed file, prop, and build.
- `tools/`: `imgRePacker` and helper scripts.

### Strict Safety Constraints
1. **NEVER delete or corrupt hardware-critical files or active `lsmod` modules:**
   - `sys_config.fex`, `sys_partition.fex`, `script.bin`, `u-boot.fex`, `boot0_nand.fex`, kernel `zImage`
   - Active verified modules in `/system/vendor/modules/`: `gslX680.ko`, `mc32x0.ko`, `esp_prealloc.ko`, `esp8089.ko`, `esp_init_data.bin`, `init_data.conf`, `sw-device.ko`, `sunxi-keyboard.ko`, `sunxi_schw.ko`, `mali.ko`, `lcd.ko`, `disp.ko`, `nand.ko`, plus USB networking modules (`usbnet.ko`, `cdc_ether.ko`, `cdc_eem.ko`).
2. **Kenzo-Style Fast Iteration Rule:**
   - Use `adb root && adb remount` with versioned **ADB Mini-Patches (`builds/A33-patch-v<N>/`)** for rapid live testing (`build.prop`, ZRAM script, debloat, custom launcher, `bootanimation.zip`) — ALWAYS auto-backing up original files into `snapshots/v<N>/` first.
   - Only build the full PhoenixSuit `builds/A33-CustomOS-FINAL.img` once patches are live-verified on the tablet.
3. **Partition Size Guard:** Never exceed the `system` partition limit in `sys_partition.fex` (~2.0 GB).
4. **Unix LF Line Endings Only:** All `.prop`, `.rc`, `.sh`, `.fex`, `.xml` files MUST use Unix `LF` (`\n`), NEVER Windows `CRLF` (`\r\n`).
5. **Linux Permissions:** APKs & `build.prop` = `0644 root:root`; directories & binaries/scripts = `0755 root:root`.
6. **Clean Ext4 Repack:** Always `sudo umount` cleanly and run `e2fsck -f` on `system.raw.img` before `img2simg`.

## 4. WSL Ubuntu Toolchain & 512 MB Tuning Targets
- **WSL Packages:** `android-sdk-libsparse-utils` (`simg2img`, `img2simg`), `abootimg`, `sunxi-tools`, `dosfstools`, `mtools`, `xxd`, `p7zip-full`, `unzip`, `e2fsprogs`.
- **`build.prop` Baseline Targets:**
  - Keep `ro.config.low_ram=true`, `dalvik.vm.heapgrowthlimit=64m`, `dalvik.vm.heapsize=128m` (good for classic games).
  - Add `config.disable_cameraservice=true`, `config.disable_location=true`, `config.disable_bluetooth=true`, `config.disable_telephony=true`, `ro.radio.noril=yes`, `config.disable_atlas=true`, `wifi.supplicant_scan_interval=300`.
- **ZRAM Target:** Enable **192 MB – 256 MB** on `/dev/block/zram0` (with `vm.swappiness=60`–`80`) in `boot.fex` (`init.sun8i.rc`) and test live via ADB first.
- **Custom Boot Logo:** 1024×600 24-bit BMP in `boot-resource.fex` (`bootlogo.bmp`).

## Golden Custom Kernel Recipe (Verified Boot — V3)
- **Source:** `allwinner-zh/linux-3.4-sunxi` at `~/a33-kernel-build/linux-3.4`
- **Toolchain:** Official Android 5.1.1 `arm-eabi-4.8` (`lollipop-mr1-release`, `x86_64`) at `~/a33-kernel-build/arm-eabi-4.8`
- **Base Config:** `work/kernel/stock.config` (`CONFIG_LOCALVERSION=""`, `# CONFIG_LOCALVERSION_AUTO is not set`, `touch .scmversion`), exact `vermagic`: `3.4.39 SMP preempt mod_unload modversions ARMv7 p2v8 `
- **Minimal Patches:**
  - Host-side `yylloc` fix: `extern YYLTYPE yylloc;` in `scripts/dtc/dtc-lexer.l` and `scripts/dtc/dtc-lexer.lex.c_shipped`
  - 4-symbol targeted CRC soft-allow (`pr_warn` + `return 1`) in `kernel/module.c` (`check_version()`): `wake_up_process`, `kobject_uevent_env`, `__alloc_pages_nodemask`, `contig_page_data`
  - Remove `inline` on `__get_dma_pgprot` (`arch/arm/mm/dma-mapping.c`, `drivers/gpu/ion/ion_cma_heap.c`) and define missing `standby_level_e standby_level = STANDBY_INITIAL; EXPORT_SYMBOL(standby_level);` (`kernel/power/earlysuspend.c`)
- **Tweaks:** `CONFIG_DEFAULT_IOSCHED="noop"`, `CONFIG_IOSCHED_NOOP=y`, `CONFIG_IOSCHED_DEADLINE=y`, `CONFIG_IKCONFIG_PROC=y`, `# CONFIG_BINFMT_AOUT is not set`, **256 MB LZO ZRAM** (`zramsize=268435456` in `fstab.sun8i`), `vm.swappiness=80` (in `init.sun8i.rc`), USB gamepad drivers disabled (`CONFIG_INPUT_JOYSTICK=n`, `CONFIG_INPUT_JOYDEV=n`, `CONFIG_JOYSTICK_XPAD=n`), untouched stock **`1.58 MB` `nand.ko`**
- **Packing & Flashing Safety Gates:**
  - Always pack **uncompressed `arch/arm/boot/Image`** (NOT compressed `zImage`!)
  - Run `tools/check_ko_crc.py` audit before packing
  - Verify `/dev/block/nandc` read-back **SHA-256 match** BEFORE rebooting
  - **NEVER** touch `nandf` (recovery), `source/`, or `extracted_readonly/`
- **Verified V3 Artifact:** `builds/boot_custom_v3.fex` (`14,141,440` bytes / `13.49 MB`, SHA-256: `9cc7c02be9a550d147cd62d616a06aa3004a3dd8ffee4eb53d1f20f5851b86b6`, booted cleanly in **42s**, all 8 hardware modules live: `gslX680`, `mc32x0`, `sw_device`, `sunxi_schw`, `mali`, `lcd`, `disp`, `nand`, `[noop]`, `/proc/config.gz`, `256 MB` ZRAM)
- **Known Dead Ends (Do Not Retry):**
  - GCC 9.5.0 compiled `Image` → bootloops (both v1 & v2)
  - `BPI-R16-Android6` → Android 6 ABI (`module_layout` mismatch + Mali `API_VERSION=900` vs stock `800`)
  - `realthunder/a33_linux` → only 54–83% stock `.ko` CRC match
  - 32-bit `i686` toolchains on WSL 1 (cannot execute)
  - No LZ4 ZRAM / `HID_GENERIC` on Linux 3.4

## Permanent Custom OS / `FINAL.img` Requirements (V5 Verified)
- **`/system/build.prop`:** Always include `ro.sw.embeded.telephony=true` (exact Allwinner spelling `"embeded"` — fixes `About Tablet` / `DeviceInfoSettings.onCreate:140` double-remove `NullPointerException` on `baseband_version`).
- **`/system/bin/sayeye`:** Always delete `/system/bin/sayeye` (Allwinner scene daemon repeatedly overwrites `roomage` back to `1200000` on mode changes and screen off/on).
- **Boot Ramdisk (`/sbin/a33_roomage.sh`):** Always auto-provision on `sys.boot_completed=1` so every fresh flash / factory reset has a working Home button with no Setup Wizard:
  - `settings put global device_provisioned 1`
  - `settings put secure user_setup_complete 1`
