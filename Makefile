# Entry point for every build and test. Run `make help` for the targets.
# Kept to features of GNU Make 3.81, the version that ships with macOS.

include versions.env

PYTHON    ?= python3
VERILATOR ?= verilator

# Application for sim-board and for the bitstream: a name from fw/apps
PROGRAM   ?= monitor

# Use the compiler from scripts/install_riscv_gcc.sh when it is there, otherwise
# the one on PATH. Tools are passed by name because Make 3.81 can ignore an
# exported PATH when it starts a simple command.
XPACK_BIN    := $(HOME)/tools/xpack-riscv-none-elf-gcc-$(RISCV_GCC_RELEASE)/bin/
RISCV_PREFIX ?= $(if $(wildcard $(XPACK_BIN)riscv-none-elf-gcc),$(XPACK_BIN),)riscv-none-elf-

.DEFAULT_GOAL := help

.PHONY: help
help:
	@echo "Simulation"
	@echo "  make check        run doctor, lint, selftest, test and fw"
	@echo "  make doctor       check that the required tools are installed"
	@echo "  make lint         check all SystemVerilog, warnings are errors"
	@echo "  make test         run the regression, or one test or suite with TEST=<id>"
	@echo "  make wave         save waveforms for one test or suite, with TEST=<id>"
	@echo "  make coverage     run the regression and report line coverage of rtl/"
	@echo "  make official     run the 46 official RISC-V tests"
	@echo "  make gate-sim     run the system tests on the synthesized netlist"
	@echo "  make inject-bugs  check that the regression catches 10 deliberate RTL bugs"
	@echo "  make style        check formatting, scripts and links (needs requirements-dev.txt)"
	@echo "  make selftest     check that the test tools detect deliberate faults"
	@echo "  make demo-fail    show one deliberate failure; this command must fail"
	@echo "  make board-test   run scripts/board.py against the simulated board"
	@echo "  make sim-board    run PROGRAM=<app> on a simulated board with a serial port"
	@echo "Firmware and FPGA"
	@echo "  make fw           build the boot ROM, applications and firmware tests"
	@echo "  make bitstream    build the bitstream with PROGRAM=<app> (needs Vivado)"
	@echo "  make route        place and route with open-source tools, and check the timing"
	@echo "  make netlist-sim  run the self-test on the synthesized netlist (needs Vivado)"
	@echo "  make program      load the bitstream into the FPGA; make flash keeps it"
	@echo "  scripts/board.py  load programs, test and measure a board"
	@echo "  make media        draw the pictures and videos in docs/media"
	@echo "Pipeline and physical design"
	@echo "  make pipe         five-stage IM regression"
	@echo "  make pipe-official pipe-coverage pipe-mutations"
	@echo "  make differential bypass-verify   Spike and bypass checks"
	@echo "  make formal storage-proof          local SAT proofs"
	@echo "  make bench bench-long bench-bypass  CoreMark experiments"
	@echo "  make rtos         run FreeRTOS on both cores"
	@echo "  make route-pipe25 route-bypass40 SEEDS=1"
	@echo "  make asic-core asic-soc            SKY130 implementation and checks"
	@echo "  make clean        delete build/"

.PHONY: check
check: doctor lint selftest test fw
	@echo "All checks passed"

.PHONY: doctor
doctor:
	@VERILATOR="$(VERILATOR)" RISCV_PREFIX="$(RISCV_PREFIX)" PYTHON="$(PYTHON)" scripts/doctor.sh

.PHONY: style
style:
	@PYTHON="$(PYTHON)" scripts/check_style.sh

# ---- Simulation -------------------------------------------------------------

RUN_TESTS := VERILATOR="$(VERILATOR)" $(PYTHON) scripts/run_tests.py

.PHONY: lint
lint:
	@$(RUN_TESTS) --lint-only --build-dir build/lint

