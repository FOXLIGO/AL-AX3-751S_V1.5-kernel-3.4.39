#!/usr/bin/env bash
set -e
# Primary kernel source: own fork (fallback: upstream allwinner-zh)
if [ ! -d ~/a33-kernel-build/linux-3.4/.git ]; then
    mkdir -p ~/a33-kernel-build
    git clone --depth=1 https://github.com/FOXLIGO/linux-3.4-sunxi.git ~/a33-kernel-build/linux-3.4 || \
    git clone --depth=1 https://github.com/allwinner-zh/linux-3.4-sunxi.git ~/a33-kernel-build/linux-3.4
fi
cd ~/a33-kernel-build/linux-3.4
TC="$HOME/a33-kernel-build/arm-eabi-4.8/bin/arm-eabi-"
echo "TOOLCHAIN: $(${TC}gcc --version | head -n 1)"

echo "=== [1/4] Clean reset (remove ALL GCC-9 hacks) ==="
git checkout -- .
rm -f include/linux/compiler-gcc9.h
make ARCH=arm mrproper >/dev/null 2>&1

# Host-side yylloc fix only
[ -f scripts/dtc/dtc-lexer.l ] && sed -i 's/^YYLTYPE yylloc;/extern YYLTYPE yylloc;/' scripts/dtc/dtc-lexer.l
[ -f scripts/dtc/dtc-lexer.lex.c_shipped ] && sed -i 's/^YYLTYPE yylloc;/extern YYLTYPE yylloc;/' scripts/dtc/dtc-lexer.lex.c_shipped
sed -i 's/^inline pgprot_t __get_dma_pgprot/pgprot_t __get_dma_pgprot/' arch/arm/mm/dma-mapping.c drivers/gpu/ion/ion_cma_heap.c

# Missing standby_level symbol in upstream allwinner-zh tree
if ! grep -rq 'standby_level_e standby_level' kernel/power/ arch/arm/mach-sunxi/ 2>/dev/null; then
    sed -i '1i #include <linux/pm.h>\nstandby_level_e standby_level = STANDBY_INITIAL;\nEXPORT_SYMBOL(standby_level);' kernel/power/earlysuspend.c
fi

# 4-symbol targeted soft-allow in kernel/module.c check_version()
python3 - << 'PY'
p = "kernel/module.c"
s = open(p).read()
target = "\t\tgoto bad_version;\n\t}\n\n\tprintk(KERN_WARNING \"%s: no symbol version for %s\\n\","
assert target in s, "Could not find check_version target!"
repl = (
    "\t\t/* A33_4SYM_ALLOW */\n"
    "\t\tif (strcmp(symname, \"wake_up_process\") == 0 ||\n"
    "\t\t    strcmp(symname, \"kobject_uevent_env\") == 0 ||\n"
    "\t\t    strcmp(symname, \"__alloc_pages_nodemask\") == 0 ||\n"
    "\t\t    strcmp(symname, \"contig_page_data\") == 0) {\n"
    "\t\t\tpr_warn(\"%s: allowing known CRC mismatch for %s (0x%lx vs 0x%lx)\\n\",\n"
    "\t\t\t\tmod->name, symname, maybe_relocated(*crc, crc_owner), versions[i].crc);\n"
    "\t\t\treturn 1;\n"
    "\t\t}\n"
    "\t\tgoto bad_version;\n\t}\n\n\tprintk(KERN_WARNING \"%s: no symbol version for %s\\n\","
)
open(p, "w").write(s.replace(target, repl, 1))
print("Applied 4-symbol allow in kernel/module.c")
PY

