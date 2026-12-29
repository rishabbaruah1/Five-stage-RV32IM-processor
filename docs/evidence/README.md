# Evidence

The original phase records use the following categories.

| Label | Meaning | Folder |
| --- | --- | --- |
| Simulated | Produced by a named simulation run | `simulation/` |
| Routed with nextpnr | Placed and routed with open-source tools. Not a Vivado result | `route/` |
| Estimated | From synthesis, before placement | `estimates/` |
| Tool-reported | Taken from a saved Vivado report | `vivado/` |
| Physically measured | Observed on the board, with the method stated | `hardware/` |

The [Linux clean checkout](expansion/clean-check.txt) ran `make check` from
a clone of the Git bundle at `c26de20027a9`. All 225 tests passed with
117,772 comparisons. Firmware checking examined 12,004 instructions across 21
programs. The [same clone](expansion/clean-pipeline.txt) passed 88 five-stage
cases and 54 official programs with `make pipe` and `make pipe-official`. The
regression CSVs include the commit and clean-tree flag on every row.

The [expansion results](expansion) include development runs from working trees.
CSV commit and clean flags record their original state. Treat a dirty run as evidence
from development, not exact reproduction from the listed commit alone. The
[measurement protocol](../measurements.md) describes the comparisons. The
[SKY130 records](sky130) contain extracted estimates and layout checks.

[`simulation/release/`](simulation/release/README.md) describes the original baseline. The `phase-` folders are the
history of the project and are not updated.

Vivado and physical-board runs have been completed, but their reports and measurements are not included in this
repository. The [`board guide`](../board-guide.md) describes the evidence to save under `vivado/` and `hardware/`.
