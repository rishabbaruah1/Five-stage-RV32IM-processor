#!/usr/bin/env python3
"""Talk to the board over its serial port: load programs, run tests, measure.

  board.py load build/fw/apps/hello.bin    load and start a program
  board.py test --repeat 10                run all system tests (AC-10)
  board.py clock                           measure the system clock (AC-9)
  board.py soak                            one hour of echoed data (AC-11)
  board.py boots                           count start messages (AC-12)

Switch 7 must be on for load, test and soak, so that reset starts the boot
loader. `make sim-board` offers the same port without a board. Everything
measured there describes the simulation, not the hardware.

Works on macOS and Linux with the Python standard library only.
"""

import argparse
import json
import os
import random
import select
import socket
import struct
import sys
import termios
import time
import tty
import zlib
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIRMWARE = ROOT / "build/fw"

IMAGE_BASE = 0x80002000
MARKER = b"RV32"
LOADER_BANNER = b"rv32-soc loader\r\n"
MONITOR_BANNER = b"rv32-soc monitor, h for help\r\n> "
REPLIES = {b"K": "ok", b"L": "bad length or entry address", b"C": "wrong checksum", b"T": "timeout"}

# Programs from fw/tests that report their own result
SELF_CHECKING = [
    "startup",
    "memory",
    "faults",
    "stack_overflow",
    "registers",
    "ticks",
    "sleep",
    "uart_polled",
    "uart_interrupt",
    "interrupts",
    "code_in_ram",
    "cycles",
]


class BoardError(Exception):
    pass


class Port:
    def __init__(self, path, slowdown=1.0):
        self.slowdown = slowdown
        self.fd = os.open(path, os.O_RDWR | os.O_NOCTTY | os.O_NONBLOCK)
        tty.setraw(self.fd)
        mode = termios.tcgetattr(self.fd)
        mode[2] |= termios.CLOCAL | termios.CREAD
        mode[2] &= ~(termios.CSTOPB | termios.CRTSCTS)
        mode[4] = mode[5] = termios.B115200
        termios.tcsetattr(self.fd, termios.TCSANOW, mode)
        self.discard()

    def discard(self):
        termios.tcflush(self.fd, termios.TCIFLUSH)

    def write(self, data):
        while data:
            select.select([], [self.fd], [])
            data = data[os.write(self.fd, data) :]

    def read(self, limit, timeout):
        """Return up to limit bytes, or fewer if the time runs out."""
        deadline = time.monotonic() + timeout * self.slowdown
        data = b""
        while len(data) < limit:
            left = deadline - time.monotonic()
            if left <= 0 or not select.select([self.fd], [], [], left)[0]:
                break
            data += os.read(self.fd, limit - len(data))
        return data

    def read_until(self, end, timeout):
        """Return everything up to and including end."""
        deadline = time.monotonic() + timeout * self.slowdown
        data = b""
        while not data.endswith(end):
            byte = self.read(1, max(0.0, deadline - time.monotonic()) / self.slowdown)
            if not byte:
                raise BoardError(f"expected {end!r}, received {data[-200:]!r}")
            data += byte
        return data

    def send_break(self):
        termios.tcdrain(self.fd)
        termios.tcsendbreak(self.fd, 0)


# ---- Boot loader -------------------------------------------------------------


def frame(payload, length=None, crc_error=0):
    header = struct.pack("<II", len(payload) if length is None else length, IMAGE_BASE)
    return MARKER + header + payload + struct.pack("<I", zlib.crc32(header + payload) ^ crc_error)


def find_loader(port):
    """The loader refuses an empty frame with a letter, whatever it did before."""
    port.write(frame(b""))
    port.read_until(b"L", 1.0)


def load(port, path):
    image = path.read_bytes()
    port.write(frame(image))
    reply = port.read(1, 5.0 + len(image) / 11520)
    if reply != b"K":
        raise BoardError(f"loading {path.name}: {REPLIES.get(reply, reply)}")


# ---- System tests --------------------------------------------------------------


def expect(got, want):
    if got != want:
        raise BoardError(f"received {got!r:.80}, want {want!r:.80}")


