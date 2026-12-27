#!/usr/bin/env python3
"""Convert a flat binary to one 32-bit word per line for $readmemh."""

import sys
from pathlib import Path


def main():
    source, target = Path(sys.argv[1]), Path(sys.argv[2])
    data = source.read_bytes()
    data += bytes(-len(data) % 4)
    words = (int.from_bytes(data[i:i + 4], "little") for i in range(0, len(data), 4))
    target.write_text("".join(f"{word:08x}\n" for word in words))


if __name__ == "__main__":
    main()
