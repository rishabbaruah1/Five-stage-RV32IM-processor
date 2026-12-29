# Place and route with open-source tools

- **Label:** Routed with nextpnr. **Not a Vivado result and not evidence for AC-6 to AC-8.**
- **Commit:** `e184fff`
- **Command:** `make route`, which runs five placement seeds
- **Tools:** Yosys from OSS CAD Suite 2026-12-01, sv2v 0.0.13, nextpnr `c5fc24d`, Project X-Ray data `61b0b32`
- **Machine:** Ubuntu 24.04, x86-64
- **Date:** December 28, 2026

## Result

Target part XC7A35T-1CPG236C, 50 MHz, program `monitor` in RAM ([data](summary.json)):

| Seed | Highest clock | Hold time | LUTs | Flip-flops | Block RAM tiles |
| --- | --- | --- | --- | --- | --- |
| 1 | 53.2 MHz | Met | 2,582 | 966 | 17 |
| 2 | 55.0 MHz | Met | 2,538 | 966 | 17 |
| 3 | 51.2 MHz | Met | 2,547 | 966 | 17 |
| 4 | 54.9 MHz | Met | 2,544 | 966 | 17 |
| 5 | 55.2 MHz | Met | 2,575 | 966 | 17 |

The RTL before the timing fixes reached 39.6 to 41.9 MHz ([data](before-timing-fixes.json)).
[timing-steps.json](timing-steps.json) has five seeds for each change.
[Timing closure](../../phase-reviews/phase-7.md#timing-closure) explains them.

## How far to trust the timing

- The delays come from Project X-Ray and are scaled to Vivado's slow corner for this die and speed grade. According to
  the [calibration notes](https://github.com/openXC7/nextpnr/tree/main/himbaechel/uarch/xilinx/gen/timing-cal), they
  steer place and route and are not meant for sign-off.
- Vivado places and routes differently, so its result can be better or worse.
- nextpnr ignores the false path to the reset synchronizer and analyzes it as an ordinary path. That is the strict side.
- Input and output pins have no timing requirement, as in the Vivado constraints.

The run also writes a complete bitstream, `build/route/basys3_top.bit`. No FPGA has loaded it yet.
