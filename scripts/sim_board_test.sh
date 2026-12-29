#!/bin/bash
# Runs `board.py test` against the simulated board, the same way it will run against
# a real one: programs go through the serial port and the boot loader.
#
#   sim_board_test.sh SIMULATOR [board.py test options]
set -euo pipefail
cd "$(dirname "$0")/.."

simulator=$1
shift
log=$(mktemp "${TMPDIR:-/tmp}/sim_board.XXXXXX")
"$simulator" +loader > "$log" &
board=$!
trap 'kill "$board" 2>/dev/null; rm -f "$log"' EXIT

port=
for _ in $(seq 50); do
  port=$(awk '/^Serial port:/ {print $3}' "$log")
  [ -n "$port" ] && break
  sleep 0.1
done
[ -n "$port" ] || { echo "The simulated board did not start" >&2; exit 1; }

# The simulation is much slower than the board, so every waiting time is multiplied.
"${PYTHON:-python3}" scripts/board.py --port "$port" --slowdown 200 test --no-break "$@"
