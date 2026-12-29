#!/usr/bin/env python3
"""Build and run the SystemVerilog tests listed in a manifest.

A test passes only if every run exits cleanly and prints one verdict line with
at least one comparison and no errors. Everything else is a failure.
Exit code: 0 if all selected tests pass, 1 if any fail, 2 for a usage error.

Needs Python 3.9 or newer and nothing outside the standard library.
"""

import argparse
import concurrent.futures
import csv
import json
import os
import re
import signal
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_TIMEOUT_S = 60
CSV_FIELDS = [
    "id",
    "bench",
    "case",
    "counted",
    "status",
    "seeds",
    "failed_seed",
    "checks",
    "cycles",
    "seconds",
    "detail",
    "verilator",
    "git_commit",
    "git_clean",
    "purpose",
]
VERDICT = re.compile(
    r"^TB_RESULT id=\S+ verdict=(PASS|FAIL) checks=(\d+) errors=(\d+) "
    r"cycles=(\d+)$",
    re.MULTILINE,
)


class ManifestError(Exception):
    pass


def load_manifest(path):
    """Read the manifest and enforce the parts of AC-3 that a script can check."""
    manifest = json.loads(path.read_text())
    seen_ids, seen_purposes = set(), set()
    for test in manifest["tests"]:
        test_id = test["id"]
        for key in ("bench", "case", "purpose", "counted"):
            if key not in test:
                raise ManifestError(f"{test_id}: missing '{key}'")
        if test["bench"] not in manifest["benches"]:
            raise ManifestError(f"{test_id}: unknown bench '{test['bench']}'")
        if test_id in seen_ids:
            raise ManifestError(f"{test_id}: duplicate test ID")
        purpose = test["purpose"].strip().lower()
        if not purpose or purpose in seen_purposes:
            raise ManifestError(f"{test_id}: purpose is empty or repeats another test's")
        seen_ids.add(test_id)
        seen_purposes.add(purpose)
    return manifest


def verilator_args(name, bench, build_dir, args):
    """-Wall warnings stay fatal, so building a testbench also lints its RTL.

    Verilator has no X state. Unknown and uninitialized values are randomized
    instead, so a design that depends on power-up contents fails for some seed.
    """
    flags = [
        "--timing",
        "--assert",
        "-Wall",
        "--x-assign",
        "unique",
        "--x-initial",
        "unique",
        "--timescale",
        "1ns/1ps",
        "--top-module",
        bench["top"],
    ]
    flags += [f"-G{key}={value}" for key, value in bench.get("params", {}).items()]
    flags += bench.get("flags", [])
    if args.lint_only:
        flags.append("--lint-only")
    else:
        flags += ["--binary", "--Mdir", str(build_dir / name), "-o", "sim"]
    if args.coverage:
        flags.append("--coverage-line")
    if args.wave:
        flags.append("--trace-vcd")
    return flags + bench["sources"]


def build(verilator, name, bench, build_dir, args):
    """Return (succeeded, log path). The full tool output is kept in the log."""
    log = build_dir / f"{name}.{'lint' if args.lint_only else 'build'}.log"
    with log.open("w") as out:
        code = subprocess.call(
            [verilator, *verilator_args(name, bench, build_dir, args)],
            cwd=ROOT,
            stdout=out,
            stderr=subprocess.STDOUT,
        )
    return code == 0, log


def simulate(binary, test, seed, log, args):
    """Run one seed and return (status, detail, checks, cycles)."""
    command = [
        str(binary),
        f"+id={test['id']}",
        f"+case={test['case']}",
        f"+verilator+seed+{seed}",
        "+verilator+rand+reset+2",
    ]
    command += [f"+{option}" for option in test.get("plusargs", [])]
    if args.coverage:
        # Older Verilator releases reject this option in a build without coverage.
        command.append(f"+verilator+coverage+file+{log.with_suffix('.dat')}")
    if args.wave:
        command.append(f"+wave={log.with_suffix('.vcd')}")
    timeout = min(test.get("timeout_s", DEFAULT_TIMEOUT_S), args.max_timeout)
    with log.open("w") as out:
        # A separate process group lets a timeout stop the simulator and anything
        # it started.
        process = subprocess.Popen(
            command, cwd=ROOT, stdout=out, stderr=subprocess.STDOUT, start_new_session=True
        )
        try:
            code = process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            os.killpg(process.pid, signal.SIGKILL)
            process.wait()
            return "TIMEOUT", f"no result after {timeout} s", 0, 0

    text = log.read_text(errors="replace")
    verdicts = VERDICT.findall(text)
    if len(verdicts) != 1:
        problem = re.search(r"^.*(?:%Error|%Fatal|Assertion failed).*$", text, re.MULTILINE)
        detail = problem.group(0).strip() if problem else f"{len(verdicts)} verdict lines, need 1"
        return "FAIL", detail, 0, 0
    verdict, checks, errors, cycles = verdicts[0]
    checks, errors, cycles = int(checks), int(errors), int(cycles)
    if verdict == "FAIL" or errors:
        first = re.search(r"^MISMATCH.*$", text, re.MULTILINE)
        return "FAIL", first.group(0) if first else f"{errors} errors", checks, cycles
    if checks == 0:
        return "FAIL", "test made no comparisons", checks, cycles
    if code != 0:
        return "FAIL", f"simulator exit code {code}", checks, cycles
    return "PASS", "", checks, cycles


