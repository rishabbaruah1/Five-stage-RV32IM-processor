#!/usr/bin/env python3
"""Tests of the test infrastructure itself. None of these count toward AC-3.

A runner that misses failures would make every later result worthless, so each
deliberate fault must be reported, and reported for the right reason.
"""

import csv
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RISCV_PREFIX = os.environ.get("RISCV_PREFIX", "riscv-none-elf-")

# Fault ID: (expected status, pattern that its explanation must match)
EXPECTED_FAULTS = {
    "FAULT-MISMATCH": ("FAIL", r"MISMATCH.*got 0x00000000, want 0x0000000f"),
    "FAULT-ASSERT": ("FAIL", r"Assertion failed.*req must stay low"),
    "FAULT-HANG": ("TIMEOUT", r"no result after 2 s"),
    "FAULT-NO-VERDICT": ("FAIL", r"0 verdict lines"),
    "FAULT-NO-CHECKS": ("FAIL", r"no comparisons"),
    "FAULT-BUILD": ("BUILD_ERROR", r"broken_syntax\.build\.log"),
}


class RunnerTest(unittest.TestCase):
    def setUp(self):
        (ROOT / "build").mkdir(exist_ok=True)
        self.folder = tempfile.TemporaryDirectory(dir=ROOT / "build")
        self.addCleanup(self.folder.cleanup)
        self.dir = Path(self.folder.name)

    def run_tests(self, *args):
        done = subprocess.run(
            [
                sys.executable,
                "scripts/run_tests.py",
                "--build-dir",
                str(self.dir.relative_to(ROOT)),
                *args,
            ],
            cwd=ROOT,
            capture_output=True,
            text=True,
        )
        path = self.dir / "results.csv"
        rows = list(csv.DictReader(path.read_text().splitlines())) if path.exists() else []
        return done, {row["id"]: row for row in rows}

    def write_manifest(self, manifest):
        path = self.dir / "manifest.json"
        path.write_text(json.dumps(manifest))
        return str(path.relative_to(ROOT))

    def test_good_design_passes(self):
        done, rows = self.run_tests("--test", "INFRA-02")
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertEqual(rows["INFRA-02"]["status"], "PASS")
        self.assertGreater(int(rows["INFRA-02"]["checks"]), 0)

    def test_every_fault_is_reported_for_the_right_reason(self):
        done, rows = self.run_tests("--manifest", "tb/infra/fault_tests.json")
        self.assertEqual(done.returncode, 1)
        self.assertEqual(set(rows), set(EXPECTED_FAULTS))
        for test_id, (status, reason) in EXPECTED_FAULTS.items():
            with self.subTest(test_id):
                self.assertEqual(rows[test_id]["status"], status)
                self.assertRegex(rows[test_id]["detail"], reason)

    def test_one_failure_among_passes_fails_the_run(self):
        good = json.loads((ROOT / "tb/tests.json").read_text())
        bad = json.loads((ROOT / "tb/infra/fault_tests.json").read_text())
        good["benches"].update(bad["benches"])
        good["tests"] = [t for t in good["tests"] if t["id"].startswith("INFRA-")]
        good["tests"] += [t for t in bad["tests"] if t["id"] == "FAULT-MISMATCH"]
        done, rows = self.run_tests("--manifest", self.write_manifest(good))
        self.assertEqual(done.returncode, 1)
        self.assertEqual(
            [i for i, row in rows.items() if row["status"] != "PASS"], ["FAULT-MISMATCH"]
        )

    def test_pending_tests_are_skipped_until_named(self):
        manifest = json.loads((ROOT / "tb/tests.json").read_text())
        bad = json.loads((ROOT / "tb/infra/fault_tests.json").read_text())
        manifest["benches"].update(bad["benches"])
        manifest["tests"] = manifest["tests"][:1] + [
            dict(t, pending=True) for t in bad["tests"] if t["id"] == "FAULT-MISMATCH"
        ]
        path = self.write_manifest(manifest)
        done, rows = self.run_tests("--manifest", path)
        self.assertEqual(done.returncode, 0)
        self.assertNotIn("FAULT-MISMATCH", rows)
        self.assertIn("1 pending tests were not run", done.stdout)
        done, rows = self.run_tests("--manifest", path, "--test", "FAULT-MISMATCH")
        self.assertEqual(done.returncode, 1)

    def test_suite_name_selects_the_whole_suite(self):
        done, rows = self.run_tests("--test", "INFRA", "--wave")
        self.assertEqual(sorted(rows), ["INFRA-01", "INFRA-02", "INFRA-03"])
        self.assertIn("$enddefinitions", (self.dir / "INFRA-01.seed1.vcd").read_text())

    def test_seeds_do_not_add_tests(self):
        done, rows = self.run_tests("--test", "INFRA-03")
        self.assertEqual(rows["INFRA-03"]["seeds"], "3")
        self.assertIn("1 of 1 tests passed", done.stdout)

    def test_manifest_rules(self):
        base = json.loads((ROOT / "tb/tests.json").read_text())
        for field, message in (("id", "duplicate test ID"), ("purpose", "repeats another")):
            with self.subTest(field):
                manifest = json.loads(json.dumps(base))
                manifest["tests"][1][field] = manifest["tests"][0][field]
                done, _ = self.run_tests("--manifest", self.write_manifest(manifest))
                self.assertEqual(done.returncode, 2)
                self.assertIn(message, done.stderr)

    def test_unknown_id_is_an_error(self):
        done, _ = self.run_tests("--test", "NO-SUCH-TEST")
        self.assertEqual(done.returncode, 2)

    def test_coverage_counts_only_the_scope(self):
        self.run_tests("--coverage", "--test", "INFRA-01")
        report = [
            sys.executable,
            "scripts/coverage.py",
            "--data-dir",
            str(self.dir.relative_to(ROOT)),
            "--scope",
        ]
        done = subprocess.run(
            report + ["tb/infra/sat_counter.sv"], cwd=ROOT, capture_output=True, text=True
        )
        match = re.search(r"sat_counter\.sv: (\d+) of (\d+) lines", done.stdout)
        self.assertTrue(match, done.stdout + done.stderr)
        self.assertEqual(match.group(1), match.group(2))
        self.assertNotIn("sat_counter_tb", done.stdout)
        strict = subprocess.run(
            [*report, "tb/infra/sat_counter.sv", "--minimum", "100.1"],
            cwd=ROOT,
            capture_output=True,
            text=True,
        )
        self.assertEqual((done.returncode, strict.returncode), (0, 1))
        empty = subprocess.run(report + ["docs"], cwd=ROOT, capture_output=True, text=True)
        self.assertIn("No coverable lines", empty.stdout)
        self.assertNotIn("%", empty.stdout)
        unbuilt = subprocess.run(report + ["tb/infra"], cwd=ROOT, capture_output=True, text=True)
        self.assertIn("No coverage points: tb/infra/bad_bench_tb.sv", unbuilt.stdout)


