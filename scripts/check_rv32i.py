#!/usr/bin/env python3
"""Check that a firmware image contains only instructions this core supports.

The compiler flags alone do not prove this: a precompiled library built for
another instruction set would link without an error and trap at run time.
"""

import argparse
import re
import subprocess
import sys

RV32I = """lui auipc jal jalr beq bne blt bge bltu bgeu lb lh lw lbu lhu sb sh sw addi slti sltiu
xori ori andi slli srli srai add sub sll slt sltu xor srl sra or and fence ecall ebreak""".split()
ZICSR = "csrrw csrrs csrrc csrrwi csrrsi csrrci".split()
SYSTEM = "fence.i mret wfi".split()
SUPPORTED = frozenset(RV32I + ZICSR + SYSTEM)

# objdump line: address, tab, instruction word, tab, mnemonic
INSTRUCTION = re.compile(r"^\s*([0-9a-f]+):\t([0-9a-f]+)\s*\t(\S+)", re.MULTILINE)


def main():
    parser = argparse.ArgumentParser(description="Reject instructions outside the core's ISA.")
    parser.add_argument("elf", nargs="+")
    parser.add_argument("--objdump", default="riscv-none-elf-objdump")
    args = parser.parse_args()

    total, total_bad = 0, 0
    for elf in args.elf:
        listing = subprocess.run(
            [args.objdump, "-d", "-M", "no-aliases,numeric", elf],
            capture_output=True,
            text=True,
            check=True,
        ).stdout
        found = INSTRUCTION.findall(listing)
        if not found:
            print(f"{elf}: no instructions found", file=sys.stderr)
            return 1
        bad = [(address, name) for address, _, name in found if name not in SUPPORTED]
        for address, name in bad[:10]:
            print(f"{elf}: 0x{address}: '{name}' is not supported", file=sys.stderr)
        total += len(found)
        total_bad += len(bad)
    print(f"{len(args.elf)} programs: {total} instructions, {total_bad} unsupported")
    return 1 if total_bad else 0


if __name__ == "__main__":
    sys.exit(main())
