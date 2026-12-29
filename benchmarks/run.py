"""CoreMark workload characterization, measured in RTL cycles."""

import csv
import hashlib
import os
import re
import subprocess
import sys
from pathlib import Path

long_run = "--long" in sys.argv
bypass = "--bypass" in sys.argv
out = Path("build/bypass" if bypass else "build/long" if long_run else "build/bench")
out.mkdir(parents=True, exist_ok=True)
src = Path("benchmarks/coremark")
cc = os.getenv("RISCV_PREFIX", "riscv-none-elf-")
n = 600 if long_run else int(os.getenv("ITERATIONS", "2"))
if n < 1:
    raise ValueError("positive ITERATIONS required")
for line in (src / "coremark.md5").read_text().splitlines():
    digest, name = line.split()
    if hashlib.md5((src / name).read_bytes()).hexdigest() != digest:
        raise ValueError(name)
jobs = []
with (out / "runs.csv").open("w", newline="") as f:
    writer = csv.writer(f)
    writer.writerow(
        "isa seed iterations mode sha256 cycles instructions fetches i_hits "
        "ram_loads d_hits branches correct cpi ipc final_crc".split()
    )
    for isa in ["rv32i"] if long_run else ["rv32i", "rv32im"]:
        for seed in [0, 0x3415]:
            base = out / f"{isa}-{seed}"
            flags = (
                f"-march={isa}_zicsr_zifencei -mabi=ilp32 -O2 -ffreestanding "
                "-fno-builtin -msmall-data-limit=0 -mno-relax"
            )
            subprocess.run(
                [
                    cc + "gcc",
                    *flags.split(),
                    "-nostdlib",
                    "-Wl,--no-warn-rwx-segments",
                    "-Tbenchmarks/link.ld",
                    "-Ibenchmarks",
                    "-Ibenchmarks/coremark",
                    f'-DFLAGS_STR="{flags}"',
                    f"-DITERATIONS={n}",
                    f"-DSEED={seed}",
                    "benchmarks/start.S",
                    "benchmarks/port.c",
                    *sorted(src.glob("*.c")),
                    "-lgcc",
                    "-o",
                    base,
                ],
                check=True,
            )
            subprocess.run(
                [cc + "objcopy", "-O", "binary", base, base.with_suffix(".bin")], check=True
            )
            subprocess.run(
                [
                    sys.executable,
                    "scripts/bin2hex.py",
                    base.with_suffix(".bin"),
                    base.with_suffix(".hex"),
                ],
                check=True,
            )
            sha = hashlib.sha256(base.read_bytes()).hexdigest()
            modes = (
                ["ref", "pipe"]
                if long_run
                else (
                    ["ref", "plain", "ic", "cache", "pipe"] if isa == "rv32i" else ["plain", "pipe"]
                )
            )
            if bypass:
                modes = ["pipe-relaxed"]
            for mode in modes:
                job = subprocess.Popen(
                    [f"build/{mode}/core/sim", f"+image={base}.hex", "+id=bench"],
                    stdout=subprocess.PIPE,
                    text=True,
                )
                jobs.append((job, mode, isa, base, seed, sha))
    checksums = {}
    for job, mode, isa, base, seed, sha in jobs:
        log = job.communicate(timeout=1800)[0]
        if job.returncode or (long_run and "Correct operation validated" not in log):
            raise ValueError(log)
        first = checksums.get(seed)
        (out / f"{base.name}-{mode}.txt").write_text(log)
        crc = re.findall(r"crc(?:list|matrix|state|final)\s*:\s*0x([0-9a-f]+)", log)
        want = ["e714", "1fd7", "8e3a"] if not seed else ["e3c1", "0747", "8d84"]
        if (
            len(crc) != 4
            or crc[:3] != want
            or "verdict=PASS" not in log
            or (first and first != crc)
        ):
            raise ValueError(log)
        checksums[seed] = crc
        perf = list(map(int, re.search(r"PERF ([0-9 ]+)", log)[1].split()))
        c, i = perf[:2]
        writer.writerow([isa, seed, n, mode, sha, *perf, round(c / i, 5), round(i / c, 5), crc[-1]])
        f.flush()
        print(isa, seed, mode, c, i, crc, flush=True)
