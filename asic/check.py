"""Check the routed database, timing margins and stream verification together."""

import hashlib
import json
import re
import sys
from pathlib import Path

import klayout.db as db

root = Path(sys.argv[1])
top = sys.argv[2]
suffix = Path("sky130hd") / top / "base"
logs, reports, results = (root / folder / suffix for folder in ("logs", "reports", "results"))
metrics = json.loads((logs / "6_report.json").read_text())
sta = (reports / "6_finish.rpt").read_text()
stream = results / "6_final.gds"
layout = db.Layout()
layout.read(str(stream))
cell = layout.top_cell()
print(top, "bounds (um)", cell.dbbox())
print("GDS SHA256", hashlib.sha256(stream.read_bytes()).hexdigest())
checks = {"top cell": cell.name == top and not cell.dbbox().empty()}
for kind in ("setup", "hold"):
    margin = metrics[f"finish__timing__{kind}__ws"]
    print(kind, "slack (ns)", margin)
    checks[kind] = margin >= 0
# The integer violation count can round small negative margins down to zero.
for kind in ("slew", "capacitance"):
    match = re.search(rf"finish max_{kind}_check_slack\s+-+\s+([-+0-9.eE]+)", sta)
    if not match:
        raise ValueError(f"Missing {kind} check")
    margin = float(match[1])
    print(kind, "slack", margin)
    checks[kind] = margin >= 0
if (root / "resize.log").exists():
    drt = (root / "resize.log").read_text()
    checks["routing"] = re.findall(r"Number of violations = (\d+)", drt)[-1] == "0"
    checks["antenna"] = "Found 0 net violations" in drt and "Found 0 pin violations" in drt
else:
    drt = json.loads((logs / "5_2_route.json").read_text())
    checks["routing"] = drt["detailedroute__route__drc_errors"] == 0
    ant = (logs / "5_2_route.log").read_text()
    checks["antenna"] = "Found 0 net violations" in ant and "Found 0 pin violations" in ant
checks["deck DRC"] = int((reports / "6_drc_count.rpt").read_text()) == 0
checks["LVS"] = "Congratulations! Netlists match." in (logs / "6_lvs.log").read_text()
for path in (results / "6_lvs.lvsdb", reports / "6_drc.lyrdb"):
    checks[path.name] = path.stat().st_size > 0 and path.stat().st_mtime >= stream.stat().st_mtime
for name, passed in checks.items():
    print("PASS" if passed else "FAIL", name)
sys.exit(0 if all(checks.values()) else 1)
