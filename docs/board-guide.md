# Basys 3 bring-up

The target is the Digilent Basys 3, XC7A35T-1CPG236C. The project owner previously
used Vivado and the board with the baseline. The archive contains no vendor reports
or physical measurements for these images. Recheck every image independently.

## Quick test with the hardware archive

Place `rv32-hardware.zip` beside the checkout and run these commands from its root.
Install openFPGALoader once. Disconnect external Pmods, set JP1 to JTAG, select USB
power, connect the programming USB port with a data cable and turn the board on.
Use switch 7 down for the monitor. These commands program volatile configuration RAM.

```bash
mkdir -p build/release
unzip ../rv32-hardware.zip -d build/release
(cd build/release && shasum -a 256 -c SHA256SUMS)
brew install openfpgaloader
make programs
make program BITSTREAM=build/release/fpga/baseline50/basys3_top.bit
ls /dev/cu.usbserial-*
```

Use the serial channel ending in `1`. Set `PORT` to the observed path. With only
one board attached, the following selects it. Open 115200 baud, 8N1, no flow control.
Press the center reset button, then type `h` and press Return.

```bash
PORT=$(ls /dev/cu.usbserial-*1 | head -1)
screen "$PORT" 115200
```

Expect `rv32-soc monitor, h for help`. Run `r 10003000` to check the
system ID `52563332`. Write `w 10001008 ff` followed by `w 10001004 a5`
to light the low LEDs in pattern A5. Leave screen with Ctrl-A then backslash and
confirm. Flip switch 7 up and press reset to enter the UART loader.

```bash
scripts/board.py --port "$PORT" test --repeat 10
scripts/board.py --port "$PORT" load build/fw/apps/buttons.bin --listen 25
```

During the 25-second window press and release each directional button. The UART
should report both edges, with the corresponding high LED following the debounced
state. This exercises GPIO, periodic timer interrupts, WFI and the serial driver.
Press reset before starting the next loader command. Use `load build/fw/apps/blink.bin`
to see the low eight LEDs count. Save the terminal output and one photo showing the
board, switches and display. Record the bitstream digest and the source revision.

For the five-stage 25 MHz image, repeat the programming step with
`BITSTREAM=build/release/fpga/pipeline25/basys3_top.bit` and run
`scripts/board.py --port "$PORT" test --pipeline --repeat 10`. This omits only
the cycle-table check specific to the baseline. With switch 7 down, reset into the
monitor and use `scripts/board.py --port "$PORT" clock --nominal 25000000`.
The pipeline has its own performance gate. Running it at 25 MHz cannot close P4.

For the 40 MHz late bypass build, program
`BITSTREAM=build/release/fpga/bypass40/basys3_top.bit`. Repeat the same pipeline
tests with `clock --nominal 40000000`. The 40 MHz run passed the open-source
clock model after one hold detour. The nominal UART rate remains 115200.

### Simulation before programming

Run `make firmware25 firmware40 wrapper40`. The normal-speed benches set the
clock register and baud divisor for each image. The [25 MHz](evidence/expansion/hello25.txt)
and [40 MHz](evidence/expansion/hello40.txt) UART logs were captured in simulation.
Six longer test cases retain a scaled 1.8432 MHz configuration to speed execution.
The separate wrapper benches use a behavioral clock generator and GPIO pads.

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
make route PROGRAM=monitor SEEDS=1   # writes build/route/basys3_top.bit
make route-pipe25 PROGRAM=monitor SEEDS=1
make wrapper40 route-bypass40 SEEDS=1
make program BITSTREAM=build/route/basys3_top.bit
```

### Evidence from Vivado

Save as evidence in `docs/evidence/vivado/`: `timing_summary.rpt`, `critical_paths.rpt`,
`utilization.rpt`, `utilization_hierarchical.rpt`, `cdc.rpt`, `methodology.rpt`, `drc.rpt`, and the commit.

For the five-stage 50 MHz Vivado run use `make bitstream PROGRAM=monitor PIPE5=1`
or `make vivado PIPE5=1` after transferring the images. Save each configuration's
reports before the next run replaces them. The vendor script has not been exercised
on the new pipeline. Only use a build after timing and design-rule review.

## 2. Program the board

```bash
brew install openfpgaloader          # on the Mac
make program                         # until power-off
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

Use only pictures of this design running on the board.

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
