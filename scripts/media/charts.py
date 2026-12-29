#!/usr/bin/env python3
"""Draw the charts in docs/media from the result files in docs/evidence."""

import csv
import json
from collections import Counter
from pathlib import Path

from svg import BLUE, LINE, MUTED, ORANGE, Canvas

ROOT = Path(__file__).resolve().parent.parent.parent
MEDIA = ROOT / "docs/media"
EVIDENCE = ROOT / "docs/evidence"
RELEASE = EVIDENCE / "simulation/release"

SUITES = {
    "U-RF": "Register file",
    "U-ALU": "ALU",
    "U-DEC": "Decoder",
    "U-LSU": "Load/store unit",
    "U-CSR": "Control registers",
    "U-MEM": "Memories",
    "U-BUS": "Bus",
    "U-UART": "UART",
    "U-GPIO": "GPIO",
    "U-TMR": "Timer",
    "U-INTC": "Interrupt controller",
    "U-RST": "Reset",
    "I-ISA": "Instructions",
    "I-TRAP": "Traps",
    "S-SOC": "Firmware on the SoC",
    "S-BRD": "Board wrapper",
}
SHORT = {
    "U-ALU": "ALU",
    "U-LSU": "Load",
    "U-CSR": "CSR",
    "U-BUS": "Bus",
    "U-UART": "UART",
    "U-GPIO": "GPIO",
    "U-TMR": "Timer",
    "I-ISA": "Instr.",
    "I-TRAP": "Traps",
    "S-SOC": "System",
}
# XC7A35T resources and the limits of AC-8
DEVICE = {"LUTs": (20800, 5200), "Flip-flops": (41600, 6240), "Block RAM tiles": (50, 20)}


def rows(path):
    with path.open() as source:
        return list(csv.DictReader(source))


def suite_of(test_id):
    return test_id.rsplit("-", 1)[0]


def horizontal_bars(c, top, step, data, left, scale, thickness=18):
    """data: (label, value, shown value, color)"""
    c.line([(left, top - 6), (left, top + step * len(data) - 6)], LINE, 1)
    for number, (label, value, shown, color) in enumerate(data):
        y = top + step * number
        c.text(left - 12, y + 14, label, 15, anchor="end")
        c.bar(left, y, value * scale, thickness, color)
        c.text(left + value * scale + 8, y + 14, shown, 15)


def heading(c, title, subtitle):
    c.text(30, 42, title, 21, bold=True)
    c.text(30, 68, subtitle, 15, MUTED)


def tests_by_suite():
    results = [r for r in rows(RELEASE / "regression-results.csv") if r["counted"] == "True"]
    passed = Counter(suite_of(r["id"]) for r in results if r["status"] == "PASS")
    total = Counter(suite_of(r["id"]) for r in results)
    assert set(total) == set(SUITES)
    c = Canvas(1000, 590, title="Passing tests by area")
    comparisons = sum(int(r["checks"]) for r in results)
    heading(
        c,
        f"{sum(passed.values())} of {len(results)} original tests pass",
        f"Tests by area, {comparisons:,} comparisons in total. Simulated with Verilator.",
    )
    data = sorted(
        ((SUITES[s], passed[s], str(passed[s]), BLUE) for s in SUITES), key=lambda item: -item[1]
    )
    horizontal_bars(c, 100, 29, data, 230, 17)
    return c


def bugs_caught():
    bugs = rows(RELEASE / "injected-bugs.csv")
    found = [
        Counter(
            suite_of(entry.split(":")[0])
            for entry in bug["failed_tests"].split()
            if entry.endswith(":FAIL")
        )
        for bug in bugs
    ]
    suites = [s for s in SUITES if any(s in f for f in found)]
    left, top, cell = 560, 150, 46
    c = Canvas(
        left + cell * len(suites) + 40,
        top + 38 * len(bugs) + 40,
        title="Tests that caught each injected bug",
    )
    caught = sum(bug["caught"] == "True" for bug in bugs)
    heading(
        c,
        f"{caught} of {len(bugs)} deliberately injected RTL bugs are caught",
        "Number of failing tests in each area for every bug. Simulated.",
    )
    for column, suite in enumerate(suites):
        c.text(left + cell * (column + 0.5), top - 14, SHORT[suite], 11, MUTED, "middle")
    for number, (bug, hits) in enumerate(zip(bugs, found)):
        y = top + 38 * number
        c.text(30, y + 22, bug["purpose"], 14)
        for column, suite in enumerate(suites):
            count = hits[suite]
            fill = BLUE if count else "#f0f0f0"
            c.rect(left + cell * column + 1, y + 1, cell - 2, 34, fill, radius=4)
            if count:
                c.text(
                    left + cell * (column + 0.5),
                    y + 23,
                    str(count),
                    14,
                    "#ffffff",
                    "middle",
                    bold=True,
                )
    return c


