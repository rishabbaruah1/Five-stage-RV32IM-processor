#!/usr/bin/env python3
"""Record a session with the simulated board for the terminal video.

Starts the simulation with switch 7 on, loads the monitor and then `blink` with
the boot loader, and saves everything that appears on the serial port and the
LEDs, with the time it appeared. Nothing in the recording is edited or typed in.

  make programs build/sim_board_1843200/sim && scripts/media/record.py
"""

import json
import os
import pty
import re
import subprocess
import sys
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
from board import FIRMWARE, Port, find_loader, load  # noqa: E402

SIMULATOR = ROOT / "build/sim_board_1843200/sim"
TARGET = ROOT / "docs/media/data/serial-session.json"
KEY_DELAY = 0.09  # seconds between two typed characters
COMMANDS = ["i", "r 80002000 8", "w 10001004 a5", "w 10001004 5000005a", "r 0", "q"]


def main():
    events = []
    start = time.monotonic()

    def note(kind, data):
        events.append({"t": round(time.monotonic() - start, 3), "kind": kind, "data": data})

    # A terminal as standard output makes the simulator print each line at once.
    reader, writer = pty.openpty()
    board = subprocess.Popen([str(SIMULATOR), "+loader"], stdout=writer, cwd=ROOT)
    found = threading.Event()
    port_name = []

    def watch_simulator():
        with os.fdopen(reader, errors="replace") as output:
            try:
                for line in output:
                    if match := re.search(r"Serial port: (\S+)", line):
                        port_name.append(match[1])
                        found.set()
                    elif match := re.search(r"LEDs: ([01]{4}) ([01]{8})", line):
                        note("leds", match[1] + match[2])
            except OSError:
                pass  # the simulator has ended

    threading.Thread(target=watch_simulator, daemon=True).start()
    try:
        found.wait(10)
        port = Port(port_name[0], slowdown=5)

        def listen(seconds):
            end = time.monotonic() + seconds
            while time.monotonic() < end:
                if data := port.read(1, 0.01):
                    note("serial", data.decode("latin-1"))

        def send_program(name):
            note("host", f"load {name}.bin")
            find_loader(port)
            load(port, FIRMWARE / f"apps/{name}.bin")

        listen(1.5)
        send_program("monitor")
        listen(1.5)
        for command in COMMANDS:
            for key in command + "\r":
                port.write(key.encode())
                listen(KEY_DELAY)
            listen(1.4)
        send_program("blink")
        listen(4)
    finally:
        board.terminate()
    TARGET.write_text(json.dumps(events, separators=(",", ":")) + "\n")
    print(f"{len(events)} events in {events[-1]['t']} s")


if __name__ == "__main__":
    main()
