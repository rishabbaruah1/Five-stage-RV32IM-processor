#!/usr/bin/env python3
"""Tests of board.py against a small fake board on a pseudo-terminal.

The tool decides whether a real board passes, so it must notice a board that
misbehaves. Each test makes the fake board wrong in one way.
"""

import argparse
import contextlib
import io
import os
import pty
import select
import struct
import tempfile
import threading
import time
import unittest
import zlib
from pathlib import Path
from unittest import mock

import board


class FakeBoard:
    """Speaks the loader protocol of docs/architecture.md, then runs `program`.

    program(image, send, receive) is called after each accepted frame.
    """

    def __init__(self, program=None, reply=None):
        self.program = program
        self.reply = reply  # sent instead of the correct answer to a good frame
        self.images = []
        self.host_end, self.board_end = pty.openpty()
        self.path = os.ttyname(self.board_end)
        self.stopped = threading.Event()
        self.thread = threading.Thread(target=self.run, daemon=True)

    def __enter__(self):
        self.port = board.Port(self.path)
        self.thread.start()
        return self.port

    def __exit__(self, *_):
        self.stopped.set()
        self.thread.join()
        for descriptor in (self.port.fd, self.host_end, self.board_end):
            os.close(descriptor)

    def send(self, data):
        os.write(self.host_end, data)

    def receive(self, count, timeout=None):
        """Return count bytes, or fewer after a pause or when the test ends."""
        data = b""
        last = time.monotonic()
        while len(data) < count and not self.stopped.is_set():
            if select.select([self.host_end], [], [], 0.01)[0]:
                data += os.read(self.host_end, count - len(data))
                last = time.monotonic()
            elif timeout is not None and time.monotonic() - last > timeout:
                break
        return data

    def run(self):
        while not self.stopped.is_set():
            window = b""
            while window != b"RV32" and not self.stopped.is_set():
                window = (window + self.receive(1))[-4:]
            header = self.receive(8)
            if len(header) < 8:
                return
            length, entry = struct.unpack("<II", header)
            if length == 0 or length % 4 or length > 0xE000 or entry != 0x80002000:
                self.send(b"L")
                continue
            payload = self.receive(length)
            checksum = struct.unpack("<I", self.receive(4))[0]
            if checksum != zlib.crc32(header + payload):
                self.send(b"C")
                continue
            self.send(self.reply or b"K")
            self.images.append(payload)
            if self.program:
                self.program(payload, self.send, self.receive)


def quietly(function, *args):
    """Call a command without its progress output."""
    with contextlib.redirect_stdout(io.StringIO()):
        return function(*args)


class LoaderTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.image = Path(folder.name) / "program.bin"
        self.image.write_bytes(bytes(range(256)) * 4)

    def test_frame_layout(self):
        self.assertEqual(
            board.frame(b"\x13\x00\x00\x00"),
            b"RV32"
            + b"\x04\x00\x00\x00"
            + b"\x00\x20\x00\x80"
            + b"\x13\x00\x00\x00"
            + struct.pack("<I", zlib.crc32(b"\x04\0\0\0\0\x20\0\x80\x13\0\0\0")),
        )

    def test_program_arrives_unchanged(self):
        fake = FakeBoard()
        with fake as port:
            board.find_loader(port)
            board.load(port, self.image)
        self.assertEqual(fake.images, [self.image.read_bytes()])

    def test_loader_errors_are_reported(self):
        for reply, meaning in ((b"C", "wrong checksum"), (b"T", "timeout"), (b"?", "b'?'")):
            with (
                self.subTest(reply),
                FakeBoard(reply=reply) as port,
                self.assertRaisesRegex(board.BoardError, meaning),
            ):
                board.load(port, self.image)

    def test_loader_check_accepts_only_the_right_refusals(self):
        with FakeBoard() as port:
            board.check_loader(port)
        # Every frame is now empty, so the first answer is L instead of C.
        with (
            FakeBoard() as port,
            mock.patch.object(board, "frame", return_value=b"RV32" + bytes(8)),
            self.assertRaisesRegex(board.BoardError, "received b'L', want b'C'"),
        ):
            board.check_loader(port)

    def test_silent_board_is_an_error(self):
        host_end, board_end = pty.openpty()
        self.addCleanup(os.close, host_end)
        self.addCleanup(os.close, board_end)
        port = board.Port(os.ttyname(board_end))
        self.addCleanup(os.close, port.fd)
        with self.assertRaisesRegex(board.BoardError, r"expected b'L', received b''"):
            port.read_until(b"L", 0.05)


