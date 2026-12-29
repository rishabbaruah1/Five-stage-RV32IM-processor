#!/usr/bin/env python3
"""Merge Verilator line coverage and report it for one source folder.

Method (AC-5): a line is coverable if Verilator gives it a coverage point, and
covered if any test executes it at least once. See docs/acceptance-criteria.md.
"""

import argparse
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def read_line_hits(info_path, scope):
    """Parse the LCOV file into {source: {line: hit count}} for files under scope."""
    hits, source = {}, None
    for record in info_path.read_text().splitlines():
        kind, _, value = record.partition(":")
        if kind == "SF":
            source = value if (ROOT / value).resolve().is_relative_to(scope) else None
        elif kind == "DA" and source:
            line, count = (int(field) for field in value.split(",")[:2])
            lines = hits.setdefault(source, {})
            lines[line] = lines.get(line, 0) + count
    return hits


def main():
    parser = argparse.ArgumentParser(description="Report merged line coverage.")
    parser.add_argument("--data-dir", default="build/coverage")
    parser.add_argument("--scope", default="rtl", help="folder or file to report on")
    parser.add_argument(
        "--minimum", type=float, default=0.0, metavar="PERCENT", help="fail below this coverage"
    )
    args = parser.parse_args()

    data_dir = ROOT / args.data_dir
    data = sorted(data_dir.glob("*.dat"))
    if not data:
        print(f"No coverage data in {args.data_dir}", file=sys.stderr)
        return 2
    merged = data_dir / "merged.info"
    tool = os.environ.get("VERILATOR_COVERAGE", "verilator_coverage")
    subprocess.run([tool, "--write-info", str(merged), *map(str, data)], cwd=ROOT, check=True)

    scope = (ROOT / args.scope).resolve()
    hits = read_line_hits(merged, scope)
    total = sum(len(lines) for lines in hits.values())
    files = [scope] if scope.is_file() else sorted(scope.rglob("*.sv"))
    # A file that no test compiled would otherwise vanish and inflate the result.
    for path in files:
        if str(path.relative_to(ROOT)) not in hits:
            print(
                f"No coverage points: {path.relative_to(ROOT)} "
                "(not built by any test, or has no coverable lines)"
            )
    if total == 0:
        # Never print a percentage here: 0 of 0 lines is not 100%.
        print(f"No coverable lines in {args.scope}, so there is no coverage to report")
        return 0
    covered = 0
    for source, lines in sorted(hits.items()):
        missed = [line for line, count in sorted(lines.items()) if count == 0]
        covered += len(lines) - len(missed)
        print(
            f"{source}: {len(lines) - len(missed)} of {len(lines)} lines"
            + (f", missed {missed}" if missed else "")
        )
    print(f"Line coverage of {args.scope}: {covered} of {total} = {100 * covered / total:.1f}%")

    for path in files:
        for number, text in enumerate(path.read_text().splitlines(), 1):
            if "coverage_off" in text:
                print(f"Exclusion: {path.relative_to(ROOT)}:{number}")
    if 100 * covered < args.minimum * total:
        print(f"Coverage is below the minimum of {args.minimum:g}%", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
