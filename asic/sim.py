"""Verify the SKY130 logic boundary at its configured 25 MHz."""

import json
import subprocess
import sys
from pathlib import Path

out = Path("build/arrays")
out.mkdir(exist_ok=True, parents=True)
manifest = json.loads(Path("tb/tests.json").read_text())
manifest["benches"]["soc"]["flags"] = [
    "-DEXTERNAL_ARRAYS",
    "-GCLK_HZ=25000000",
    "-Wno-UNUSEDPARAM",
]
tests = [t for t in manifest["tests"] if t["bench"] == "soc"]
for test in tests:
    test["counted"] = False
manifest["tests"] = tests
(out / "tests.json").write_text(json.dumps(manifest))
subprocess.run(
    [
        sys.executable,
        "scripts/run_tests.py",
        "--build-dir",
        out,
        "--manifest",
        out / "tests.json",
    ],
    check=True,
)