def check_loader(port):
    payload = bytes(range(64))
    port.write(frame(payload, crc_error=1))
    expect(port.read(1, 1.0), b"C")
    port.write(frame(b"", length=0xE004))
    expect(port.read(1, 1.0), b"L")


def check_program(name):
    def run(port):
        load(port, FIRMWARE / f"tests/{name}.bin")
        line = port.read_until(b"\r\n", 30.0).decode(errors="replace").strip()
        if not line.startswith(f"PASS {name} "):
            raise BoardError(line)
        port.read_until(LOADER_BANNER, 1.0)

    return run


def check_hello(port):
    load(port, FIRMWARE / "apps/hello.bin")
    port.read_until(b"Hello from RV32I\r\nClock: ", 1.0)
    port.read_until(b" Hz\r\n", 1.0)
    port.read_until(LOADER_BANNER, 1.0)


def check_selftest(port):
    load(port, FIRMWARE / "apps/selftest.bin")
    port.read_until(b"Self-test passed\r\n", 5.0)
    port.read_until(LOADER_BANNER, 1.0)


def check_crash(port):
    load(port, FIRMWARE / "tests/crash.bin")
    port.read_until(b"Exception: mcause=00000007 mepc=", 1.0)
    port.read_until(b" mtval=00002000\r\n", 1.0)
    port.read_until(LOADER_BANNER, 1.0)


def monitor_command(port, command):
    """Return the answer without the echoed command and the next prompt."""
    port.write(command + b"\r")
    port.read_until(command + b"\r\n", 1.0)
    return port.read_until(b"> ", 2.0)[:-2].strip()


def check_monitor(port):
    load(port, FIRMWARE / "apps/monitor.bin")
    port.read_until(MONITOR_BANNER, 1.0)
    expect(monitor_command(port, b"w 80008000 deadbeef"), b"")
    expect(monitor_command(port, b"r 80008000"), b"80008000: deadbeef")
    expect(monitor_command(port, b"r 0"), b"fault cause=5 address=00000000")
    expect(monitor_command(port, b"r 10003000"), b"10003000: 52563332")
    port.write(b"q\r")
    port.read_until(LOADER_BANNER, 1.0)


def echo_report(port):
    line = port.read_until(b"\r\n", 3.0) + port.read_until(b"\r\n", 1.0)
    fields = dict(field.split(b"=") for field in line.split())
    return int(fields[b"echoed"]), int(fields[b"dropped"]), int(fields[b"uart_errors"], 16)


def check_echo(port):
    load(port, FIRMWARE / "apps/echo.bin")
    port.read_until(b"Echo\r\n", 1.0)
    data = random.Random(1).randbytes(300)
    port.write(data)
    expect(port.read(len(data), 2.0), data)
    expect(echo_report(port), (len(data), 0, 0))
    port.send_break()


SYSTEM_TESTS = (
    [("loader", check_loader)]
    + [(name, check_program(name)) for name in SELF_CHECKING]
    + [
        ("hello", check_hello),
        ("selftest", check_selftest),
        ("crash", check_crash),
        ("monitor", check_monitor),
        ("echo", check_echo),
    ]
)


def command_test(port, args):
    failures, runs = 0, []
    for number in range(1, args.repeat + 1):
        for name, test in SYSTEM_TESTS:
            if name == "cycles" and getattr(args, "pipeline", False):
                continue  # this image checks the exact baseline cycle table
            if args.only and name not in args.only:
                continue
            try:
                port.discard()
                find_loader(port)
                test(port)
                if name == "echo" and not args.no_break:
                    port.read_until(LOADER_BANNER, 3.0)
                result = "PASS"
            except BoardError as error:
                result = f"FAIL {error}"
                failures += 1
            print(f"run {number}  {name:15} {result}", flush=True)
            runs.append({"run": number, "test": name, "result": result})
            if result != "PASS" and sys.stdin.isatty():
                input("Press the reset button, then Enter. ")
    print(f"{len(runs) - failures} of {len(runs)} passed")
    return bool(runs) and failures == 0, {
        "repeat": args.repeat,
        "pipeline": getattr(args, "pipeline", False),
        "results": runs,
    }


# ---- Clock measurement (AC-9) ----------------------------------------------------

NTP_EPOCH = 2208988800  # seconds from 1900 to 1970


