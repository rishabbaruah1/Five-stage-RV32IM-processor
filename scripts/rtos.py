"""Run the same RTOS image on both full SoC simulations."""

import subprocess
from pathlib import Path

for mode in ("sim", "pipe"):
    result = subprocess.run(
        [f"build/{mode}/soc/sim", "+case=run", "+id=rtos", "+image=build/rtos/demo"],
        check=True,
        text=True,
        capture_output=True,
        timeout=90,
    )
    log = result.stdout
    Path(f"build/rtos/{mode}.txt").write_text(log)
    print(mode, log)
    if log.count("TB_RESULT id=rtos verdict=PASS checks=10 errors=0 ") != 1:
        raise SystemExit(f"{mode} failed")
