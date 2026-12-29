#!/usr/bin/env python3
"""Draw selected signals of a VCD file as an SVG timing diagram for the docs.

Example:
  scripts/wave_svg.py build/wave/I-ISA-13.seed1.vcd out.svg --from 100 --to 400 \
      --title "Load stall" clk dut.stall dut.ex_pc:hex
"""

import argparse
import re
from html import escape
from pathlib import Path

ROW, LEFT, WIDTH, TOP = 28, 170, 900, 58


def read_vcd(path, wanted):
    """Return {signal name: [(time in ns, value string), ...]} for the wanted names."""
    scope, codes, changes, now = [], {}, {name: [] for name in wanted}, 0
    unit = 1e-3  # Verilator writes picoseconds
    for line in path.open():
        line = line.strip()
        if line.startswith("$scope"):
            scope.append(line.split()[2])
        elif line.startswith("$upscope"):
            scope.pop()
        elif line.startswith("$var"):
            fields = line.split()
            # Skip the testbench name itself, so names start inside the testbench.
            name = ".".join(scope[1:] + [fields[4]])
            if name in changes:
                codes.setdefault(fields[3], []).append(name)
        elif line.startswith("#"):
            now = int(line[1:]) * unit
        elif line and line[0] in "01xzbr":
            value, code = line[1:].split() if line[0] in "br" else (line[0], line[1:])
            for name in codes.get(code, []):
                changes[name].append((now, value))
    missing = [name for name, values in changes.items() if not values]
    if missing:
        raise SystemExit(f"Signals not found: {', '.join(missing)}")
    return changes


def segments(changes, start, end):
    """Split a list of changes into (from, to, value) pieces inside the window."""
    pieces = []
    for index, (when, value) in enumerate(changes):
        until = changes[index + 1][0] if index + 1 < len(changes) else end
        if until > start and when < end:
            pieces.append((max(when, start), min(until, end), value))
    return pieces


def main():
    parser = argparse.ArgumentParser(description="Draw VCD signals as SVG.")
    parser.add_argument("vcd", type=Path)
    parser.add_argument("svg", type=Path)
    parser.add_argument("signals", nargs="+", help="name, name:hex or name:dec, or name=label")
    parser.add_argument("--from", dest="start", type=float, required=True, help="ns")
    parser.add_argument("--to", dest="end", type=float, required=True, help="ns")
    parser.add_argument("--title", default="")
    args = parser.parse_args()

    rows = []
    for spec in args.signals:
        match = re.fullmatch(r"([^:=]+)(?::(hex|dec))?(?:=(.+))?", spec)
        rows.append((match[1], match[2], match[3] or match[1].split(".")[-1]))
    data = read_vcd(args.vcd, [row[0] for row in rows])

    def x(when):
        return LEFT + (when - args.start) / (args.end - args.start) * WIDTH

    height = TOP + ROW * len(rows) + 14
    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {LEFT + WIDTH + 20} {height}" '
        'font-family="Menlo, Consolas, monospace" font-size="12">',
        '<rect width="100%" height="100%" fill="#ffffff"/>',
        f'<text x="12" y="22" font-size="14" font-weight="bold">{escape(args.title)}</text>',
    ]
    step = 20 if args.end - args.start <= 600 else 10 ** (len(str(int(args.end - args.start))) - 1)
    when = -(-args.start // step) * step
    while when <= args.end:
        out.append(
            f'<line x1="{x(when):.1f}" y1="{TOP - 8}" x2="{x(when):.1f}" y2="{height - 10}" '
            'stroke="#e3e3e3"/>'
        )
        if int(when / step) % 2 == 0:
            out.append(
                f'<text x="{x(when):.1f}" y="{TOP - 14}" text-anchor="middle" fill="#666" '
                f'font-size="10">{when:g} ns</text>'
            )
        when += step

    for number, (name, style, label) in enumerate(rows):
        y0 = TOP + ROW * number
        high, low = y0 + 3, y0 + ROW - 9
        out.append(f'<text x="{LEFT - 10}" y="{low}" text-anchor="end">{escape(label)}</text>')
        pieces = segments(data[name], args.start, args.end)
        if style is None:
            points = []
            for begin, until, value in pieces:
                level = high if value == "1" else low
                points += [f"{x(begin):.1f},{level}", f"{x(until):.1f},{level}"]
            out.append(
                f'<polyline points="{" ".join(points)}" fill="none" stroke="#1f5fbf" '
                'stroke-width="1.5"/>'
            )
            continue
        for begin, until, value in pieces:
            left, right = x(begin), x(until)
            out.append(
                f'<rect x="{left:.1f}" y="{high}" width="{right - left:.1f}" '
                f'height="{low - high}" fill="#eef4fd" stroke="#1f5fbf"/>'
            )
            text = f"{int(value, 2):x}" if style == "hex" else f"{int(value, 2)}"
            if len(text) * 7.4 < right - left - 4:
                out.append(
                    f'<text x="{(left + right) / 2:.1f}" y="{low - 4}" '
                    f'text-anchor="middle">{text}</text>'
                )
    out.append("</svg>")
    args.svg.write_text("\n".join(out) + "\n")


if __name__ == "__main__":
    main()
