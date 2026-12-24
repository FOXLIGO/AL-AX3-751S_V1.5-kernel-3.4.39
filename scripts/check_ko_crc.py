#!/usr/bin/env python3
"""Read-only ELF __versions CRC checker against compiled Module.symvers."""
import os
import struct
import subprocess
import sys

MOD_DIR = "/mnt/c/Users/Admin/AppData/Local/Temp/a33_mods"
SYMVERS = "/root/a33-kernel-build/linux-3.4/Module.symvers"
MODULES = [
    "nand.ko", "disp.ko", "lcd.ko", "mali.ko",
    "gslX680.ko", "esp8089.ko", "esp_prealloc.ko",
    "mc32x0.ko", "sw-device.ko",
]


def load_symvers(path):
    syms = {}
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        for line in f:
            parts = line.strip().split("\t")
            if len(parts) >= 2:
                syms[parts[1]] = int(parts[0], 16)
    return syms


def dump_versions(ko_path):
    # Dump raw __versions section via objcopy
    tmp = "/tmp/cur_versions.bin"
    if os.path.exists(tmp):
        os.remove(tmp)
    r = subprocess.run(
        ["arm-linux-gnueabi-objcopy", "-O", "binary", "--only-section=__versions", ko_path, tmp],
        capture_output=True, text=True,
    )
    if r.returncode != 0 or not os.path.exists(tmp) or os.path.getsize(tmp) == 0:
        return []
    data = open(tmp, "rb").read()
    os.remove(tmp)
    entries = []
    for off in range(0, len(data) - 63, 64):
        crc = struct.unpack_from("<I", data, off)[0]
        name = data[off + 4:off + 64].split(b"\x00", 1)[0].decode("ascii", "replace")
        if name:
            entries.append((name, crc))
    return entries


def main():
    if not os.path.exists(SYMVERS) or os.path.getsize(SYMVERS) == 0:
        print(f"ERROR: {SYMVERS} missing or empty!")
        sys.exit(1)
    syms = load_symvers(SYMVERS)
    print(f"Loaded {len(syms)} symbols from {SYMVERS}\n")
    print(f"{'Module':16s} {'Total':>6s} {'Match':>6s} {'Mismatch':>8s} {'Missing':>8s}  First 5 Mismatched Symbols")
    print("-" * 105)
    for m in MODULES:
        p = os.path.join(MOD_DIR, m)
        if not os.path.exists(p):
            print(f"{m:16s}  [FILE NOT FOUND]")
            continue
        vers = dump_versions(p)
        matched = 0
        mismatched = []
        missing = []
        for name, crc in vers:
            if name not in syms:
                missing.append(name)
            elif syms[name] == crc:
                matched += 1
            else:
                mismatched.append(f"{name}({crc:#x}!={syms[name]:#x})")
        first5 = ", ".join(mismatched[:5]) if mismatched else "-"
        print(f"{m:16s} {len(vers):6d} {matched:6d} {len(mismatched):8d} {len(missing):8d}  {first5}")


if __name__ == "__main__":
    main()
