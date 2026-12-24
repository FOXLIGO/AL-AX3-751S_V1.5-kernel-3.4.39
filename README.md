# AL-AX3-751S_V1.5 — Allwinner A33 (`linux-3.4.39`) Custom Kernel

Reproducible **A-to-Z** kernel build repository for the generic 7-inch Allwinner A33 tablet (**PCB:** `AL-AX3-751S_V1.5`, **Android 5.1.1**, `astar_y3-eng LMY47V 20160628`, 512 MB DDR3L, 8 GB Raw NAND, `1024×600`, `gslX680` / `gsl1680_k70`, `ESP8089`).

> **Live Verified:** Boots cleanly to Android 5.1.1 home screen in **~42 seconds** with all 8 stock hardware modules loaded (`gslX680`, `mc32x0`, `sw_device`, `sunxi_schw`, `mali`, `lcd`, `disp`, `nand`), `[noop]` default I/O scheduler, **256 MB ZRAM**, **`vm.swappiness=80`**, and live **`/proc/config.gz`**.

Pre-built `boot_custom_v3.fex` is available under **Releases (`kernel-v3`)**:
- Size: `14,141,440` bytes (`13.49 MB`)
- SHA-256: `9cc7c02be9a550d147cd62d616a06aa3004a3dd8ffee4eb53d1f20f5851b86b6`

---

## Why This Exact Combo Works (What Failed vs What Succeeded)

| Kernel Tree + Toolchain | Stock `.ko` CRC Match | Result |
|---|---|---|
| **`allwinner-zh/linux-3.4-sunxi` + `arm-eabi-4.8` (`lollipop-mr1-release`)** | **98–100%** | **✅ BOOTED IN 42s (v3)** |
| `allwinner-zh/linux-3.4-sunxi` + GCC 9.5.0 | 98–100% | ❌ Bootloop (v1 & v2 — GCC 9 vs old 3.4 code) |
| `realthunder/a33_linux` + `arm-eabi-4.8` | 54–83% | ❌ 23–64 CRC mismatches per module |
| `BPI-R16-Android6` + GCC 9.5.0 | 58–75% (`module_layout` mismatch) | ❌ Android 6 ABI + Mali `API_VERSION=900` vs stock `800` |

### Critical Discoveries
1. **Stock `boot.fex` stores UNCOMPRESSED `arch/arm/boot/Image` (`~10 MB`)**, NOT compressed `zImage` (`4.6 MB`). Always pass `arch/arm/boot/Image` to `abootimg --create`.
2. **Exact `vermagic`:** `3.4.39 SMP preempt mod_unload modversions ARMv7 p2v8 ` (keep `CONFIG_LOCALVERSION=""`, `# CONFIG_LOCALVERSION_AUTO is not set`, and `touch .scmversion`).
3. **Only 4 stock symbol CRC differences remain** on `allwinner-zh/linux-3.4-sunxi`:
   - `wake_up_process` (stock `nand.ko` — 98/99 matched)
   - `kobject_uevent_env` (stock `disp.ko` — 125/126 matched)
   - `__alloc_pages_nodemask` (stock `mali.ko` — 165/167 matched)
   - `contig_page_data` (stock `mali.ko` — 165/167 matched)
   - `gslX680.ko` (50/50), `mc32x0.ko` (53/53), `sw-device.ko` (36/36), `lcd.ko` (20/20) are **100% matched**.
4. **Targeted soft-allow in `kernel/module.c` (`check_version()`):** Logs `pr_warn` and returns `1` for ONLY those 4 exact symbols while keeping strict `CONFIG_MODVERSIONS=y` enforcement for every other symbol.
5. **WSL 1 Compatibility:** Official Android 5.1.1 `arm-eabi-4.8` (`lollipop-mr1-release`) is `x86_64` host binary, so it runs natively on WSL 1 without needing 32-bit `i386` libs.

---

## Step-by-Step A-to-Z Build Instructions (Ubuntu / WSL)

### 1. Install host dependencies
```bash
sudo apt-get update
sudo apt-get install -y git make bc gcc bison flex lzop ccache abootimg gzip cpio python3
```