# Firmware programs: applications, system tests and the boot ROM
FW_APPS   := $(patsubst fw/apps/%.c,build/fw/apps/%,$(wildcard fw/apps/*.c))
FW_TESTS  := $(patsubst fw/tests/%.c,build/fw/tests/%,$(filter-out %/test.c,$(wildcard fw/tests/*.c)))
FW_LIB    := $(patsubst fw/lib/%,build/fw/lib/%.o,$(filter-out fw/lib/start.S,$(wildcard fw/lib/*.c fw/lib/*.S)))
FW_BOOT   := $(addprefix build/fw/,boot/start.S.o boot/main.c.o lib/uart.c.o lib/print.c.o \
               lib/timer.c.o lib/trap.c.o lib/crc32.c.o)
FW_CHECK  := build/fw/toolchain_check/toolchain_check
FW_IMAGES := $(FW_APPS) $(FW_TESTS)

# Programs that run on the core testbench, one .S file each
CORE_PROGRAMS := $(patsubst tb/core/%.S,build/programs/%.hex,$(wildcard tb/core/isa/*.S tb/core/trap/*.S))

.PHONY: programs
programs: $(CORE_PROGRAMS) build/fw/boot/boot.hex $(FW_IMAGES:=.hex) $(FW_IMAGES:=.bin)

build/programs/%.elf: tb/core/%.S tb/core/test_macros.h tb/core/test.ld
	@mkdir -p $(dir $@)
	@$(RISCV_PREFIX)gcc $(FW_CFLAGS) $(FW_LDFLAGS) -Itb/core -T tb/core/test.ld $< -o $@

build/%.hex: build/%.bin scripts/bin2hex.py
	@$(PYTHON) scripts/bin2hex.py $< $@

# Keep the .elf files: they are needed to disassemble a failing program.
.SECONDARY:

.PHONY: test
test: programs
	@$(RUN_TESTS) $(if $(TEST),--test $(TEST))

# The official RISC-V tests. Run scripts/install_official.sh once first.
ACT_DIR ?= $(HOME)/tools/riscv-arch-test-$(ACT_VERSION)
SAIL    ?= $(HOME)/tools/sail-riscv-$(SAIL_VERSION)/bin/sail_riscv_sim

.PHONY: official
official: programs
	@$(RUN_TESTS) --test I-ISA-01 --build-dir build/official > /dev/null   # builds the simulator
	@SAIL="$(SAIL)" RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/run_official.py \
	  --suite "$(ACT_DIR)"

.PHONY: wave
wave: programs
	@test -n "$(TEST)" || { echo "Usage: make wave TEST=U-RF-04"; exit 2; }
	@$(RUN_TESTS) --test $(TEST) --wave --build-dir build/wave; \
	  status=$$?; ls build/wave/$(TEST)*.vcd; exit $$status

.PHONY: coverage
coverage: programs
	@rm -rf build/coverage
	@$(RUN_TESTS) --coverage --build-dir build/coverage
	@VERILATOR_COVERAGE="$(VERILATOR)_coverage" $(PYTHON) scripts/coverage.py --minimum 95

# Takes 2 to 5 minutes for each of the 10 bugs.
.PHONY: inject-bugs
inject-bugs: programs
	@VERILATOR="$(VERILATOR)" $(PYTHON) scripts/inject_bugs.py

# Runs a program on a simulated board with a serial port. LOADER=1 turns switch 7
# on. SIM_CLK_HZ=50000000 matches the real board but runs far below real time.
SIM_CLK_HZ ?= 1843200
SIM_BOARD  := build/sim_board_$(SIM_CLK_HZ)/sim

$(SIM_BOARD): $(shell cat rtl/soc.f) tb/lib/tb_pkg.sv tb/lib/uart_model.sv tb/soc/sim_board.sv \
              tb/soc/serial_port.cpp
	@mkdir -p $(dir $@)
	@$(VERILATOR) --binary -Wall --timescale 1ns/1ps -O3 --Mdir $(dir $@) -o sim \
	  --top-module sim_board -GCLK_HZ=$(SIM_CLK_HZ) $(filter-out %reset_sync.sv,$^) > $(dir $@)build.log \
	  || { cat $(dir $@)build.log; exit 1; }

.PHONY: sim-board
sim-board: programs $(SIM_BOARD)
	@$(SIM_BOARD) $(if $(LOADER),+loader,+image=build/fw/apps/$(PROGRAM).hex)

# Runs scripts/board.py against the simulated board, at the clock rate of the real one.
.PHONY: board-test
board-test: programs
	@$(MAKE) --no-print-directory build/sim_board_50000000/sim SIM_CLK_HZ=50000000
	@PYTHON="$(PYTHON)" scripts/sim_board_test.sh build/sim_board_50000000/sim

# Pictures and videos in docs/media. The charts need only Python; the videos also
# need cairosvg, Pillow and ffmpeg. See docs/media/README.md.
.PHONY: media media-trace
media:
	$(PYTHON) scripts/media/diagrams.py
	$(PYTHON) scripts/media/charts.py
	$(PYTHON) scripts/media/animate.py

media-trace: build/programs/demo/pipeline.hex
	@mkdir -p build/media
	@$(RUN_TESTS) --test I-ISA-01 --wave --build-dir build/wave > /dev/null
	@build/wave/core/sim +id=demo +image=$< +wave=build/media/pipeline.vcd | grep TB_RESULT
	@$(RISCV_PREFIX)objdump -d build/programs/demo/pipeline.elf > build/media/pipeline.dis

# The system tests on the netlist from Yosys. Needs scripts/install_open_fpga.sh once.
.PHONY: gate-sim
gate-sim: programs
	@VERILATOR="$(VERILATOR)" $(PYTHON) scripts/gate_sim.py $(if $(TEST),--test $(TEST))

.PHONY: selftest
selftest:
	@VERILATOR="$(VERILATOR)" VERILATOR_COVERAGE="$(VERILATOR)_coverage" \
	  RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/test_scripts.py
	@$(PYTHON) scripts/test_board.py

# Runs a design with an injected bug, so a non-zero exit is the correct result.
.PHONY: demo-fail
demo-fail:
	@$(RUN_TESTS) --manifest tb/infra/fault_tests.json --test FAULT-MISMATCH \
	  --build-dir build/demo-fail

# ---- Firmware ---------------------------------------------------------------

FW_CFLAGS := -march=rv32i_zicsr_zifencei -mabi=ilp32 -mstrict-align \
             -std=c11 -Os -g -Wall -Wextra -Werror -ffreestanding
# Code and data share one RAM and there is no memory protection, so a segment
# that is both writable and executable is expected.
FW_LDFLAGS := -nostdlib -Wl,--no-warn-rwx-segments
FW_LIBS   := -Wl,--gc-sections -lgcc
FW_CC     := $(RISCV_PREFIX)gcc $(FW_CFLAGS) -ffunction-sections -fdata-sections -MMD -Ifw/lib

# Byte offset of a program inside the RAM, see fw/lib/soc.ld
IMAGE_OFFSET := 0x2000

.PHONY: fw
fw: build/fw/boot/boot.hex $(FW_IMAGES:=.hex) $(FW_IMAGES:=.bin) $(FW_CHECK).elf
	@$(PYTHON) scripts/check_rv32i.py --objdump $(RISCV_PREFIX)objdump $(filter %.elf,$^) \
	  build/fw/boot/boot.elf $(FW_IMAGES:=.elf)
	@$(RISCV_PREFIX)size build/fw/boot/boot.elf $(FW_APPS:=.elf)

build/fw/%.o: fw/%
	@mkdir -p $(dir $@)
	@$(FW_CC) -c $< -o $@

$(FW_APPS:=.elf): build/fw/%.elf: build/fw/%.c.o build/fw/lib/start.S.o $(FW_LIB) fw/lib/soc.ld
	@$(RISCV_PREFIX)gcc $(FW_CFLAGS) $(FW_LDFLAGS) -T fw/lib/soc.ld $(filter %.o,$^) $(FW_LIBS) -o $@

$(FW_TESTS:=.elf): build/fw/%.elf: build/fw/%.c.o build/fw/tests/test.c.o build/fw/lib/start.S.o \
                                   $(FW_LIB) fw/lib/soc.ld
	@$(RISCV_PREFIX)gcc $(FW_CFLAGS) $(FW_LDFLAGS) -T fw/lib/soc.ld $(filter %.o,$^) $(FW_LIBS) -o $@

$(FW_IMAGES:=.hex): %.hex: %.bin scripts/bin2hex.py
	@$(PYTHON) scripts/bin2hex.py $< $@ --offset $(IMAGE_OFFSET)

build/fw/boot/boot.elf: $(FW_BOOT) fw/boot/boot.ld
	@$(RISCV_PREFIX)gcc $(FW_CFLAGS) $(FW_LDFLAGS) -T fw/boot/boot.ld $(FW_BOOT) $(FW_LIBS) -o $@

$(FW_CHECK).elf: build/fw/toolchain_check/start.S.o build/fw/toolchain_check/main.c.o \
                 fw/toolchain_check/link.ld
	@$(RISCV_PREFIX)gcc $(FW_CFLAGS) $(FW_LDFLAGS) -T fw/toolchain_check/link.ld \
	  $(filter %.o,$^) $(FW_LIBS) -o $@

build/%.bin: build/%.elf
	@$(RISCV_PREFIX)objcopy -O binary $< $@

-include $(wildcard build/fw/*/*.d)

# ---- FPGA (Basys 3) ---------------------------------------------------------

VIVADO         ?= vivado
OPENFPGALOADER ?= openFPGALoader
BITSTREAM      := build/fpga/basys3_top.bit

# Memory contents for the bitstream. A Vivado machine without the RISC-V compiler
# can use a copy of build/fpga from another machine.
.PHONY: fpga-images
fpga-images: build/fw/boot/boot.hex build/fw/apps/$(PROGRAM).hex
	@mkdir -p build/fpga
	@cp build/fw/boot/boot.hex build/fpga/boot.mem
	@cp build/fw/apps/$(PROGRAM).hex build/fpga/program.mem
	@echo "The bitstream will start $(PROGRAM)"

.PHONY: vivado
vivado:
	cd build/fpga && $(VIVADO) -mode batch -nojournal -log vivado.log \
	  -source ../../fpga/basys3/build.tcl
	$(PYTHON) scripts/check_reports.py

.PHONY: bitstream
bitstream: fpga-images
	$(MAKE) vivado

# Place and route without Vivado. Needs scripts/install_open_fpga.sh once.
SEEDS ?= 1 2 3 4 5
.PHONY: route
route: fpga-images
	@fpga/basys3/route.sh $(SEEDS)
	@$(PYTHON) scripts/check_route.py

.PHONY: netlist-sim
netlist-sim:
	cd build/fpga && $(VIVADO) -mode batch -nojournal -log netlist_vivado.log \
	  -source ../../fpga/basys3/netlist_sim.tcl
	@grep "TB_RESULT .* verdict=PASS" build/fpga/netlist_sim.log

.PHONY: program flash
program:   # until power-off
	$(OPENFPGALOADER) -b basys3 $(BITSTREAM)
flash:     # permanent; needs the mode jumper JP1 on QSPI
	$(OPENFPGALOADER) -b basys3 -f $(BITSTREAM)

.PHONY: clean
clean:
	rm -rf build

.PHONY: formal
formal:
	@mkdir -p build/formal
	sv2v -DRISCV_FORMAL_XLEN=32 -DRISCV_FORMAL_ILEN=32 rtl/common/rv32_pkg.sv \
	  rtl/core/alu.sv rtl/core/decoder.sv formal/spec/*.v formal/alu_miter.sv > build/formal/miter.v
	yosys -l build/formal/proof.log -p 'read_verilog -sv build/formal/miter.v; prep -top alu_miter -flatten; sat -verify -prove ok 1 -show-inputs'

.PHONY: pipe pipe-official compare-sims differential bench asic
pipe: programs
	RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/pipe.py pipe $(if $(TEST),--test $(TEST))

pipe-official: programs
	RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/pipe.py pipe --test I-ISA-01
	SAIL="$(SAIL)" RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/run_official.py --pipe --suite "$(ACT_DIR)"

compare-sims: programs
	$(RUN_TESTS) --test I-ISA-01 --build-dir build/ref
	@for mode in plain ic cache pipe; do \
	  RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/pipe.py $$mode --test I-ISA-01 || exit 1; \
	done

differential: compare-sims
	RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/differential.py

bench: compare-sims
	RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) benchmarks/run.py

asic:
	NUM_CORES=3 asic/run.sh

.PHONY: route-pipe
route-pipe: fpga-images
	PIPE5=1 fpga/basys3/route.sh $(SEEDS)
	$(PYTHON) scripts/check_route.py --dir build/route-pipe

.PHONY: rtos pipe-coverage
rtos: programs
	RISCV_PREFIX="$(RISCV_PREFIX)" fw/rtos/build.sh
	$(RUN_TESTS) --test S-SOC-01
	RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/pipe.py pipe --test S-SOC-01
	$(PYTHON) scripts/rtos.py

pipe-coverage: programs
	@rm -rf build/pipe-coverage
	RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/pipe.py pipe --coverage --test I-ISA --test I-TRAP --test P-EX
	VERILATOR_COVERAGE="$(VERILATOR)_coverage" $(PYTHON) scripts/coverage.py --data-dir build/pipe-coverage --scope rtl/pipe --minimum 90

.PHONY: route-pipe25
route-pipe25: fpga-images
	PIPE5=1 PIPE25=1 fpga/basys3/route.sh $(SEEDS)
	$(PYTHON) scripts/check_route.py --dir build/route-pipe25 --target 25

.PHONY: pipe-mutations bench-long
pipe-mutations: programs
	RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/pipe.py pipe --test P-EX
	$(PYTHON) scripts/pipe_mutations.py

bench-long: compare-sims
	RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) benchmarks/run.py --long

.PHONY: asic-soc asic-sim
asic-sim: programs
	$(PYTHON) asic/sim.py

asic-soc: asic-sim
	NUM_CORES=6 asic/soc.sh all
	ECO_THREADS=4 asic/resize.sh soc_top
	$(PYTHON) asic/check.py build/soc-resized soc_top

.PHONY: asic-core
asic-core: asic
	asic/resize.sh
	$(PYTHON) asic/check.py build/resized rv32_core

.PHONY: storage-proof
storage-proof:
	@mkdir -p build/formal
	sv2v rtl/common/rv32_pkg.sv rtl/core/regfile.sv rtl/pipe/word_cache.sv \
	  formal/storage_miter.sv > build/formal/storage.v
	yosys -l build/formal/storage.log -p 'read_verilog -sv build/formal/storage.v; prep -top storage_miter -flatten; memory_map; opt; sat -seq 2 -prove-skip 1 -verify -prove ok 1 -show-inputs'

.PHONY: route-bypass bench-bypass
route-bypass: fpga-images
	PIPE5=1 RELAX_BYPASS=1 fpga/basys3/route.sh $(SEEDS)
	$(PYTHON) scripts/check_route.py --dir build/route-pipe-relaxed

bench-bypass: programs
	RELAX_BYPASS=1 RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/pipe.py pipe --test I-ISA-01
	RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) benchmarks/run.py --bypass

.PHONY: route-bypass40 wrapper40
wrapper40: programs
	PIPE40=1 RELAX_BYPASS=1 RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/pipe.py pipe --test S-BRD

route-bypass40: fpga-images
	PIPE5=1 PIPE40=1 RELAX_BYPASS=1 fpga/basys3/route.sh $(SEEDS)
	$(PYTHON) scripts/check_route.py --dir build/route-pipe40-relaxed --target 40

.PHONY: bypass-verify
bypass-verify: programs
	RELAX_BYPASS=1 RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/pipe.py pipe --test I-ISA-01
	SAIL="$(SAIL)" RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/run_official.py --bypass --suite "$(ACT_DIR)"
	RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/differential.py --bypass

.PHONY: firmware25 firmware40
firmware25: programs
	PIPE25=1 RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/pipe.py pipe --test S-SOC

firmware40: programs
	PIPE40=1 RELAX_BYPASS=1 RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/pipe.py pipe --test S-SOC