class InstructionCheckTest(unittest.TestCase):
    def check(self, isa):
        with tempfile.TemporaryDirectory() as folder:
            source, image = Path(folder) / "mul.c", Path(folder) / "mul.o"
            source.write_text("unsigned f(unsigned a, unsigned b) { return a * b + 1; }\n")
            subprocess.run(
                [
                    RISCV_PREFIX + "gcc",
                    f"-march={isa}",
                    "-mabi=ilp32",
                    "-Os",
                    "-c",
                    str(source),
                    "-o",
                    str(image),
                ],
                check=True,
            )
            return subprocess.run(
                [
                    sys.executable,
                    "scripts/check_rv32i.py",
                    str(image),
                    "--objdump",
                    RISCV_PREFIX + "objdump",
                ],
                cwd=ROOT,
                capture_output=True,
                text=True,
            )

    def test_rv32i_code_is_accepted(self):
        self.assertEqual(self.check("rv32i").returncode, 0)

    def test_multiply_is_rejected(self):
        done = self.check("rv32im")
        self.assertEqual(done.returncode, 1)
        self.assertIn("'mul' is not supported", done.stderr)

    def test_compressed_code_is_rejected(self):
        done = self.check("rv32ic")
        self.assertEqual(done.returncode, 1)
        self.assertIn("'c.", done.stderr)