class SystemTestTest(unittest.TestCase):
    """`board.py test` must pass a good program and fail a bad one."""

    def run_command(self, output):
        def program(_, send, __):
            send(output)

        args = argparse.Namespace(repeat=2, only=["startup"], no_break=False)
        with (
            FakeBoard(program) as port,
            tempfile.TemporaryDirectory() as folder,
            mock.patch.object(board, "FIRMWARE", Path(folder)),
            mock.patch("sys.stdin.isatty", return_value=False),
        ):
            (Path(folder) / "tests").mkdir()
            (Path(folder) / "tests/startup.bin").write_bytes(bytes(8))
            return quietly(board.command_test, port, args)

    def test_pass(self):
        passed, record = self.run_command(b"PASS startup checks=9\r\n" + board.LOADER_BANNER)
        self.assertTrue(passed)
        self.assertEqual([run["result"] for run in record["results"]], ["PASS", "PASS"])

    def test_failure_is_reported(self):
        passed, record = self.run_command(b"FAIL startup line=20\r\n" + board.LOADER_BANNER)
        self.assertFalse(passed)
        self.assertEqual(record["results"][0]["result"], "FAIL FAIL startup line=20")

    def test_verdict_of_another_program_is_not_accepted(self):
        passed, _ = self.run_command(b"PASS memory checks=9\r\n" + board.LOADER_BANNER)
        self.assertFalse(passed)

    def test_program_that_does_not_return_to_the_loader_fails(self):
        passed, record = self.run_command(b"PASS startup checks=9\r\n")
        self.assertFalse(passed)
        self.assertIn("expected", record["results"][0]["result"])


class ClockTest(unittest.TestCase):
    """AC-9: the measured error plus its uncertainty must stay within the limit."""

    def measure(self, frequency, error=0.0):
        elapsed = 600.0
        samples = [(0.0, 0, error, []), (elapsed, round(frequency * elapsed), error, [])]
        args = argparse.Namespace(seconds=0, nominal=50e6, limit_ppm=200, ntp="unused")
        with (
            mock.patch.object(board, "read_board_time", side_effect=samples),
            mock.patch.object(board, "network_time_offset", return_value=(0.0, 0.0)),
        ):
            return quietly(board.command_clock, mock.Mock(), args)

    def test_frequency_and_error(self):
        passed, record = self.measure(50_005_000)
        self.assertTrue(passed)
        self.assertAlmostEqual(record["error_ppm"], 100, places=3)

    def test_clock_outside_the_limit_fails(self):
        self.assertFalse(self.measure(50_010_500)[0])
        self.assertFalse(self.measure(49_989_500)[0])

    def test_uncertainty_counts_against_the_limit(self):
        self.assertTrue(self.measure(50_009_000)[0])  # 180 ppm
        self.assertFalse(self.measure(50_009_000, error=0.0075)[0])  # 180 + 25 ppm


class SoakTest(unittest.TestCase):
    """AC-11: no lost, wrong or late byte may go unnoticed."""

    def soak(self, spoil=lambda number, block: block, flags=0, report=True):
        silence = 1.3  # longer than the 1.1 s that the host spends on a late block

        def echo(_, send, receive):
            send(b"Echo\r\n")
            number = echoed = 0
            while block := receive(board.BLOCK, timeout=silence):
                answer = spoil(number, block)
                send(answer)
                echoed += len(answer)
                number += 1
            if report:
                send(b"\r\nechoed=%d dropped=0 uart_errors=%08x\r\n" % (echoed, flags))

        args = argparse.Namespace(seconds=0.1, seed=1)
        with (
            FakeBoard(echo) as port,
            tempfile.TemporaryDirectory() as folder,
            mock.patch.object(board, "FIRMWARE", Path(folder)),
        ):
            (Path(folder) / "apps").mkdir()
            (Path(folder) / "apps/echo.bin").write_bytes(bytes(8))
            return quietly(board.command_soak, port, args)

    def test_good_echo_passes(self):
        passed, record = self.soak()
        self.assertTrue(passed)
        self.assertGreater(record["bytes_sent"], 0)
        self.assertEqual(record["bytes_received"], record["bytes_sent"])

    def test_wrong_byte_fails(self):
        def flip(number, block):
            return bytes([block[0] ^ 1]) + block[1:] if number == 0 else block

        passed, record = self.soak(flip)
        self.assertFalse(passed)
        self.assertEqual(record["mismatched_bytes"], 1)

    def test_lost_byte_fails(self):
        passed, record = self.soak(lambda number, block: block[1:] if number == 0 else block)
        self.assertFalse(passed)
        self.assertEqual(record["block_timeouts"], 1)

    def test_missing_report_fails_but_keeps_the_record(self):
        passed, record = self.soak(report=False)
        self.assertFalse(passed)
        self.assertGreater(record["bytes_sent"], 0)
        self.assertIsNone(record["board_echoed"])

    def test_error_flag_of_the_board_fails(self):
        self.assertFalse(self.soak(flags=0x20)[0])


if __name__ == "__main__":
    unittest.main(verbosity=2)
