# Entry point for every build and test. Run `make help` for the targets.
# Kept to features of GNU Make 3.81, the version that ships with macOS.

include versions.env

PYTHON    ?= python3
VERILATOR ?= verilator

# Use the compiler from scripts/install_riscv_gcc.sh when it is there, otherwise
# the one on PATH. Tools are passed by name because Make 3.81 can ignore an
# exported PATH when it starts a simple command.
XPACK_BIN    := $(HOME)/tools/xpack-riscv-none-elf-gcc-$(RISCV_GCC_RELEASE)/bin/
RISCV_PREFIX ?= $(if $(wildcard $(XPACK_BIN)riscv-none-elf-gcc),$(XPACK_BIN),)riscv-none-elf-

.DEFAULT_GOAL := help

.PHONY: help
help:
	@echo "make doctor     check that the required tools are installed"
	@echo "make lint       check all SystemVerilog, warnings are errors"
	@echo "make test       run the regression suite, or one test or suite with TEST=<id>"
	@echo "make wave       save waveforms for one test or suite, with TEST=<id>"
	@echo "make official   run the 46 official RISC-V tests"
	@echo "make coverage   run the regression and report line coverage of rtl/"
	@echo "make selftest   check that the test tools detect deliberate faults"
	@echo "make demo-fail  show one deliberate failure; this command must fail"
	@echo "make fw         build the firmware toolchain check"
	@echo "make check      run doctor, lint, selftest, test and fw"
	@echo "make clean      delete build/"

.PHONY: check
check: doctor lint selftest test fw
	@echo "All checks passed"

.PHONY: doctor
doctor:
	@VERILATOR="$(VERILATOR)" RISCV_PREFIX="$(RISCV_PREFIX)" PYTHON="$(PYTHON)" scripts/doctor.sh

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
	@$(RUN_TESTS) --test I-ISA-01 > /dev/null   # builds the core simulator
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
	@VERILATOR_COVERAGE="$(VERILATOR)_coverage" $(PYTHON) scripts/coverage.py

.PHONY: selftest
selftest:
	@VERILATOR="$(VERILATOR)" VERILATOR_COVERAGE="$(VERILATOR)_coverage" \
	  RISCV_PREFIX="$(RISCV_PREFIX)" $(PYTHON) scripts/test_scripts.py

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

.PHONY: clean
clean:
	rm -rf build
