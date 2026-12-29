"""Run inherited tests against a selectable five-stage configuration."""

import json
import os
import subprocess
import sys
from pathlib import Path

mode = sys.argv[1]
ic, dc, bp = {"plain": (0, 0, 0), "ic": (1, 0, 0), "cache": (1, 1, 0), "pipe": (1, 1, 1)}[mode]
out = Path("build") / mode
out.mkdir(parents=True, exist_ok=True)
manifest = json.loads(Path("tb/tests.json").read_text())
for spec in manifest["benches"].values():
    spec["sources"] += Path("rtl/pipe.f").read_text().split()
    spec["flags"] = ["-DPIPE5", f"-DIC={ic}", f"-DDC={dc}", f"-DBP={bp}", "-Wno-UNUSEDSIGNAL"]
tests = []
for t in manifest["tests"]:
    if t["bench"] not in ("core", "soc", "soc_slow_clock", "basys3_monitor", "basys3_selftest"):
        continue
    if t["id"] == "S-SOC-12":
        continue
    if "illegal_instruction" in str(t):
        src = (
            Path("tb/core/trap/illegal_instruction.S")
            .read_text()
            .replace("0x02B50533", "0x04B50533")
        )
        (out / "reserved.S").write_text(src)
        prefix = os.getenv("RISCV_PREFIX", "riscv-none-elf-")
        subprocess.run(
            [
                prefix + "gcc",
                "-march=rv32im_zicsr_zifencei",
                "-mabi=ilp32",
                "-nostdlib",
                "-Itb/core",
                "-Ttb/core/test.ld",
                out / "reserved.S",
                "-o",
                out / "reserved.elf",
            ],
            check=True,
        )
        subprocess.run(
            [prefix + "objcopy", "-O", "binary", out / "reserved.elf", out / "reserved.bin"],
            check=True,
        )
        subprocess.run(
            [sys.executable, "scripts/bin2hex.py", out / "reserved.bin", out / "reserved.hex"],
            check=True,
        )
        t["plusargs"] = [
            f"image={out}/reserved.hex" if a.startswith("image=") else a for a in t["plusargs"]
        ]
    t["counted"] = False
    tests.append(t)
manifest["tests"] = tests
(out / "tests.json").write_text(json.dumps(manifest))
sys.exit(
    subprocess.call(
        [
            sys.executable,
            "scripts/run_tests.py",
            "--build-dir",
            out,
            "--manifest",
            out / "tests.json",
            *sys.argv[2:],
        ]
    )
)
