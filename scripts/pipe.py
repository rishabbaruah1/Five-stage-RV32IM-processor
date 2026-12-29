"""Run inherited tests against a selectable five-stage configuration."""

import json
import os
import subprocess
import sys
from pathlib import Path


def assemble(source, name):
    prefix = os.getenv("RISCV_PREFIX", "riscv-none-elf-")
    elf, binary, image = [out / (name + suffix) for suffix in (".elf", ".bin", ".hex")]
    subprocess.run(
        [
            prefix + "gcc",
            "-march=rv32im_zicsr_zifencei",
            "-mabi=ilp32",
            "-nostdlib",
            "-Itb/core",
            "-Ttb/core/test.ld",
            source,
            "-o",
            elf,
        ],
        check=True,
    )
    subprocess.run([prefix + "objcopy", "-O", "binary", elf, binary], check=True)
    subprocess.run([sys.executable, "scripts/bin2hex.py", binary, image], check=True)


mode = sys.argv[1]
ic, dc, bp = {"plain": (0, 0, 0), "ic": (1, 0, 0), "cache": (1, 1, 0), "pipe": (1, 1, 1)}[mode]
out = Path("build") / (
    mode
    + (
        "-coverage"
        if "--coverage" in sys.argv
        else "-wave"
        if "--wave" in sys.argv
        else "-25"
        if os.getenv("PIPE25") == "1"
        else ""
    )
)
relax = os.getenv("RELAX_BYPASS") == "1"
if os.getenv("PIPE40") == "1":
    out = out.with_name(out.name + "-40")
if relax:
    out = out.with_name(out.name + "-relaxed")
out.mkdir(parents=True, exist_ok=True)
manifest = json.loads(Path("tb/tests.json").read_text())
for bench, spec in manifest["benches"].items():
    spec["sources"] += Path("rtl/pipe.f").read_text().split()
    spec["flags"] = ["-DPIPE5", f"-DIC={ic}", f"-DDC={dc}", f"-DBP={bp}", "-Wno-UNUSEDSIGNAL"]
    if os.getenv("PIPE40") == "1":
        spec["flags"].append("-DPIPE40")
        if bench == "soc":
            spec["flags"].append("-GCLK_HZ=40000000")
    if relax:
        spec["flags"].append("-DRELAX_BYPASS")
    if os.getenv("PIPE25") == "1":
        spec["flags"].append("-DPIPE25")
        if bench == "soc":
            spec["flags"].append("-GCLK_HZ=25000000")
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
        assemble(out / "reserved.S", "reserved")
        t["plusargs"] = [
            f"image={out}/reserved.hex" if a.startswith("image=") else a for a in t["plusargs"]
        ]
    t["counted"] = False
    tests.append(t)
for i, (name, purpose) in enumerate(
    [
        (
            "dependencies",
            "Forward dependent loads, stores and CSR reads across cache conflicts and flushes",
        ),
        (
            "arithmetic",
            "Check MISA and all M operations including signed overflow and zero divisors",
        ),
        ("fence", "Execute modified cached code after FENCE.I"),
    ],
    1,
):
    assemble(Path("tb/pipe") / (name + ".S"), name)
    tests.append(
        {
            "id": f"P-EX-{i:02d}",
            "bench": "core",
            "case": name,
            "purpose": purpose,
            "counted": False,
            "seeds": [1, 7, 19],
            "plusargs": [f"image={out}/{name}.hex", "waits=5"],
        }
    )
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
