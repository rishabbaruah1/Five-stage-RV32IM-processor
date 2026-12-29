#!/usr/bin/env python3
"""Convert a flat binary to one 32-bit word per line for $readmemh.

--offset gives the position of the image inside the memory, in bytes.
"""

import argparse
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description="Convert a binary for $readmemh.")
    parser.add_argument("source", type=Path)
    parser.add_argument("target", type=Path)
    parser.add_argument("--offset", type=lambda text: int(text, 0), default=0)
    args = parser.parse_args()

    data = args.source.read_bytes()
    data += bytes(-len(data) % 4)
    words = (int.from_bytes(data[i : i + 4], "little") for i in range(0, len(data), 4))
    start = f"@{args.offset // 4:08x}\n" if args.offset else ""
    args.target.write_text(start + "".join(f"{word:08x}\n" for word in words))


if __name__ == "__main__":
    main()
