# Pictures and videos

Nothing here shows a physical board, because the design has not run on one yet.

| File | Shows | Source |
| --- | --- | --- |
| `soc-block-diagram.svg`, `pipeline-datapath.svg` | Structure of the design | Drawn by `scripts/media/diagrams.py` |
| `tests-by-area.svg`, `injected-bugs.svg`, `cycles-per-instruction.svg` | Simulation results | Data in `docs/evidence/simulation/release/` |
| `timing-steps.svg`, `fpga-size.svg` | Clock and size after place and route with nextpnr | `docs/evidence/route/` |
| `luts-by-module.svg` | Size estimate from Yosys | `docs/evidence/estimates/size.json` |
| `pipeline.gif` | The core running `tb/core/demo/pipeline.S` | `data/pipeline-trace.csv`, sampled from the simulation |
| `serial-session.gif` | Boot loader, monitor and `blink` | `data/serial-session.json`, recorded from `make sim-board` |
| `overview.mp4` | All of the above, 100 seconds, no sound | The same data |
| `social-preview.png` | Picture for the repository's social preview | Fixed text, see the results in the README |

The recorded session ran at a simulated clock of 1.8432 MHz instead of 50 MHz, so that the simulation keeps
up with typing. The value is visible in the output of the `i` command.

## Making them again

```bash
make media                       # draw everything from the saved data
```

The charts need only Python. The animations also need ffmpeg and
`pip install cairosvg pillow`. To replace the saved data with a new simulation:

```bash
make test TEST=S-SOC
make media-trace
fpga/estimate.sh                 # needs Yosys and sv2v
scripts/media/collect.py
make build/sim_board_1843200/sim && scripts/media/record.py
```
