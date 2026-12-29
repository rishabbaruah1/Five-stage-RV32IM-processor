"""Package generated hardware and supporting data from the project root."""

import csv
import hashlib
import json
import subprocess
import sys
import zipfile
from pathlib import Path

from check_route import failures, read_seed

build = Path("build")
members = {}


def add(path, name):
    if name in members or not path.is_file():
        raise ValueError(f"Duplicate entry or missing input {path}")
    members[name] = path


for profile, folder, mhz, ship in (
    ("baseline50", "route", 50, True),
    ("pipeline25", "route-pipe25", 25, True),
    ("bypass40", "route-pipe40-relaxed", 40, True),
    ("pipeline50", "route-pipe", 50, False),
    ("bypass50", "route-pipe-relaxed", 50, False),
):
    directory = build / folder
    dest = "fpga/" + profile + "/"
    summary = json.loads((directory / "summary.json").read_text())
    seed = read_seed(directory / "seed1.json")
    if summary["seeds"] != [seed] or summary["target_mhz"] != mhz:
        raise ValueError(f"Expected a SEEDS=1 build of {profile}")
    if ship:
        if failures(seed, mhz):
            raise ValueError(f"Failed timing or resource check for {profile}")
        add(directory / "basys3_top.bit", dest + "basys3_top.bit")
    for name in (
        "soc.v",
        "boot.mem",
        "program.mem",
        "seed1.json",
        "seed1.log",
        "summary.json",
        "yosys.log",
    ):
        add(directory / name, dest + name)

for top, initial, final in (("rv32_core", "asic", "resized"), ("soc_top", "chip", "soc-resized")):
    subprocess.run([sys.executable, "asic/check.py", build / final, top], check=True)
    suffix = Path("sky130hd") / top / "base"
    dest = f"asic/{top}/"
    for folder in ("logs", "reports"):
        for item in sorted((build / initial / folder / suffix).glob("*")):
            if item.is_file() and item.name.startswith(
                ("1_", "2_", "3_", "4_", "5_1_", "5_2_", "synth_stat")
            ):
                add(item, dest + "before-resize/" + folder + "/" + item.name)
        for item in sorted((build / final / folder / suffix).glob("*")):
            if item.is_file():
                add(item, dest + folder + "/" + item.name)
    for name in ["resize.log", "drc.rpt"]:
        add(build / final / name, dest + name)
    if (build / final / "feol.lyrdb").is_file():
        for name in ["feol.log", "feol.lyrdb"]:
            add(build / final / name, dest + "supplemental/" + name)
    for ext in ("gds", "def", "v", "sdc", "spef", "cdl"):
        name = "6_final." + ext
        add(build / final / "results" / suffix / name, dest + name)
    add(build / final / "results" / suffix / "6_lvs.lvsdb", dest + "6_lvs.lvsdb")

for mode in ("bench", "long", "bypass"):
    root = build / mode
    for row in csv.DictReader((root / "runs.csv").read_text().splitlines()):
        elf = root / f"{row['isa']}-{row['seed']}"
        if hashlib.sha256(elf.read_bytes()).hexdigest() != row["sha256"]:
            raise ValueError(f"ELF mismatch {elf}")
    for path in sorted(root.glob("*")):
        if path.is_file() and path.suffix != ".hex":
            add(path, f"benchmarks/{mode}/{path.name}")

for path in sorted((build / "pipe-wave").glob("P-EX-01.seed*.vcd")):
    add(path, "waveforms/" + path.name)
for path in (
    "LICENSE",
    "asic/LICENSE-SKY130",
    "THIRD_PARTY.md",
    "benchmarks/coremark/LICENSE.md",
    "docs/board-guide.md",
    "docs/physical-design.md",
    "docs/measurements.md",
    "versions.env",
):
    add(Path(path), path)

manifest = []
output = build / "rv32-hardware.zip"
with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
    for name, path in sorted(members.items()):
        content = path.read_bytes()
        manifest.append(f"{hashlib.sha256(content).hexdigest()}  {name}\n")
        archive.writestr(name, content)
    archive.writestr("SHA256SUMS", "".join(manifest))
print(output, len(manifest), "hashed files")
