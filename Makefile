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
	@echo "make test       run the regression suite, or one test with TEST=<id>"
	@echo "make coverage   run the regression and report line coverage of rtl/"
	@echo "make selftest   check that the test tools detect deliberate faults"
	@echo "make demo-fail  show one deliberate failure; this command must fail"
	@echo "make check      run doctor, lint, selftest and test"
	@echo "make clean      delete build/"

.PHONY: check
check: doctor lint selftest test
	@echo "All checks passed"

.PHONY: doctor
doctor:
	@VERILATOR="$(VERILATOR)" RISCV_PREFIX="$(RISCV_PREFIX)" PYTHON="$(PYTHON)" scripts/doctor.sh

# ---- Simulation -------------------------------------------------------------

RUN_TESTS := VERILATOR="$(VERILATOR)" $(PYTHON) scripts/run_tests.py

.PHONY: lint
lint:
	@$(RUN_TESTS) --lint-only --build-dir build/lint

.PHONY: test
test:
	@$(RUN_TESTS) $(if $(TEST),--test $(TEST))

.PHONY: coverage
coverage:
	@rm -rf build/coverage
	@$(RUN_TESTS) --coverage --build-dir build/coverage
	@VERILATOR_COVERAGE="$(VERILATOR)_coverage" $(PYTHON) scripts/coverage.py

.PHONY: selftest
selftest:
	@VERILATOR="$(VERILATOR)" VERILATOR_COVERAGE="$(VERILATOR)_coverage" \
	  $(PYTHON) scripts/test_scripts.py

# Runs a design with an injected bug, so a non-zero exit is the correct result.
.PHONY: demo-fail
demo-fail:
	@$(RUN_TESTS) --manifest tb/infra/fault_tests.json --test FAULT-MISMATCH \
	  --build-dir build/demo-fail

.PHONY: clean
clean:
	rm -rf build
