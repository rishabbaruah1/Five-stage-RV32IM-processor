#!/usr/bin/env python3
"""Check that the regression catches deliberate RTL bugs (AC-4).

Each bug from tb/injected_bugs.json is applied to a copy of the sources, one at a
time, and all tests run on that copy. A bug counts as caught only if the design
still builds and at least one test reports a failure. A timeout alone does not
count, because a slow computer could cause it too. The working tree is never
modified.
"""

import csv
import json
import shutil
import subprocess
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WORK = ROOT / "build/injected"


def run_with_bug(bug):
    """Return the failed test IDs and statuses, and whether everything was built."""
    copy = WORK / bug["id"]
    shutil.rmtree(copy, ignore_errors=True)
    for folder in ("rtl", "tb", "fpga", "scripts", "build/programs", "build/fw"):
        shutil.copytree(ROOT / folder, copy / folder)
    target = copy / bug["file"]
    source = target.read_text()
    if source.count(bug["old"]) != 1:
        sys.exit(f"{bug['id']}: the text to replace must occur once in {bug['file']}")
    target.write_text(source.replace(bug["old"], bug["new"]))

    # A bug can hang a program, so waiting for the usual limits would take long.
    subprocess.run(
        [sys.executable, "scripts/run_tests.py", "--max-timeout", "120"],
        cwd=copy,
        stdout=subprocess.DEVNULL,
    )
    with (copy / "build/sim/results.csv").open() as results:
        failed = {
            row["id"]: row["status"] for row in csv.DictReader(results) if row["status"] != "PASS"
        }
    shutil.rmtree(copy)
    return failed


def main():
    bugs = json.loads((ROOT / "tb/injected_bugs.json").read_text())
    caught = 0
    WORK.mkdir(parents=True, exist_ok=True)
    with (WORK / "results.csv").open("w", newline="") as out:
        writer = csv.writer(out)
        writer.writerow(["id", "file", "purpose", "caught", "failed_tests"])
        for bug in bugs:
            failed = run_with_bug(bug)
            built = "BUILD_ERROR" not in failed.values()
            ok = built and "FAIL" in failed.values()
            caught += ok
            suites = Counter(
                test_id.rsplit("-", 1)[0] for test_id, status in failed.items() if status == "FAIL"
            )
            summary = ", ".join(f"{suite} {count}" for suite, count in suites.items())
            print(
                f"{'CAUGHT' if ok else 'MISSED'}  {bug['id']}  {bug['purpose']}\n"
                f"{'':8}{summary if built else 'does not build, so it proves nothing'}",
                flush=True,
            )
            writer.writerow(
                [
                    bug["id"],
                    bug["file"],
                    bug["purpose"],
                    ok,
                    " ".join(f"{test_id}:{status}" for test_id, status in failed.items()),
                ]
            )
            out.flush()
    print(f"\n{caught} of {len(bugs)} injected bugs caught")
    return 0 if caught == len(bugs) else 1


if __name__ == "__main__":
    sys.exit(main())
