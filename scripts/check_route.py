#!/usr/bin/env python3
"""Check the results of the open-source place and route (make route).

Compares every seed with the clock and size targets of the project and writes
summary.json. The timing comes from nextpnr's model of the chip, so this is an early
warning and not the evidence for AC-6 to AC-8, which only Vivado's reports can give.
"""

import argparse
import json
import re
import sys
from pathlib import Path

from check_reports import MAX_BRAM_TILES, MAX_FLIP_FLOPS, MAX_LUTS

ROOT = Path(__file__).resolve().parent.parent
TARGET_MHZ = 50.0


def read_seed(report_path):
    """Return the results of one seed. A value that is missing counts as a failure."""
    report = json.loads(report_path.read_text())
    log = report_path.with_suffix(".log").read_text(errors="replace")
    used = {name: entry["used"] for name, entry in report["utilization"].items()}
    clocks = [clock["achieved"] for clock in report["fmax"].values()]
    # The last frequency in the log belongs to the final routing, after hold repair.
    final = re.findall(r"^Info: Max frequency for clock.*?: ([\d.]+) MHz", log, re.MULTILINE)
    holds = re.findall(r"^Info: Hold-fix: (.+)$", log, re.M)
    clean = bool(holds) and (
        holds[-1] in ("no hold violations", "no hold violations to fix.")
        or holds[-1].endswith("; 0 hold violation(s) remain.")
    )
    return {
        "seed": int(report_path.stem.removeprefix("seed")),
        "fmax_mhz": min(round(min(clocks), 2), float(final[-1])) if clocks and final else 0.0,
        "hold_clean": clean,
        "luts": used["SLICE_LUTX"],
        "flip_flops": used["SLICE_FFX"],
        "block_ram_tiles": used["RAMB36E1"] + used["RAMB18E1"] / 2,
    }


def failures(result, target=TARGET_MHZ):
    """Return the reasons why one seed misses the targets."""
    checks = {
        f"slower than {target:g} MHz": result["fmax_mhz"] < target,
        "hold time violated": not result["hold_clean"],
        "too many LUTs": result["luts"] > MAX_LUTS,
        "too many flip-flops": result["flip_flops"] > MAX_FLIP_FLOPS,
        "too many block RAM tiles": result["block_ram_tiles"] > MAX_BRAM_TILES,
    }
    return [reason for reason, failed in checks.items() if failed]


def main():
    parser = argparse.ArgumentParser(description="Check the open-source place and route.")
    parser.add_argument("--dir", type=Path, default=ROOT / "build/route")
    parser.add_argument("--target", type=int, choices=(25, 40, 50), default=50)
    args = parser.parse_args()

    results = sorted(map(read_seed, args.dir.glob("seed*.json")), key=lambda r: r["seed"])
    if not results:
        print(f"No results in {args.dir}", file=sys.stderr)
        return 2
    failed = False
    for result in results:
        reasons = failures(result, args.target)
        failed |= bool(reasons)
        print(
            f"{'FAIL' if reasons else 'PASS'}  seed {result['seed']}: "
            f"{result['fmax_mhz']:.1f} MHz, {result['luts']} LUTs, "
            f"{result['flip_flops']} flip-flops, {result['block_ram_tiles']:g} block RAM tiles"
            + "".join(f"\n      {reason}" for reason in reasons)
        )
    (args.dir / "summary.json").write_text(
        json.dumps({"target_mhz": args.target, "seeds": results}, indent=1) + "\n"
    )
    if failed:
        # Retain reports and prevent programming an image that failed this gate.
        (args.dir / "basys3_top.bit").unlink(missing_ok=True)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