def network_time_offset(server):
    """Return (offset of this computer's clock, uncertainty) in seconds."""

    def ntp(seconds):
        whole = int(seconds)
        return struct.pack(">II", whole + NTP_EPOCH, int((seconds - whole) * 2**32))

    def unix(raw):
        whole, fraction = struct.unpack(">II", raw)
        return whole - NTP_EPOCH + fraction / 2**32

    best = None
    for _ in range(8):
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
            sock.settimeout(2.0)
            try:
                sent = time.time()
                sock.sendto(b"\x23" + bytes(39) + ntp(sent), (server, 123))
                answer = sock.recv(48)
                received = time.time()
            except OSError:
                continue
        server_in, server_out = unix(answer[32:40]), unix(answer[40:48])
        delay = (received - sent) - (server_out - server_in)
        offset = ((server_in - sent) + (server_out - received)) / 2
        if best is None or delay < best[1]:
            best = (offset, delay)
    if best is None:
        raise BoardError(f"no answer from the time server {server}")
    return best[0], best[1] / 2


def read_board_time(port, samples=20):
    """Return (network time, MTIME, uncertainty) of the fastest of several exchanges."""
    exchanges = []
    for _ in range(samples):
        before = time.time()
        ticks = int(monitor_command(port, b"t"), 16)
        after = time.time()
        exchanges.append((after - before, (before + after) / 2, ticks))
    round_trip, middle, ticks = min(exchanges)
    return middle, ticks, round_trip / 2, exchanges


def command_clock(port, args):
    port.write(b"\r")
    port.read_until(b"> ", 2.0)
    points = []
    for index in range(2):
        if index:
            print(f"Waiting {args.seconds} s")
            time.sleep(args.seconds)
        offset, offset_error = network_time_offset(args.ntp)
        middle, ticks, port_error, raw = read_board_time(port)
        points.append(
            {
                "time": middle + offset,
                "ticks": ticks,
                "error": port_error + offset_error,
                "clock_offset": offset,
                "clock_offset_error": offset_error,
                "raw": raw,
            }
        )
    elapsed = points[1]["time"] - points[0]["time"]
    frequency = (points[1]["ticks"] - points[0]["ticks"]) / elapsed
    error_ppm = (frequency / args.nominal - 1) * 1e6
    bound_ppm = (points[0]["error"] + points[1]["error"]) / elapsed * 1e6
    passed = abs(error_ppm) + bound_ppm <= args.limit_ppm
    print(
        f"{frequency:.0f} Hz over {elapsed:.1f} s: {error_ppm:+.1f} ppm, "
        f"uncertainty {bound_ppm:.1f} ppm, limit {args.limit_ppm} ppm"
    )
    return passed, {
        "frequency_hz": frequency,
        "elapsed_s": elapsed,
        "error_ppm": error_ppm,
        "uncertainty_ppm": bound_ppm,
        "points": points,
    }


# ---- Soak test (AC-11) -------------------------------------------------------------

BLOCK = 64


def command_soak(port, args):
    find_loader(port)
    load(port, FIRMWARE / "apps/echo.bin")
    port.read_until(b"Echo\r\n", 1.0)
    source = random.Random(args.seed)
    sent = received = mismatched = timeouts = 0
    start = time.monotonic()
    next_note = start + 60
    while time.monotonic() - start < args.seconds:
        block = source.randbytes(BLOCK)
        port.write(block)
        answer = port.read(BLOCK, 1.0)
        sent += BLOCK
        received += len(answer)
        mismatched += sum(a != b for a, b in zip(answer, block))
        if len(answer) < BLOCK:
            timeouts += 1
            time.sleep(0.1)
            port.discard()
        if time.monotonic() >= next_note:
            next_note += 60
            print(
                f"{time.monotonic() - start:6.0f} s  {sent} bytes sent, {mismatched} wrong, "
                f"{timeouts} timeouts",
                flush=True,
            )
    elapsed = time.monotonic() - start
    try:
        echoed, dropped, uart_errors = echo_report(port)
    except BoardError:
        # The report was discarded with a late block. The run has failed, but its log still counts.
        echoed = dropped = uart_errors = None
    port.send_break()
    record = {
        "seconds": elapsed,
        "baud": 115200,
        "seed": args.seed,
        "bytes_sent": sent,
        "bytes_received": received,
        "mismatched_bytes": mismatched,
        "block_timeouts": timeouts,
        "board_echoed": echoed,
        "board_dropped": dropped,
        "board_uart_error_flags": uart_errors,
    }
    for name, value in record.items():
        print(f"{name}: {value}")
    passed = (
        received == sent == echoed
        and mismatched == 0
        and timeouts == 0
        and dropped == 0
        and uart_errors == 0
    )
    return passed, record


