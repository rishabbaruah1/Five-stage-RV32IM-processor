#!/usr/bin/env python3
"""Run the system tests on the synthesized gates instead of the RTL.

Yosys maps the SoC to LUTs, carry chains and flip-flops of the FPGA. The firmware tests
of the S-SOC suite then run on that netlist, which shows that synthesis read the RTL in
the same way as the simulator. The memories stay RTL, because Yosys has no simulation
model of the block RAM. There are no delays, so this says nothing about timing.

Needs scripts/install_open_fpga.sh and `make programs`. The tests are repeats, so they
never count toward AC-3.
"""

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WORK = ROOT / "build/gates"
MEMORIES = ["rtl/soc/ram.sv", "rtl/soc/rom.sv"]
BOOT_ROM = "build/fw/boot/boot.hex"
TIMEOUT_S = 1800  # gates simulate several times slower than RTL
SYNTHESIS = f"""
  read_verilog -lib build/gates/memories.v
  read_verilog -sv build/gates/logic.v
  chparam -set ROM_INIT "{BOOT_ROM}" soc_top
  synth_xilinx -family xc7 -flatten -abc9 -noiopad -noclkbuf -top soc_top
  write_verilog -noattr build/gates/netlist.v
"""


def synthesize(tools):
    def sv2v(sources, target):
        with (WORK / target).open("w") as out:
            subprocess.run([tools / "bin/sv2v", *sources], cwd=ROOT, stdout=out, check=True)

    sources = (ROOT / "rtl/soc.f").read_text().split()
    sv2v([source for source in sources if source not in MEMORIES], "logic.v")
    sv2v(MEMORIES, "memories.v")
    subprocess.run(
        [tools / "bin/yosys", "-q", "-l", WORK / "yosys.log", "-p", SYNTHESIS],
        cwd=ROOT,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=True,
    )


def write_manifest(tools):
    """Take the system tests from tb/tests.json and give them the netlist as their design."""
    manifest = json.loads((ROOT / "tb/tests.json").read_text())
    netlist = str((WORK / "netlist.v").relative_to(ROOT))
    cells = str(tools / "oss-cad-suite/share/yosys/xilinx/cells_sim.v")
    tests = [
        {
            **test,
            "id": test["id"].replace("S-SOC", "G-SOC"),
            "counted": False,
            "timeout_s": TIMEOUT_S,
        }
        for test in manifest["tests"]
        if test["bench"] == "soc"
    ]
    bench = {
        "top": "soc_tb",
        # The generated files are not written for a linter.
        "flags": ["+define+NETLIST", "-Wno-fatal", "-Wno-lint", "-Wno-style", "-Wno-MULTIDRIVEN"],
        "sources": [
            *MEMORIES,
            "tb/lib/tb_pkg.sv",
            "tb/lib/uart_model.sv",
            "tb/soc/soc_tb.sv",
            netlist,
            cells,
        ],
    }
    (WORK / "tests.json").write_text(json.dumps({"benches": {"soc": bench}, "tests": tests}))


def main():
    parser = argparse.ArgumentParser(description="Run the system tests on the netlist.")
    parser.add_argument("--test", action="append", default=[], metavar="ID")
    args = parser.parse_args()
    tools = Path(os.environ.get("OPEN_FPGA", Path.home() / "tools/open-fpga"))
    if not (tools / "complete").exists():
        print(f"Tools not found in {tools}. Run: scripts/install_open_fpga.sh", file=sys.stderr)
        return 2
    WORK.mkdir(parents=True, exist_ok=True)
    synthesize(tools)
    write_manifest(tools)
    command = [sys.executable, "scripts/run_tests.py", "--manifest", "build/gates/tests.json"]
    command += ["--build-dir", "build/gates/sim"]
    command += [part for test in args.test for part in ("--test", test)]
    return subprocess.call(command, cwd=ROOT)


if __name__ == "__main__":
    sys.exit(main())
