"""Require a self-checking mismatch for each pipeline mutation."""

import csv
import json
import subprocess
import sys
from pathlib import Path

mutations = [
    ("muldiv", "op_i[1] ? a_i : '1", "op_i[1] ? a_i : '0", "P-EX-02"),
    ("rv32_pipe", "|| (flush && dec.fence_i)", "|| 1'b0", "P-EX-03"),
    ("rv32_pipe", "if (rd_we && rs != 0", "if (1'b0 && rd_we && rs != 0", "P-EX-01"),
]
base = Path("build/pipe")
for number, (module, old, new, test) in enumerate(mutations, 1):
    out = Path("build") / f"mutant-{number}"
    out.mkdir(exist_ok=True, parents=True)
    manifest = json.loads((base / "tests.json").read_text())
    path = Path("rtl/pipe") / f"{module}.sv"
    text = path.read_text()
    if text.count(old) != 1:
        sys.exit(f"Mutation no longer matches {path}")
    (out / path.name).write_text(text.replace(old, new))
    sources = manifest["benches"]["core"]["sources"]
    sources[sources.index(str(path))] = str(out / path.name)
    (out / "tests.json").write_text(json.dumps(manifest))
    result = subprocess.run(
        [
            sys.executable,
            "scripts/run_tests.py",
            "--manifest",
            out / "tests.json",
            "--build-dir",
            out,
            "--test",
            test,
            "--max-timeout",
            "10",
        ],
        capture_output=True,
        text=True,
    )
    with (out / "results.csv").open() as f:
        row = next(csv.DictReader(f))
    if result.returncode != 1 or row["status"] != "FAIL" or "MISMATCH" not in row["detail"]:
        sys.exit(f"{module} escaped {test}: {result.stdout}")
    print(f"{module}: {test} caught {old} -> {new}: {row['detail']}", flush=True)
