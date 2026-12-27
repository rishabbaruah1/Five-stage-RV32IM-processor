#!/bin/bash
# Reports whether this machine has the tools the project needs.
# A missing tool is a failure. A different version is only a warning, because
# Homebrew cannot easily install an older Verilator.
# Runs on the Bash 3.2 that ships with macOS.
cd "$(dirname "$0")/.." || exit 1
. ./versions.env

VERILATOR=${VERILATOR:-verilator}
RISCV_PREFIX=${RISCV_PREFIX:-riscv-none-elf-}
PYTHON=${PYTHON:-python3}

fails=0
warns=0
pass() { printf 'PASS  %s\n' "$1"; }
warn() { printf 'WARN  %s\n' "$1"; warns=$((warns + 1)); }
fail() { printf 'FAIL  %s\n' "$1"; fails=$((fails + 1)); }

check_version() { # name, installed version, pinned version, hint if missing
  if [ -z "$2" ]; then
    fail "$1 not found. $4"
  elif [ "$2" = "$3" ]; then
    pass "$1 $2"
  else
    warn "$1 is $2, the project pins $3"
  fi
}

if command -v sw_vers >/dev/null 2>&1; then
  echo "Machine: macOS $(sw_vers -productVersion) on $(uname -m)"
else
  echo "Machine: $(uname -s) on $(uname -m)"
fi

for tool in git make c++; do
  if command -v "$tool" >/dev/null 2>&1; then
    pass "$tool found"
  else
    fail "$tool not found. On macOS run: xcode-select --install"
  fi
done

if "$PYTHON" -c "import sys; sys.exit(sys.version_info < (3, $PYTHON_MIN_MINOR))" 2>/dev/null; then
  pass "$("$PYTHON" --version)"
else
  fail "Python 3.$PYTHON_MIN_MINOR or newer not found"
fi

check_version Verilator \
  "$("$VERILATOR" --version 2>/dev/null | awk '{print $2}')" \
  "$VERILATOR_VERSION" "On macOS run: brew install verilator"
check_version "RISC-V GCC" \
  "$("${RISCV_PREFIX}gcc" -dumpfullversion 2>/dev/null)" \
  "$RISCV_GCC_VERSION" "Run: scripts/install_riscv_gcc.sh"

echo "Environment: $fails failed, $warns warnings"
[ "$fails" -eq 0 ]