echo "=== [2/4] Configure stock.config + noop + IKCONFIG_PROC ==="
cp "/mnt/e/tab work/work/kernel/stock.config" .config
sed -i '/^CONFIG_DEFAULT_IOSCHED=/d;/^CONFIG_DEFAULT_CFQ/d;/^# CONFIG_DEFAULT_CFQ/d;/^CONFIG_DEFAULT_NOOP/d;/^# CONFIG_DEFAULT_NOOP/d;/^CONFIG_IOSCHED_NOOP/d;/^CONFIG_IOSCHED_DEADLINE/d;/^CONFIG_IKCONFIG_PROC/d;/^# CONFIG_IKCONFIG_PROC/d' .config
cat << 'EOF' >> .config
CONFIG_IOSCHED_NOOP=y
CONFIG_IOSCHED_DEADLINE=y
CONFIG_DEFAULT_NOOP=y
CONFIG_DEFAULT_IOSCHED="noop"
CONFIG_IKCONFIG_PROC=y
EOF
sed -i 's/^CONFIG_LOCALVERSION=.*/CONFIG_LOCALVERSION=""/' .config
sed -i 's/^CONFIG_LOCALVERSION_AUTO=y/# CONFIG_LOCALVERSION_AUTO is not set/' .config
touch .scmversion
yes "" | make ARCH=arm CROSS_COMPILE="$TC" HOSTCFLAGS="-fcommon" oldconfig >/tmp/v3_oldconfig.log 2>&1 || true
sed -i 's/^CONFIG_BINFMT_AOUT=.*/# CONFIG_BINFMT_AOUT is not set/' .config

echo "=== [3/4] Compile clean uncompressed Image (-j$(nproc)) ==="
set +e
make -j$(nproc) ARCH=arm CROSS_COMPILE="$TC" HOSTCFLAGS="-fcommon" Image >/tmp/v3_image.log 2>&1
IMG_RC=$?
set -e
echo "IMG_RC=$IMG_RC"
if [ "$IMG_RC" -ne 0 ]; then
    grep -nE 'error:|Error:|fatal|undefined reference|multiple definition' /tmp/v3_image.log | head -n 30
    exit 1
fi
echo "IMAGE_BYTES=$(stat -c %s arch/arm/boot/Image)"
echo "VERMAGIC=$(strings vmlinux | grep -m1 '^3\.4\.39 SMP')"
echo "BANNER=$(strings vmlinux | grep -m1 '^Linux version 3\.4\.39')"

echo "=== CRC Audit ==="
python3 /tmp/check_ko_crc.py

echo "=== [4/4] Pack builds/boot_custom_v3.fex (stock nand.ko untouched) ==="
rm -rf /tmp/boot_pack_v3 && mkdir -p /tmp/boot_pack_v3/boot /tmp/boot_pack_v3/ramdisk
cp "/mnt/e/tab work/extracted_readonly/U1.img.dump/boot.fex" /tmp/boot_pack_v3/boot/boot.img
(cd /tmp/boot_pack_v3/boot && abootimg -x boot.img >/dev/null 2>&1)
(cd /tmp/boot_pack_v3/ramdisk && gzip -dc /tmp/boot_pack_v3/boot/initrd.img | cpio -id --preserve-modification-time >/dev/null 2>&1)

echo "Stock nand.ko size: $(stat -c %s /tmp/boot_pack_v3/ramdisk/nand.ko) bytes"
sed -i 's/zramsize=134217728/zramsize=268435456/' /tmp/boot_pack_v3/ramdisk/fstab.sun8i
sed -i 's/write \/proc\/sys\/vm\/swappiness 100/write \/proc\/sys\/vm\/swappiness 80/' /tmp/boot_pack_v3/ramdisk/init.sun8i.rc

(cd /tmp/boot_pack_v3/ramdisk && find . | sort | cpio -o -H newc | gzip -9 > /tmp/boot_pack_v3/boot/initrd_new.img)
BOOT_OUT="/mnt/e/tab work/builds/boot_custom_v3.fex"
abootimg --create "$BOOT_OUT" \
    -f /tmp/boot_pack_v3/boot/bootimg.cfg \
    -k "$PWD/arch/arm/boot/Image" \
    -r /tmp/boot_pack_v3/boot/initrd_new.img

BSIZE=$(stat -c %s "$BOOT_OUT")
echo "BOOT_V3_BYTES=$BSIZE"
test "$BSIZE" -le 16777216 && echo "SIZE_CHECK=PASS (<= 16 MB)" || echo "SIZE_CHECK=FAIL"
sha256sum "$BOOT_OUT"
