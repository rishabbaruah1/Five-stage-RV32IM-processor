# Evidence

Each artifact records the Git commit it was produced from, the exact command, the tool versions and one
label:

| Label | Meaning | Folder |
| --- | --- | --- |
| Simulated | Produced by a named simulation run | `simulation/` |
| Routed with nextpnr | Placed and routed with open-source tools. Not a Vivado result | `route/` |
| Estimated | From synthesis, before placement | `estimates/` |
| Tool-reported | Taken from a saved Vivado report | `vivado/` |
| Physically measured | Observed on the board, with the method stated | `hardware/` |

An artifact is always committed after the code it describes, so it names an earlier commit. Raw trace
files are too large for Git; waveform images are committed with the command that recreates them.

[`simulation/release/`](simulation/release/README.md) describes the current state. The `phase-` folders are the
history of the project and are not updated.

Vivado and physical-board runs have been completed, but their reports and measurements are not included in this
repository. The [`board guide`](../board-guide.md) describes the evidence to save under `vivado/` and `hardware/`.