def run_test(test, build_result, build_dir, args):
    """Run every seed of one test. Seeds never add to the number of tests."""
    seeds = test.get("seeds", [1])
    result = {
        "id": test["id"],
        "bench": test["bench"],
        "case": test["case"],
        "counted": test["counted"],
        "purpose": test["purpose"],
        "seeds": len(seeds),
        "failed_seed": "",
        "checks": 0,
        "cycles": 0,
        "seconds": 0.0,
        "detail": "",
    }
    built, build_log = build_result
    if not built:
        first = re.search(
            r"^%(?:Error|Warning).*$", build_log.read_text(errors="replace"), re.MULTILINE
        )
        detail = f"{first.group(0)}\n{'':13}" if first else ""
        result.update(status="BUILD_ERROR", detail=f"{detail}see {build_log.relative_to(ROOT)}")
        return result
    start = time.monotonic()
    for seed in seeds:
        log = build_dir / f"{test['id']}.seed{seed}.log"
        status, detail, checks, cycles = simulate(
            build_dir / test["bench"] / "sim", test, seed, log, args
        )
        result["checks"] += checks
        result["cycles"] += cycles
        result.update(status=status, detail=detail)
        if status != "PASS":
            result["failed_seed"] = seed
            break
    result["seconds"] = round(time.monotonic() - start, 2)
    return result


def provenance(verilator):
    """Tool version and Git state, so that each result can be traced to its source."""

    def output(*command):
        try:
            done = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, check=True)
            return done.stdout.strip()
        except (OSError, subprocess.CalledProcessError):
            return None

    changes = output("git", "status", "--porcelain")
    return {
        "verilator": output(verilator, "--version") or "unknown",
        "git_commit": output("git", "rev-parse", "--short=12", "HEAD") or "unknown",
        "git_clean": "unknown" if changes is None else changes == "",
    }


def main():
    parser = argparse.ArgumentParser(description="Build and run self-checking tests.")
    parser.add_argument("--manifest", default="tb/tests.json")
    parser.add_argument(
        "--test",
        action="append",
        metavar="ID",
        help="run this test, or a whole suite such as U-ALU, even if pending",
    )
    parser.add_argument("--build-dir", default="build/sim")
    parser.add_argument("--jobs", type=int, default=os.cpu_count() or 1)
    parser.add_argument(
        "--max-timeout",
        type=int,
        default=3600,
        metavar="SECONDS",
        help="upper limit for the timeout of every test",
    )
    parser.add_argument("--coverage", action="store_true", help="also save line coverage data")
    parser.add_argument("--wave", action="store_true", help="also save VCD waveforms")
    parser.add_argument("--lint-only", action="store_true", help="check sources, run nothing")
    args = parser.parse_args()

    try:
        manifest = load_manifest(ROOT / args.manifest)
    except (ManifestError, OSError, ValueError) as error:
        print(f"Manifest error: {error}", file=sys.stderr)
        return 2
    tests = manifest["tests"]
    pending = 0
    if args.test:
        chosen = []
        for name in args.test:
            matches = [
                test for test in tests if test["id"] == name or test["id"].startswith(name + "-")
            ]
            if not matches:
                print(f"Unknown test or suite: {name}", file=sys.stderr)
                return 2
            chosen += [test for test in matches if test not in chosen]
        tests = chosen
    else:
        # Pending tests wait for a module that is still being written. They are
        # reported, never counted as passes, and run when named with --test.
        pending = sum(test.get("pending", False) for test in tests)
        tests = [test for test in tests if not test.get("pending", False)]

    verilator = os.environ.get("VERILATOR", "verilator")
    build_dir = ROOT / args.build_dir
    build_dir.mkdir(parents=True, exist_ok=True)
    info = provenance(verilator)
    if info["verilator"] == "unknown":
        print(f"Cannot run '{verilator}'. Try: make doctor", file=sys.stderr)
        return 2

    names = sorted({test["bench"] for test in tests})
    with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
        builds = dict(
            zip(
                names,
                pool.map(
                    lambda name: build(verilator, name, manifest["benches"][name], build_dir, args),
                    names,
                ),
            )
        )
        if args.lint_only:
            for name in names:
                ok, log = builds[name]
                print(f"{'PASS' if ok else 'FAIL':4}  lint {name}")
                if not ok:
                    print(log.read_text(errors="replace"))
            return 0 if all(ok for ok, _ in builds.values()) else 1
        results = list(
            pool.map(lambda test: run_test(test, builds[test["bench"]], build_dir, args), tests)
        )

    previous_detail = ""
    for result in results:
        result.update(info)
        print(f"{result['status']:11}  {result['id']:17}  {result['purpose']}")
        # One build error affects every test of that bench, so show it once.
        if result["detail"] and result["detail"] != previous_detail:
            print(f"{'':13}{result['detail']}")
        previous_detail = result["detail"]
    with (build_dir / "results.csv").open("w", newline="") as out:
        writer = csv.DictWriter(out, CSV_FIELDS)
        writer.writeheader()
        writer.writerows(results)

    passed = sum(result["status"] == "PASS" for result in results)
    counted = sum(result["status"] == "PASS" and result["counted"] for result in results)
    print(
        f"\n{info['verilator']}, commit {info['git_commit']}"
        f"{'' if info['git_clean'] is True else ' with uncommitted changes'}"
    )
    print(f"{passed} of {len(results)} tests passed, {len(results) - passed} failed")
    if pending:
        print(f"{pending} pending tests were not run")
    print(f"Original tests counted toward AC-3: {counted}")
    print(f"Results: {(build_dir / 'results.csv').relative_to(ROOT)}")
    return 0 if passed == len(results) else 1


if __name__ == "__main__":
    sys.exit(main())