### 2. Clone official Android 5.1.1 `arm-eabi-4.8` toolchain (`x86_64`)
```bash
mkdir -p ~/a33-kernel-build
git -c http.version=HTTP/1.1 clone --depth=1 -b lollipop-mr1-release \
  https://android.googlesource.com/platform/prebuilts/gcc/linux-x86/arm/arm-eabi-4.8 \
  ~/a33-kernel-build/arm-eabi-4.8
```

### 3. Clone `linux-3.4-sunxi` (own fork primary, upstream fallback)
```bash
git clone --depth=1 https://github.com/FOXLIGO/linux-3.4-sunxi.git \
  ~/a33-kernel-build/linux-3.4 || \
git clone --depth=1 https://github.com/allwinner-zh/linux-3.4-sunxi.git \
  ~/a33-kernel-build/linux-3.4
cd ~/a33-kernel-build/linux-3.4
```

### 4. Apply the minimal 3.2 KB patch
```bash
git apply /path/to/patches/0001-a33-v3-minimal.patch
```
What `patches/0001-a33-v3-minimal.patch` changes:
- `scripts/dtc/dtc-lexer.l` & `scripts/dtc/dtc-lexer.lex.c_shipped`: `extern YYLTYPE yylloc;` (modern host GCC fix)
- `arch/arm/mm/dma-mapping.c` & `drivers/gpu/ion/ion_cma_heap.c`: remove `inline` from `__get_dma_pgprot`
- `kernel/power/earlysuspend.c`: define missing `standby_level_e standby_level = STANDBY_INITIAL; EXPORT_SYMBOL(standby_level);`
- `kernel/module.c` (`check_version()`): 4-symbol targeted CRC soft-allow

### 5. Configure & compile uncompressed `Image`
```bash
cp /path/to/configs/custom_v3.config .config
touch .scmversion
TC=~/a33-kernel-build/arm-eabi-4.8/bin/arm-eabi-
make -j$(nproc) ARCH=arm CROSS_COMPILE="$TC" HOSTCFLAGS="-fcommon" Image
```
Output: `arch/arm/boot/Image` (`10,061,680` bytes / `9.60 MB`).

*(Or run `scripts/kernel_v3_build.sh` directly — it automates all steps + CRC audit + `abootimg` packing.)*

---

## Flashing & Recovery Safety
1. **Always back up `/dev/block/nandc` first:**
   ```bash
   adb root && adb wait-for-device
   adb shell "dd if=/dev/block/nandc of=/data/local/tmp/nandc_backup.img bs=4096 && sync"
   adb pull /data/local/tmp/nandc_backup.img nandc_live_backup.img
   ```
2. **Flash and verify read-back SHA-256 BEFORE rebooting:**
   ```bash
   adb push boot_custom_v3.fex /data/local/tmp/boot_custom_v3.fex
   adb shell "dd if=/data/local/tmp/boot_custom_v3.fex of=/dev/block/nandc bs=4096 && sync"
   adb shell "dd if=/dev/block/nandc of=/data/local/tmp/verify.img bs=14141440 count=1 && sync"
   adb pull /data/local/tmp/verify.img verify.img
   sha256sum verify.img  # MUST match 9cc7c02be9a550d147cd62d616a06aa3004a3dd8ffee4eb53d1f20f5851b86b6
   adb reboot
   ```
3. **Recovery:** If a boot fails 2–3 times, Allwinner U-Boot automatically enters Recovery mode. Reflash your original firmware (or `A33-CustomOS-DEBUG.img`) via **PhoenixSuit** in FEL mode (`USB\VID_1F3A&PID_EFE8`).

---

## Repo Structure
- `configs/stock.config` — exact extracted stock kernel `.config` from `U1.img` (`IKCFG_ST` @ `0x63b488`)
- `configs/custom_v3.config` — final verified v3 `.config` (`noop`, `IKCONFIG_PROC=y`, `BINFMT_AOUT=n`)
- `patches/0001-a33-v3-minimal.patch` — exact `git diff` applied to `allwinner-zh/linux-3.4-sunxi`
- `scripts/kernel_v3_build.sh` — automated build + CRC audit + `boot_custom_v3.fex` packer
- `scripts/check_ko_crc.py` — ELF `__versions` CRC checker against `Module.symvers`
- `reports/` — complete audit, failed-attempt, and live boot verification logs
