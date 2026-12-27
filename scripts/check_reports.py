#!/usr/bin/env python3
"""Check the Vivado reports of one build against AC-6, AC-7 and AC-8.

Reads timing_summary.rpt, cdc.rpt, utilization.rpt and vivado.log. Prints every
value it used. A value that cannot be found counts as a failure.
"""

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CLOCK_PERIOD_NS = 20.0
MAX_LUTS, MAX_FLIP_FLOPS, MAX_BRAM_TILES = 5200, 6240, 20.0


def timing(text):
    """The first row of numbers in the design timing summary."""
    number = r"\s+(-?\d+\.\d+)"
    count = r"\s+(\d+)"
    row = re.search(r"WNS\(ns\).*?WPWS\(ns\).*?\n[\s-]*\n" + (number * 2 + count * 2) * 3, text,
                    re.DOTALL)
    clock = re.search(r"^\s*clk_unbuffered\S*\s+\{[^}]*\}\s+(\d+\.\d+)", text, re.MULTILINE)
    unconstrained = re.search(r"There are (\d+) pins that are not constrained for maximum delay\.",
                              text)
    no_clock = re.search(r"There are (\d+) register/latch pins with no clock", text)
    slack = [float(row.group(index)) for index in (1, 5, 9)] if row else [None] * 3
    return {
        "system clock period (ns)": (clock and float(clock.group(1)),
                                     lambda value: value == CLOCK_PERIOD_NS),
        "worst setup slack (ns)": (slack[0], lambda value: value >= 0),
        "worst hold slack (ns)": (slack[1], lambda value: value >= 0),
        "worst pulse width slack (ns)": (slack[2], lambda value: value >= 0),
        "unconstrained internal endpoints": (unconstrained and int(unconstrained.group(1)),
                                             lambda value: value == 0),
        "registers without a clock": (no_clock and int(no_clock.group(1)),
                                      lambda value: value == 0),
    }


def crossings(cdc, log):
    critical = re.findall(r"^.*\bCDC-\d+\b.*\bCritical\b.*$", cdc, re.MULTILINE)
    warnings = re.findall(r"^CRITICAL WARNING:.*$", log, re.MULTILINE)
    for line in critical + warnings:
        print(f"  {line.strip()}")
    return {
        "critical clock crossings": (len(critical) if "CDC Report" in cdc else None,
                                     lambda value: value == 0),
        "critical warnings": (len(warnings) if log else None, lambda value: value == 0),
    }


def utilization(text):
    def used(name):
        row = re.search(rf"^\|\s*{name}\s*\|\s*([\d.]+)\s*\|", text, re.MULTILINE)
        return row and float(row.group(1))
    return {
        "LUTs": (used(r"Slice LUTs\*?"), lambda value: value <= MAX_LUTS),
        "flip-flops": (used("Slice Registers"), lambda value: value <= MAX_FLIP_FLOPS),
        "block RAM tiles": (used("Block RAM Tile"), lambda value: value <= MAX_BRAM_TILES),
    }


def main():
    parser = argparse.ArgumentParser(description="Check Vivado reports against the criteria.")
    parser.add_argument("--dir", type=Path, default=ROOT / "build/fpga")
    args = parser.parse_args()

    def read(name):
        path = args.dir / name
        return path.read_text(errors="replace") if path.exists() else ""

    failed = False
    for criterion, values in (("AC-6", timing(read("timing_summary.rpt"))),
                              ("AC-7", crossings(read("cdc.rpt"), read("vivado.log"))),
                              ("AC-8", utilization(read("utilization.rpt")))):
        ok = all(value is not None and good(value) for value, good in values.values())
        failed |= not ok
        print(f"{criterion}: {'pass' if ok else 'FAIL'}")
        for name, (value, _) in values.items():
            print(f"  {name}: {'not found' if value is None else value}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
