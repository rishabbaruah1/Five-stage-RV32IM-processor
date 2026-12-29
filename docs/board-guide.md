# Board guide

How to build the bitstream, run the design on a Basys 3 and collect the evidence for AC-6 to AC-12.

**None of these steps has been run on a board or in Vivado yet.** The Vivado script was only checked for syntax
with mocked commands, and the board tool was only used with the simulated SoC. The open-source build in section 1
has been run and gives a complete bitstream, which no FPGA has loaded so far.

## 1. Build the bitstream

Needs Vivado 2025.2 on a supported x86-64 Linux or Windows machine. `rtl/`, `fpga/` and `scripts/` are used
as they are. The RISC-V compiler is needed only for the memory contents, which can come from the Mac:

```bash
make fpga-images PROGRAM=monitor     # Mac: writes boot.mem and program.mem to build/fpga
                                     # copy build/fpga to the Vivado machine
make vivado                          # Vivado machine: synthesis, routing, reports, checks
```

`make bitstream` does both on one machine. The last lines come from `scripts/check_reports.py`, which
compares the reports with AC-6, AC-7 and AC-8. If timing fails, the script deletes the bitstream.

To run the built-in self-test on the synthesized netlist in Vivado's simulator:

```bash
make bitstream PROGRAM=selftest
make netlist-sim
```

### Without Vivado

On x86-64 Linux, open-source tools also build a bitstream. It is enough for a first try on the board, but AC-6 to
AC-8 still need Vivado's reports.

```bash
scripts/install_open_fpga.sh         # once
make route PROGRAM=monitor           # writes build/route/basys3_top.bit
make program BITSTREAM=build/route/basys3_top.bit
```

### Evidence from Vivado

Save as evidence in `docs/evidence/vivado/`: `timing_summary.rpt`, `critical_paths.rpt`,
`utilization.rpt`, `utilization_hierarchical.rpt`, `cdc.rpt`, `methodology.rpt`, `drc.rpt`, and the commit.

**Before buying a board**, AC-6 to AC-8 should pass here. This step needs no hardware.

## 2. Program the board

```bash
brew install openfpgaloader          # on the Mac
make program                         # until power-off
make flash                           # permanent, needs jumper JP1 on QSPI
```

| Part | Use |
| --- | --- |
| Center button | Reset |
| Switch 7 | On: reset starts the boot loader. Off: reset starts the program in the bitstream |
| LEDs 0 to 11 | GPIO outputs |
| USB connector | Power, programming and serial port |

With switch 7 off, open the serial port at 115,200 baud. The monitor prints
`rv32-soc monitor, h for help`.

```bash
ls /dev/cu.usbserial-*               # the Basys 3 shows two; the serial port is the second
screen /dev/cu.usbserial-XXXX1 115200
```

If nothing appears, check that the DONE LED is lit, then that `make program` reported no error, then the
other of the two ports.

## 3. Run the tests

Turn switch 7 on and press reset. `board.py` finds the port or takes `--port`.

| Criterion | Command | Time |
| --- | --- | --- |
| Quick check | `scripts/board.py test` | Under 1 minute |
| AC-10 | `scripts/board.py test --repeat 10` | A few minutes |
| AC-11 | `scripts/board.py soak` | 1 hour |
| AC-9 | Switch 7 off, reset, then `scripts/board.py clock` with the monitor running | 10 minutes |
| AC-12, reset | `scripts/board.py boots`, then press reset 20 times | Manual |
| AC-12, configuration | `scripts/board.py boots`, then run `make program` 20 times from another terminal | Manual |

Each command writes a JSON log to `build/board/`. Copy it to `docs/evidence/hardware/` together with the
commit of the bitstream, whether it passed or not.

Without a computer, build with `PROGRAM=selftest`: LED 11 lights when the test is finished, and LEDs 0 to 7
show the number of failures.

`blink` and `buttons` are checked by eye: LEDs 0 to 7 count 8 times per second, and each button press prints
one line.

## 4. Photos and video for the README

These replace the placeholders. Use only pictures of this design running on the board.

| Picture | How |
| --- | --- |
| Board running `blink` | Photo from above, LEDs lit, center button and switch 7 visible |
| Video of 10 to 15 seconds | Load `blink`, then press buttons with `buttons` running |
| UART output | Screenshot of the terminal with the monitor's start message and an `i` command |
| Chip layout | In Vivado: `open_checkpoint build/fpga/post_route.dcp`, then a screenshot of the Device view |

Save them in `docs/evidence/hardware/`, or `docs/evidence/vivado/` for the layout, with the commit of the
bitstream.

## 5. If a test fails on the board but not in simulation

1. Run `scripts/board.py test --only NAME` a few times. Is it repeatable?
2. Load the monitor and read registers of the peripheral with `r ADDRESS`.
3. Check `cdc.rpt` and `methodology.rpt` again. Crossing and constraint problems do not show in simulation.
4. Run the netlist simulation. If it also fails, synthesis and simulation read the RTL differently.
