#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out=build/rtos
mkdir -p "$out/kernel"
. scripts/lib.sh
archive="$out/kernel.tgz"
sha=e148d3a442ac7652c998e0a932c4cc2a3c6abff66a3a0a96a7678c0cd092d41c
if [ ! -f "$archive" ]; then
  download_verified https://codeload.github.com/FreeRTOS/FreeRTOS-Kernel/tar.gz/refs/tags/V11.2.0 \
    "$sha" "$archive"
fi
python3 - "$archive" "$sha" <<'PY'
import hashlib,sys
if hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest()!=sys.argv[2]:
    sys.exit("FreeRTOS archive checksum mismatch")
PY
kernel=$out/kernel
tar xzf "$archive" -C "$kernel" --strip-components=1
port=$kernel/portable/GCC/RISC-V
prefix=${RISCV_PREFIX:-riscv-none-elf-}
"${prefix}gcc" -march=rv32i_zicsr_zifencei -mabi=ilp32 -Os -msmall-data-limit=0 -mno-relax \
  -ffunction-sections -fdata-sections -Ifw/lib -Ifw/rtos -I"$kernel/include" -I"$port" \
  -I"$port/chip_specific_extensions/RISCV_MTIME_CLINT_no_extensions" \
  -nostartfiles -Tfw/lib/soc.ld -Wl,--gc-sections,--no-warn-rwx-segments \
  -Wl,--defsym=trap_entry=freertos_risc_v_trap_handler fw/lib/start.S fw/rtos/demo.c \
  "$kernel"/{tasks,queue,list}.c "$kernel/portable/MemMang/heap_4.c" \
  "$port"/{port.c,portASM.S} -o "$out/demo.elf"
"${prefix}objcopy" -O binary "$out/demo.elf" "$out/demo.bin"
python3 scripts/bin2hex.py "$out/demo.bin" "$out/demo.hex" --offset 0x2000
