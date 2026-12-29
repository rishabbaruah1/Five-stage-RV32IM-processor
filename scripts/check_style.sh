#!/bin/bash
# Checks formatting and common mistakes in every language of the project, and
# that links between the documents work. Changes nothing.
#
# Needs: pip install -r requirements-dev.txt, scripts/install_verible.sh, ShellCheck.
# Runs on the Bash 3.2 that ships with macOS.
cd "$(dirname "$0")/.." || exit 1
. ./versions.env

VERIBLE_LINT=${VERIBLE_LINT:-$HOME/tools/verible-$VERIBLE_VERSION/bin/verible-verilog-lint}
PYTHON=${PYTHON:-python3}

failed=0
check() { # name, command...
  local name=$1 output
  shift
  if output=$("$@" 2>&1); then
    echo "PASS  $name"
  else
    printf 'FAIL  %s\n%s\n' "$name" "$output"
    failed=1
  fi
}

# The file list comes from Git, so generated files are never checked.
list() { git ls-files -- "$@"; }

# shellcheck disable=SC2317,SC2329  # called through check
no_stray_whitespace() {
  # Prints matches and fails if there are any.
  ! git grep -nIE '[[:blank:]]+$' -- . ':!*.csv' ':!docs/evidence'
}

# shellcheck disable=SC2317,SC2329  # called through check
executable_scripts() {
  # A file is executable exactly if it starts with #!.
  local mode file want bad=0
  while read -r mode _ _ file; do
    if [ "$(head -c 2 "$file" | tr -d '\0')" = '#!' ]; then want=100755; else want=100644; fi
    if [ "$mode" != "$want" ]; then echo "$file: mode $mode, expected $want"; bad=1; fi
  done < <(git ls-files --stage)
  return "$bad"
}

check "whitespace"            no_stray_whitespace
check "executable bits"       executable_scripts
check "Python, ruff check"    ruff check scripts
check "Python, ruff format"   ruff format --check scripts
# shellcheck disable=SC2046
check "C, clang-format"       clang-format --dry-run --Werror $(list 'fw/*.c' 'fw/*.h' 'tb/*.cpp')
# shellcheck disable=SC2046
check "shell, ShellCheck"     shellcheck --external-sources $(list '*.sh')
# broken_syntax_tb.sv has a deliberate error, and unisim_models.sv holds several modules.
# shellcheck disable=SC2046
check "SystemVerilog, Verible" "$VERIBLE_LINT" --rules_config=.verible-lint.rules \
  $(list '*.sv' ':!tb/infra/broken_syntax_tb.sv' ':!tb/fpga/unisim_models.sv')
check "workflows, actionlint" actionlint
check "links in documents"    "$PYTHON" scripts/check_links.py
exit $failed