# ---- Start messages (AC-12) -----------------------------------------------------------


def command_boots(port, args):
    print(
        f"Waiting for {args.count} start messages. Press reset, or configure the FPGA again, "
        "after each one."
    )
    times = []
    while len(times) < args.count:
        port.read_until(args.message.encode(), args.wait)
        times.append(round(time.monotonic(), 3))
        print(f"{len(times)} of {args.count}", flush=True)
    return True, {"count": len(times), "message": args.message, "times": times}


# ---- Command line -----------------------------------------------------------------------


def command_load(port, args):
    find_loader(port)
    load(port, args.program)
    print(f"Started {args.program.name}. Output for {args.listen} s:")
    print(port.read(10**6, args.listen).decode(errors="replace"))
    return True, None


def default_port():
    # The Basys 3 has a two-channel FTDI chip; the serial port is the second channel.
    ports = sorted([*Path("/dev").glob("cu.usbserial-*1"), *Path("/dev").glob("ttyUSB*")])
    if not ports:
        raise BoardError("no serial port found, name one with --port")
    return str(ports[-1])


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("--port", help="default: the Basys 3, if one is connected")
    parser.add_argument(
        "--slowdown",
        type=float,
        default=1.0,
        help="multiply all waiting times, for a slow simulation",
    )
    commands = parser.add_subparsers(dest="command", required=True)
    sub = commands.add_parser("load")
    sub.set_defaults(run=command_load)
    sub.add_argument("program", type=Path)
    sub.add_argument("--listen", type=float, default=2.0, metavar="SECONDS")
    sub = commands.add_parser("test")
    sub.set_defaults(run=command_test)
    sub.add_argument("--pipeline", action="store_true", help="omit baseline cycle assertions")
    sub.add_argument("--repeat", type=int, default=1)
    sub.add_argument("--only", nargs="+", metavar="NAME")
    sub.add_argument(
        "--no-break", action="store_true", help="the port cannot send a break, as in simulation"
    )
    sub = commands.add_parser("clock")
    sub.set_defaults(run=command_clock)
    sub.add_argument("--seconds", type=int, default=600)
    sub.add_argument("--nominal", type=float, default=50e6, metavar="HZ")
    sub.add_argument("--limit-ppm", type=float, default=200)
    sub.add_argument("--ntp", default="pool.ntp.org", metavar="SERVER")
    sub = commands.add_parser("soak")
    sub.set_defaults(run=command_soak)
    sub.add_argument("--seconds", type=int, default=3600)
    sub.add_argument("--seed", type=int, default=1)
    sub = commands.add_parser("boots")
    sub.set_defaults(run=command_boots)
    sub.add_argument("--count", type=int, default=20)
    sub.add_argument("--message", default="rv32-soc")
    sub.add_argument("--wait", type=float, default=120, help="seconds between two messages")
    args = parser.parse_args()

    try:
        path = args.port or default_port()
        port = Port(path, args.slowdown)
        passed, record = args.run(port, args)
    except (BoardError, OSError) as error:
        print(f"Error: {error}", file=sys.stderr)
        return 1
    if record is not None:
        now = datetime.now(timezone.utc)
        log = ROOT / f"build/board/{args.command}-{now:%Y%m%dT%H%M%SZ}.json"
        log.parent.mkdir(parents=True, exist_ok=True)
        log.write_text(
            json.dumps(
                {
                    "command": args.command,
                    "port": path,
                    "passed": passed,
                    "finished_utc": now.isoformat(timespec="seconds"),
                    **record,
                },
                indent=1,
            )
            + "\n"
        )
        print(f"{'Passed' if passed else 'FAILED'}. Log: {log.relative_to(ROOT)}")
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