class ReportCheckTest(unittest.TestCase):
    """The numbers below are invented. Only their layout follows Vivado's reports."""

    TIMING = """
    WNS(ns)  TNS(ns)  TNS Failing Endpoints  TNS Total Endpoints  WHS(ns)  THS(ns)  ...  WPWS(ns)
    -------  -------  ---------------------  -------------------  -------  -------       --------
      {setup}    0.000    0    100    0.050    0.000    0    100    4.500    0.000    0    50

 There are 0 register/latch pins with no clock.
 There are 0 pins that are not constrained for maximum delay.
clk_100mhz        {{0.000 5.000}}      10.000          100.000
  clk_unbuffered  {{0.000 10.000}}     20.000          50.000
"""
    UTILIZATION = """
| Slice LUTs                 | {luts} |     0 |          0 |     20800 |
| Slice Registers            | 1000 |     0 |          0 |     41600 |
| Block RAM Tile    |   17 |     0 |          0 |        50 |
"""

    def check(self, setup="1.500", luts=2000, cdc="CDC Report\nCDC-3  Info  1", log="INFO: ok"):
        with tempfile.TemporaryDirectory() as folder:
            for name, text in (
                ("timing_summary.rpt", self.TIMING.format(setup=setup)),
                ("utilization.rpt", self.UTILIZATION.format(luts=luts)),
                ("cdc.rpt", cdc),
                ("vivado.log", log),
            ):
                (Path(folder) / name).write_text(text)
            done = subprocess.run(
                [sys.executable, "scripts/check_reports.py", "--dir", folder],
                cwd=ROOT,
                capture_output=True,
                text=True,
            )
        return [line for line in done.stdout.splitlines() if line.startswith("AC-")], done

    def test_good_reports_pass(self):
        lines, done = self.check()
        self.assertEqual(lines, ["AC-6: pass", "AC-7: pass", "AC-8: pass"], done.stdout)
        self.assertEqual(done.returncode, 0)

    def test_each_criterion_can_fail(self):
        self.assertIn("AC-6: FAIL", self.check(setup="-0.001")[0])
        self.assertIn("AC-7: FAIL", self.check(cdc="CDC Report\nCDC-1  Critical  1")[0])
        self.assertIn("AC-7: FAIL", self.check(log="CRITICAL WARNING: [x] y")[0])
        self.assertIn("AC-8: FAIL", self.check(luts=5201)[0])

    def test_missing_reports_fail(self):
        with tempfile.TemporaryDirectory() as folder:
            done = subprocess.run(
                [sys.executable, "scripts/check_reports.py", "--dir", folder],
                cwd=ROOT,
                capture_output=True,
                text=True,
            )
        self.assertEqual(done.returncode, 1)
        self.assertEqual(done.stdout.count("FAIL"), 3)


class RouteCheckTest(unittest.TestCase):
    """Invented numbers in the layout of nextpnr's reports."""

    def check(self, fmax=55.0, final=55.0, luts=2500, log="Info: Hold-fix: no hold violations"):
        report = {
            "fmax": {"clk": {"achieved": fmax, "constraint": 50}},
            "utilization": {
                "SLICE_LUTX": {"used": luts},
                "SLICE_FFX": {"used": 960},
                "RAMB36E1": {"used": 17},
                "RAMB18E1": {"used": 1},
            },
        }
        log += f"\nInfo: Max frequency for clock 'clk': {final:.2f} MHz (PASS at 50.00 MHz)\n"
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "seed1.json").write_text(json.dumps(report))
            (Path(folder) / "seed1.log").write_text(log)
            return subprocess.run(
                [sys.executable, "scripts/check_route.py", "--dir", folder],
                cwd=ROOT,
                capture_output=True,
                text=True,
            )

    def test_last_hold_repair_summary(self):
        header = "Info: Hold-fix: 1 detour(s) + 0 feedthrough buffer(s) total; "
        fixed = header + "0 hold violation(s) remain."
        failed = header + "10 hold violation(s) remain."
        self.assertEqual(self.check(log=fixed).returncode, 0)
        self.assertEqual(self.check(log=fixed + "\n" + failed).returncode, 1)
        self.assertEqual(self.check(log="").returncode, 1)

    def test_good_result_passes(self):
        done = self.check()
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertIn("PASS  seed 1: 55.0 MHz, 2500 LUTs, 960 flip-flops, 17.5 block", done.stdout)

    def test_each_target_can_fail(self):
        for problem, values in (
            ("slower than 50 MHz", {"fmax": 49.9}),
            ("slower than 50 MHz", {"final": 49.9}),
            ("hold time violated", {"log": "Info: Hold-fix: 3 violations"}),
            ("too many LUTs", {"luts": 5201}),
        ):
            with self.subTest(values):
                done = self.check(**values)
                self.assertEqual(done.returncode, 1)
                self.assertIn(problem, done.stdout)

    def test_missing_results_are_an_error(self):
        with tempfile.TemporaryDirectory() as folder:
            done = subprocess.run(
                [sys.executable, "scripts/check_route.py", "--dir", folder],
                cwd=ROOT,
                capture_output=True,
                text=True,
            )
        self.assertEqual(done.returncode, 2)


if __name__ == "__main__":
    unittest.main(verbosity=2)