def timing_steps():
    """One row for each change, one dot for each placement seed."""
    steps = json.loads((EVIDENCE / "route/timing-steps.json").read_text())
    target = steps["target_mhz"]
    left, top, step, scale, first = 400, 128, 44, 28.0, 36
    c = Canvas(
        1000, top + step * len(steps["steps"]) + 64, title="Clock frequency after each change"
    )
    heading(
        c,
        f"Five changes to the RTL bring the clock above {target:g} MHz",
        "Each row keeps the changes above it. One dot per placement seed. nextpnr, not Vivado.",
    )
    bottom = top + step * len(steps["steps"])

    def x(frequency):
        return left + (frequency - first) * scale

    for frequency in range(first, 57, 4):
        c.line([(x(frequency), top - 12), (x(frequency), bottom)], LINE, 1)
        c.text(x(frequency), bottom + 22, str(frequency), 13, MUTED, "middle")
    c.text(x(56), bottom + 44, "MHz", 13, MUTED, "end")
    c.line([(x(target), top - 12), (x(target), bottom)], MUTED, 2)
    c.text(x(target), top - 20, f"target {target:g}", 13, MUTED, "middle")
    for number, change in enumerate(steps["steps"]):
        y = top + step * number + step / 2 - 4
        c.text(left - 16, y + 5, change["change"], 15, anchor="end")
        for frequency in change["fmax_mhz"]:
            c.items.append(
                f'<circle cx="{x(frequency):.1f}" cy="{y:g}" r="6" fill="{BLUE}" '
                'stroke="#ffffff" stroke-width="2"/>'
            )
    return c


def size():
    seeds = json.loads((EVIDENCE / "route/summary.json").read_text())["seeds"]
    used_by_name = {
        "LUTs": max(seed["luts"] for seed in seeds),
        "Flip-flops": max(seed["flip_flops"] for seed in seeds),
        "Block RAM tiles": max(seed["block_ram_tiles"] for seed in seeds),
    }
    c = Canvas(1000, 330, title="Share of the FPGA")
    heading(
        c,
        "The design uses a small part of the chip",
        "Share of an XC7A35T after place and route with Yosys and nextpnr, not Vivado.",
    )
    left, scale = 200, 14.0
    for percent in range(0, 51, 10):
        x = left + percent * scale
        c.line([(x, 100), (x, 270)], LINE, 1)
        c.text(x, 290, f"{percent}%", 13, MUTED, "middle")
    for number, (name, (available, limit)) in enumerate(DEVICE.items()):
        used = used_by_name[name]
        y = 118 + 52 * number
        c.text(left - 12, y + 9, name, 15, anchor="end")
        c.text(left - 12, y + 26, f"{used:,g} of {available:,}", 12, MUTED, "end")
        c.bar(left, y, 100 * used / available * scale, 22, BLUE)
        c.text(
            left + 100 * used / available * scale + 8, y + 16, f"{100 * used / available:.1f}%", 15
        )
        x = left + 100 * limit / available * scale
        c.line([(x, y - 8), (x, y + 30)], MUTED, 2)
        c.text(x + 6, y + 16, f"limit {100 * limit / available:.0f}%", 12, MUTED)
    return c


def size_by_module():
    modules = json.loads((EVIDENCE / "estimates/size.json").read_text())["modules"]
    c = Canvas(1000, 520, title="Estimated LUTs by module")
    total = sum(m["luts"] for m in modules)
    heading(
        c,
        "Two thirds of the logic is the processor core",
        f"LUTs by module, {total:,} in total. Yosys estimate with modules kept separate.",
    )
    data = sorted(
        ((m["name"], m["luts"], str(m["luts"]), BLUE if m["core"] else ORANGE) for m in modules),
        key=lambda item: -item[1],
    )
    horizontal_bars(c, 130, 30, data, 230, 700 / data[0][1])
    c.rect(230, 90, 14, 14, BLUE, radius=3)
    c.text(251, 102, "processor core", 14, MUTED)
    c.rect(380, 90, 14, 14, ORANGE, radius=3)
    c.text(401, 102, "bus and peripherals", 14, MUTED)
    return c


def cycles_per_instruction():
    data = [
        (r["program"], int(r["cycles"]) / int(r["instructions"]))
        for r in rows(RELEASE / "instruction-counts.csv")
    ]
    c = Canvas(1000, 150 + 34 * len(data), title="Cycles per instruction by program")
    heading(
        c,
        "Real programs need 1.6 to 1.8 cycles per instruction",
        "Complete run of each firmware program, from mcycle and minstret. Simulated.",
    )
    data.sort(key=lambda item: item[1])
    horizontal_bars(c, 104, 34, [(n, v, f"{v:.2f}", BLUE) for n, v in data], 330, 230)
    return c


CHARTS = {
    "tests-by-area": tests_by_suite,
    "injected-bugs": bugs_caught,
    "timing-steps": timing_steps,
    "fpga-size": size,
    "luts-by-module": size_by_module,
    "cycles-per-instruction": cycles_per_instruction,
}

if __name__ == "__main__":
    for name, draw in CHARTS.items():
        (MEDIA / f"{name}.svg").write_text(draw().svg())
