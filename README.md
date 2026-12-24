# FoxyKernel V5.1 (`Linux 3.4.39`) — Allwinner A33 (`AL-AX3-751S_V1.5`)

Custom ultra-lean, ABI-compatible **Linux `3.4.39`** kernel (`FoxyKernel@FOXY-OS`) and **FOXY OS v1.0.1** build kit for the generic 7-inch Allwinner A33 tablet (`AL-AX3-751S_V1.5`, 512 MB DDR3L, 8 GB Raw NAND, `1024×600`, 120 dpi, `gslX680`, `Mali-400 MP2`).

## Companion FOXY OS Repositories
- **FOXY OS Launcher (`v1.0.4`):** https://github.com/FOXLIGO/FOXY-OS-Launcher
- **A33 Thermal Control App (`v1.0.0`):** https://github.com/FOXLIGO/A33-Thermal-Control
- **ROM Repo:** https://github.com/FOXLIGO/AL-AX3-751S_V1.5-A33-CustomOS
- **Kernel Source Fork:** https://github.com/FOXLIGO/linux-3.4-sunxi

## FoxyKernel V5.1 Highlights
- **Banner:** `Linux version 3.4.39 (FoxyKernel@FOXY-OS) (gcc version 4.8 (GCC) ) #6 SMP PREEMPT`
- **Exact `vermagic`:** `3.4.39 SMP preempt mod_unload modversions ARMv7 p2v8 `
- **Compiler:** Official Android 5.1.1 `arm-eabi-4.8` (`-O2 -march=armv7-a -mtune=cortex-a7`)
- **Uncompressed `Image`:** `9,568,000` bytes (`-493,680` bytes vs V3's `10,061,680` B)
- **Strict CRC Gate:** `PASS` (`6,065` symbols, 0 new mismatches across all 7 core stock `.ko` blobs)
- **Live Defaults (verified ~28.5–30.9s boot):**
  - CPU: `1344 MHz` (`roomage=0,0,0,0,1344000,4,0,0`, `0666` `scaling_governor`)
  - GPU (Mali-400): `408 MHz` (`tempctrl=1`, `1100 mV`)
  - RAM (DDR3L): `456 MHz` locked (`scaling_min_freq=scaling_max_freq=456000`)
  - Thermal: writable `trip_point_0_temp=88°C` & `trip_point_1_temp=96°C` (`trip_point_2_temp=110°C` permanently protected `0444`)
  - SELinux: **Permissive** (`selinuxfs.c` + `androidboot.selinux=permissive`)
  - AXP223 Charging: `900 mA` runtime (`chgintmicrocur=900000`, `vholden=1`, `vhold=4400000`)
  - Storage & VM: `[noop]`, `read_ahead_kb=256`, `add_random=0`, `256 MB` ZRAM, `swappiness=80`, LMK `minfree="4096,6144,8192,12288,16384,20480"`
  - First-boot smart defaults & auto-provisioning in [`ramdisk/a33_roomage.sh`](ramdisk/a33_roomage.sh)

## Repository Contents
- `patches/v5.1/01-sunxi-thermal-writable-trips.patch` — Safe `set_trip_temp` (`50..100°C`, `trip >= 2` returns `-EPERM`, mask `0x3`)
- `patches/v5.1/02-selinux-permissive.patch` — Kernel-level SELinux Permissive (`new_value = 0` in `sel_write_enforce`, 0 CRC impact)
- `patches/v5.1/03-sunxi-cpu-budget-roomage.patch` — `sscanf(...) == 8` validation, `0666` `roomage`, `pr_info` logging
- `configs/foxykernel_v5.1.config` — ABI-safe V5.1 kernel config
- `ramdisk/a33_roomage.sh` — Boot-time clocks, charging, LMK, auto-provisioning & first-boot smart defaults
- `skill/SKILL.md` — Full ROM-modding & golden kernel recipe

## FOXY OS v1.0.1 Firmware Summary
- **Image:** `FOXY-OS-FINAL-v1.0.1.img` (NOT committed to Git — local / Release asset)
- Built-in **FOXY Launcher v1.0.4** (sole default HOME)
- Built-in **Thermal Control v1.0** (`com.a33.thermalcontrol`)
- Built-in **FoxyBillingStub** (`com.android.vending` offline Play-Billing stub for Smash Hit / `IabHelper`)
- Platform-signed **`SystemUI_foxy.apk`** removing navbar `[Vol-]` / `[Vol+]` cleanly (`[Back] [Home] [Recents]` centered)
- `/system/bin/sayeye` removed (prevents `1200 MHz` `roomage` resets)
- `ro.sw.embeded.telephony=true` (fixes `About Tablet` `DeviceInfoSettings.onCreate:140` crash)
- Custom Fox `bootlogo.bmp` & `bootanimation.zip`, 10 FOXY wallpapers in `/system/media/wallpapers/`

## Releases & Downloads
- **Final Golden Firmware (`v1.0.1` — Custom ROM Repo):** https://github.com/FOXLIGO/AL-AX3-751S_V1.5-A33-CustomOS/releases/tag/v1.0.1
- **Final Golden Firmware (Mirror on Kernel Repo):** https://github.com/FOXLIGO/AL-AX3-751S_V1.5-kernel-3.4.39/releases/tag/FOXY-OS-v1.0.1
  - Asset: `FOXY-OS-FINAL-v1.0.1.zip` (`244,440,147` B / `233.12 MB`) — SHA-256: `2a266bf216c83bedc085f23e376d6111d576dafe8209b72fd967de2414681e68`
  - Extracted `.img`: `FOXY-OS-FINAL-v1.0.1.img` (`498,368,512` B / `475.28 MB`) — SHA-256: `bf78f88f4ef26e17d0e7a4430807ed83be6ad218a9fdfa4a68bb62e3e6ed79f9`
- **Kernel Only (`v5.1-foxy-kernel`):** https://github.com/FOXLIGO/AL-AX3-751S_V1.5-kernel-3.4.39/releases/tag/v5.1-foxy-kernel
  - Asset: `boot_custom_v5.fex` (`14,141,440` B) — SHA-256: `0a21c3c4a638aceaa51efb4cfb03434721f0796c0a650a4eee248c1e66218dbf`
