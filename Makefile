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
	@echo "make clean      delete build/"

.PHONY: doctor
doctor:
	@VERILATOR="$(VERILATOR)" RISCV_PREFIX="$(RISCV_PREFIX)" PYTHON="$(PYTHON)" scripts/doctor.sh

.PHONY: clean
clean:
	rm -rf build
