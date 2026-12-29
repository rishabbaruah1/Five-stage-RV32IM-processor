#!/usr/bin/env python3
"""Turn raw build output into the small data files that the charts are drawn from.

Run these first:
  make test TEST=S-SOC            instruction counts, in build/sim
  fpga/estimate.sh                size reports, in build/estimate
  make media-trace                trace of tb/core/demo/pipeline.S, in build/media
"""

import csv
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
from wave_svg import read_vcd  # noqa: E402

PROGRAMS = {  # system tests that keep the processor busy, without WFI
    "S-SOC-02": "Memory march test",
    "S-SOC-05": "Interrupted computation",
    "S-SOC-09": "Interrupt-driven UART",
    "S-SOC-10": "Overlapping interrupts",
    "S-SOC-14": "Echo at 115,200 baud",
    "S-SOC-15": "Self-test",
    "S-SOC-16": "Boot loader and hello",
}
# Chart name: (part of the core, {module: instances})
MODULES = {
    "Control registers": (True, {"csr": 1}),
    "ALU": (True, {"alu": 1}),
    "Pipeline control": (True, {"rv32_core": 1}),
    "Decoder": (True, {"decoder": 1}),
    "Register file": (True, {"regfile": 1}),
    "Load/store unit": (True, {"lsu": 1}),
    "GPIO": (False, {"gpio": 1}),
    "Timer": (False, {"timer": 1}),
    "UART": (False, {"uart": 1, "uart_tx": 1, "uart_rx": 1, "fifo": 2}),
    "Bus and memories": (False, {"soc_bus": 1, "apb_bridge": 1, "ram": 1, "rom": 1}),
    "System info": (False, {"sysinfo": 1}),
    "Interrupt controller": (False, {"intc": 1}),
}
LUTS_PER_CELL = {"RAM32M": 4}


def instruction_counts():
    target = ROOT / "docs/evidence/simulation/release/instruction-counts.csv"
    with target.open("w", newline="") as out:
        writer = csv.writer(out)
        writer.writerow(["test", "program", "instructions", "cycles"])
        for test, name in PROGRAMS.items():
            log = (ROOT / f"build/sim/{test}.seed1.log").read_text(errors="replace")
            count = re.search(r"Ran (\d+) instructions in (\d+) cycles", log)
            writer.writerow([test, name, count[1], count[2]])


def cells(report):
    """Yield (total, own, cell type) from a Yosys statistics table."""
    for total, own, cell in re.findall(r"^ +(\d+) +(\d+|-)? *([A-Z]\w+) *$", report, re.MULTILINE):
        yield int(total), 0 if own in ("-", "") else int(own), cell


def size():
    folder = ROOT / "build/estimate"
    flat = {"LUTs": 0, "Flip-flops": 0, "Block RAM tiles": 0}
    for total, _, cell in cells((folder / "estimate.txt").read_text()):
        if cell.startswith("LUT") or cell in LUTS_PER_CELL:
            flat["LUTs"] += total * LUTS_PER_CELL.get(cell, 1)
        elif cell in ("FDRE", "FDSE"):
            flat["Flip-flops"] += total
        elif cell == "RAMB36E1":
            flat["Block RAM tiles"] += total

    report = (folder / "hierarchy.txt").read_text().split("=== design hierarchy")[0]
    own_luts = {}
    for name, body in re.findall(r"=== (\S+) ===\n(.*?)(?=\n=== |\Z)", report, re.DOTALL):
        module = re.sub(r"^\$paramod(?:\$\w+)?\\(\w+).*", r"\1", name)
        own_luts[module] = own_luts.get(module, 0) + sum(
            own * LUTS_PER_CELL.get(cell, 1)
            for _, own, cell in cells(body)
            if cell.startswith("LUT") or cell in LUTS_PER_CELL
        )
    modules = [
        {"name": name, "core": core, "luts": sum(own_luts[m] * count for m, count in parts.items())}
        for name, (core, parts) in MODULES.items()
    ]
    target = ROOT / "docs/evidence/estimates/size.json"
    target.parent.mkdir(exist_ok=True)
    target.write_text(
        json.dumps(
            {
                "label": "Estimated",
                "tool": "Yosys and sv2v, before placement",
                "command": "fpga/estimate.sh",
                "flattened": flat,
                "modules": modules,
            },
            indent=1,
        )
        + "\n"
    )
    print(flat, sum(m["luts"] for m in modules))


def pipeline_trace():
    signals = {
        "fetch_pc": "dut.fetch_pc",
        "ex_pc": "dut.ex_pc",
        "ex_valid": "dut.ex_valid",
        "stall": "dut.stall",
        "redirect": "dut.redirect",
        "instr": "dut.instr",
        "rd_we": "dut.rd_we",
        "rd_data": "dut.rd_data",
        "mem_req": "dmem_req",
        "mem_we": "dmem_we",
        "mem_addr": "dmem_addr",
        "mem_wdata": "dmem_wdata",
        "mem_ready": "dmem_ready",
        "mem_rdata": "dmem_rdata",
    }
    changes = read_vcd(ROOT / "build/media/pipeline.vcd", ["clk", "rst", *signals.values()])
    reset_end = [when for when, value in changes["rst"] if value == "0"][-1]
    falling = [when for when, value in changes["clk"] if value == "0" and when > reset_end]

    def sample(name, when):
        return int([value for time, value in changes[name] if time <= when][-1], 2)

    listing = (ROOT / "build/media/pipeline.dis").read_text()
    with (ROOT / "docs/media/data/pipeline-program.csv").open("w", newline="") as out:
        writer = csv.writer(out)
        writer.writerow(["pc", "instr", "assembly"])
        for pc, instr, name, operands in re.findall(
            r"^([0-9a-f]+):\t([0-9a-f]{8}) +\t(\S+)(?:\t([^\s<#]+))?", listing, re.MULTILINE
        ):
            writer.writerow([pc, instr, f"{name} {operands.replace(',', ', ')}"])

    with (ROOT / "docs/media/data/pipeline-trace.csv").open("w", newline="") as out:
        writer = csv.writer(out)
        writer.writerow(["cycle", *signals])
        for cycle, when in enumerate(falling):
            row = [sample(name, when + 5) for name in signals.values()]
            writer.writerow([cycle, *(f"{value:x}" for value in row)])


if __name__ == "__main__":
    instruction_counts()
    size()
    pipeline_trace()
