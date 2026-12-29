"""Compare PC, instruction, register writes and data accesses through a sentinel instruction."""

import os
import random
import re
import subprocess
import sys
from pathlib import Path

prefix = os.getenv("RISCV_PREFIX", "riscv-none-elf-")
root = Path("build/diff")
root.mkdir(exist_ok=True, parents=True)


def run(*cmd):
    return subprocess.run(
        cmd, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=40, check=True
    ).stdout


def program(seed, mul):
    r = random.Random(seed)
    lines = [".section .text.start", ".global _start", "_start:", "li x30,0x80008000"]
    ops = "add sub xor sll sra srl sltu slt or and".split()
    if mul:
        ops += "mul mulh mulhu mulhsu div divu rem remu".split()
    for i in range(1, 30):
        lines.append(f"li x{i},{r.getrandbits(32)}")
    for i in range(32):
        lines.append(f"sw x{i % 30},{4 * i}(x30)")
    for step in range(600):
        if step % 30 == 0:
            # A short backward loop exercises BHT hysteresis and aliasing.
            branch = r.choice(["beq", "bne", "blt", "bge", "bltu", "bgeu"])
            lines += [
                "li x31,4",
                "1: addi x31,x31,-1",
                "bnez x31,1b",
                f"{branch} x{r.randrange(30)},x{r.randrange(30)},2f",
                "sb x31,17(x30)",
                "2: jal x29,3f",
                "sw x30,0(x30)",
                "3:",
            ]
        d, a, b = [r.randrange(30) for _ in range(3)]
        if r.randrange(3):
            lines.append(f"{r.choice(ops)} x{d},x{a},x{b}")
        else:
            op = r.choice(["lb", "lbu", "lh", "lhu", "lw", "sb", "sh", "sw"])
            width = {"b": 1, "h": 2, "w": 4}[op[1]]
            lines.append(f"{op} x{d},{r.randrange(128 // width) * width}(x30)")
    for i in range(32):
        lines.append(f"lw x1,{4 * i}(x30)")
    lines += ["li x31,0x345", "li s0,0xf0000000", "sw zero,4(s0)", "li t0,1", "sw t0,0(s0)", "j ."]
    return "\n".join(lines) + "\n"


def parse(log, spike):
    pattern = (
        r"^core\s+0:\s+3 0x([\da-f]+) \(0x([\da-f]+)\)(?: x\s*(\d+)\s+0x([\da-f]+))?"
        if spike
        else r"^RET (\w+) (\w+) (\d+) (\w+)"
    )
    pattern += r"(?: mem 0x([\da-f]+)(?: 0x([\da-f]+))?)?()" if spike else r" (\w+) (\w+) (\w+)"
    result = []
    for pc, insn, rd, value, addr, data, word in re.findall(pattern, log, re.M):
        if int(pc, 16) < 0x80000000:
            continue
        op = int(insn, 16)
        memory = None
        if (op & 127) in (3, 35):
            address = int(addr, 16)
            width = 1 << ((op >> 12) & 3)
            lanes = ((1 << width) - 1) << (address & 3)
            if spike:
                memory = (address, lanes, int(data or "0", 16))
            else:
                payload = (int(word, 16) >> (8 * (address & 3))) % (1 << (8 * width))
                memory = (address, int(data, 16), payload if (op & 127) == 35 else 0)
        result.append((int(pc, 16), op, int(rd or 0), int(value or "0", 16), memory))
        if int(insn, 16) == 0x34500F93:
            if len(result) < 900:
                raise ValueError("short trace")
            return result
    raise ValueError("missing sentinel: " + log[-400:])


for mul in [False, True]:
    isa = "rv32im" if mul else "rv32i"
    for seed in [11, 29, 47, 83, 97, 109, 127, 139, 149, 163, 179, 191, 211, 223, 233, 241]:
        path = root / f"{isa}-{seed}"
        path.with_suffix(".S").write_text(program(seed, mul))
        run(
            prefix + "gcc",
            f"-march={isa}",
            "-mabi=ilp32",
            "-nostdlib",
            "-Ttb/core/test.ld",
            path.with_suffix(".S"),
            "-o",
            path,
        )
        run(prefix + "objcopy", "-O", "binary", path, path.with_suffix(".bin"))
        run(
            sys.executable, "scripts/bin2hex.py", path.with_suffix(".bin"), path.with_suffix(".hex")
        )
        expected = parse(
            run(
                "spike",
                "--priv=m",
                f"--isa={isa}_zicsr_zifencei",
                "--instructions=1050",
                "--log-commits",
                path,
            ),
            True,
        )
        modes = ["pipe", "plain"] if mul else ["ref", "pipe", "plain"]
        for mode in ["pipe-relaxed"] if "--bypass" in sys.argv else modes:
            log = run(
                f"build/{mode}/core/sim",
                f"+image={path}.hex",
                "+trace",
                "+waits=5",
                f"+verilator+seed+{seed}",
                "+id=diff",
            )
            actual = parse(log, False)
            if expected != actual:
                for n, (x, y) in enumerate(zip(expected, actual)):
                    if x != y:
                        raise ValueError((path, mode, n, x, y))
                raise ValueError("trace length mismatch")
            print(isa, seed, mode, len(actual), "PASS", flush=True)
