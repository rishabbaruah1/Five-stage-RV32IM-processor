#!/usr/bin/env python3
"""Draw the animations in docs/media from recorded simulation data.

  pipeline.gif         the processor executing a short program, cycle by cycle
  serial-session.gif   a session with the simulated board
  overview.mp4         both, with the diagrams and charts, in one video
  social-preview.png   picture for the GitHub repository settings

Needs cairosvg, Pillow and ffmpeg.
"""

import csv
import json
import shutil
import subprocess
from pathlib import Path

import cairosvg
import charts
import diagrams
from PIL import Image
from svg import BLUE, BLUE_WASH, GRAY_WASH, INK, LINE, MUTED, ORANGE, ORANGE_WASH, Canvas

ROOT = Path(__file__).resolve().parent.parent.parent
MEDIA = ROOT / "docs/media"
WORK = ROOT / "build/media"
WIDTH, HEIGHT = 1280, 720

# ---- Pipeline trace ------------------------------------------------------------

FIRST_CYCLE, LAST_CYCLE = 4, 21  # from `li a0, 0` to the use of the loaded value
WINDOW = 11  # cycles shown in the diagram at the bottom
SHOWN_ROWS = 7


def load_trace():
    with (MEDIA / "data/pipeline-program.csv").open() as source:
        program = {int(r["pc"], 16): r["assembly"] for r in csv.DictReader(source)}
    with (MEDIA / "data/pipeline-trace.csv").open() as source:
        cycles = [
            {k: int(v, 10 if k == "cycle" else 16) for k, v in r.items()}
            for r in csv.DictReader(source)
        ]
    return program, cycles


def instruction_history(cycles):
    """One entry for each fetched instruction: where it was in which cycle."""
    history = [{"pc": cycles[0]["ex_pc"], "fetch": [], "execute": [], "discarded": False}]
    executing = history[0]
    fetching = None
    for now in cycles:
        c = now["cycle"]
        if fetching is None:
            fetching = {"pc": now["fetch_pc"], "fetch": [], "execute": [], "discarded": False}
            history.append(fetching)
        assert fetching["pc"] == now["fetch_pc"]
        fetching["fetch"].append(c)
        if now["ex_valid"]:
            assert executing["pc"] == now["ex_pc"]
            executing["execute"].append(c)
        if not now["stall"]:
            fetching["discarded"] = bool(now["redirect"])
            executing, fetching = fetching, None
    return history


def explain(now, name):
    """One sentence about the cycle, derived from the traced signals."""
    register = {10: "a0", 11: "a1", 12: "a2"}.get(now["instr"] >> 7 & 31)
    if not now["ex_valid"]:
        return "Empty cycle: the loop's first instruction is being fetched"
    if now["mem_req"]:
        kind = "Store" if now["mem_we"] else "Load"
        if now["stall"]:
            return f"{kind}: the address goes to memory, and both stages wait"
        if now["mem_we"]:
            return f"Memory accepts the store: sum is now {now['mem_wdata']}"
        return f"Memory answers: {register} becomes {now['rd_data']}"
    if name.startswith("bnez"):
        return (
            "Branch taken: the instruction in fetch is discarded"
            if now["redirect"]
            else "Branch not taken: execution continues without a delay"
        )
    return f"{register} becomes {now['rd_data']}"


def pipeline_frame(program, cycles, history, now_index):
    now = cycles[now_index]
    c = Canvas(WIDTH, HEIGHT)
    c.text(30, 46, "The processor running a short loop", 24, bold=True)
    c.text(30, 74, "Recorded from a simulation of the RTL", 15, MUTED)
    c.text(WIDTH - 30, 52, f"Clock cycle {now['cycle']}", 24, anchor="end", bold=True)

    # Program
    c.text(30, 118, "Program", 16, bold=True)
    c.rect(30, 130, 330, 268, GRAY_WASH)
    first = 0x80000010
    for number in range(8):
        pc = first + 4 * number
        y = 138 + 32 * number
        color = INK
        if now["ex_valid"] and pc == now["ex_pc"]:
            c.rect(36, y, 318, 28, BLUE, radius=4)
            color = "#ffffff"
        elif pc == now["fetch_pc"]:
            c.rect(36, y, 318, 28, BLUE_WASH, BLUE, radius=4)
        c.text(48, y + 19, f"{pc & 0xFF:02x}", 15, color if color != INK else MUTED, mono=True)
        c.text(92, y + 19, program[pc].replace("80000018", "loop"), 15, color, mono=True)

    # Stages
    def stage(x, title, text, note, fill, stroke, text_color=INK):
        c.text(x, 118, title, 16, bold=True)
        c.rect(x, 130, 400, 92, fill, stroke, 8, 2)
        c.text(x + 200, 172, text, 21, text_color, "middle", mono=True)
        c.text(x + 200, 204, note, 14, MUTED if text_color == INK else "#ffffff", "middle")

    fetched = program[now["fetch_pc"]].replace("80000018", "loop")
    if now["redirect"]:
        stage(400, "Fetch", fetched, "will be discarded", ORANGE_WASH, ORANGE)
    else:
        stage(400, "Fetch", fetched, "waiting" if now["stall"] else "", BLUE_WASH, BLUE)
    name = program[now["ex_pc"]].replace("80000018", "loop")
    if now["ex_valid"]:
        stage(
            850,
            "Execute",
            name,
            "waiting for memory" if now["stall"] else "",
            BLUE,
            BLUE,
            "#ffffff",
        )
    else:
        stage(850, "Execute", "empty", "", "#ffffff", LINE)
    c.line([(805, 176), (845, 176)], MUTED, arrow=True)

    # Registers and memory, after this cycle
    values = {10: 0, 11: 0, 12: 0, "sum": 0}
    known, changed = set(), None
    for past in cycles[: now_index + 1]:
        changed = None
        if past["rd_we"] and (past["instr"] >> 7 & 31) in values:
            changed = past["instr"] >> 7 & 31
            values[changed] = past["rd_data"]
        if past["mem_we"] and past["mem_ready"]:
            changed = "sum"
            values["sum"] = past["mem_wdata"]
        if changed is not None:
            known.add(changed)
    for number, (key, label) in enumerate(
        (
            (10, "a0  (sum so far)"),
            (11, "a1  (next number)"),
            (12, "a2  (loaded)"),
            ("sum", "memory: sum"),
        )
    ):
        x = 400 + 215 * number
        hot = key == changed
        c.rect(x, 262, 205, 82, ORANGE_WASH if hot else "#ffffff", ORANGE if hot else LINE, 8, 2)
        c.text(x + 14, 286, label, 14, MUTED)
        c.text(
            x + 102, 328, str(values[key]) if key in known else "–", 28, anchor="middle", bold=True
        )
    c.text(400, 384, explain(now, name), 19, bold=True)

    # Pipeline diagram
    start = max(FIRST_CYCLE, now["cycle"] - WINDOW + 1)
    left, top, cell = 360, 452, 80
    c.text(30, 440, "Pipeline diagram", 16, bold=True)
    for column in range(WINDOW):
        cycle = start + column
        x = left + cell * column
        if cycle == now["cycle"]:
            c.rect(x, 424, cell - 4, 284, "#f0f0f0", radius=4)
        c.text(
            x + cell / 2 - 2,
            440,
            str(cycle),
            14,
            INK if cycle == now["cycle"] else MUTED,
            "middle",
            bold=cycle == now["cycle"],
        )
    seen = [
        h
        for h in history
        if h["fetch"] and h["fetch"][0] <= now["cycle"] and (h["fetch"] + h["execute"])[-1] >= start
    ]
    for row, entry in enumerate(seen[-SHOWN_ROWS:]):
        y = top + 36 * row
        c.text(40, y + 21, program[entry["pc"]].replace("80000018", "loop"), 15, mono=True)
        for cycles_in, letter, fill, ink in (
            (entry["fetch"], "F", BLUE_WASH, INK),
            (entry["execute"], "X", BLUE, "#ffffff"),
        ):
            for number, cycle in enumerate(cycles_in):
                if not start <= cycle <= now["cycle"]:
                    continue
                if letter == "F" and entry["discarded"] and cycle == entry["fetch"][-1]:
                    fill = ORANGE_WASH
                x = left + cell * (cycle - start)
                waiting = letter == "X" and number < len(cycles_in) - 1
                c.rect(x + 2, y, cell - 8, 30, fill, ORANGE if fill == ORANGE_WASH else None, 5)
                label = "wait" if waiting else "discard" if fill == ORANGE_WASH else letter
                c.text(x + cell / 2 - 2, y + 20, label, 14, ink, "middle", bold=True)
    return c


def pipeline_scene():
    program, cycles = load_trace()
    history = instruction_history(cycles)
    frames = []
    for index, now in enumerate(cycles):
        if FIRST_CYCLE <= now["cycle"] <= LAST_CYCLE:
            special = now["stall"] or now["redirect"] or not now["ex_valid"]
            frames.append(
                (pipeline_frame(program, cycles, history, index), 1.9 if special else 1.2)
            )
    frames[-1] = (frames[-1][0], 3.0)
    return frames


# ---- Session with the simulated board --------------------------------------------

ROWS = 26


def session_frame(lines, leds, caption):
    c = Canvas(WIDTH, HEIGHT)
    c.text(30, 46, "Boot loader and monitor on the simulated board", 24, bold=True)
    c.text(30, 74, "Recorded from a simulation of the complete SoC with a 1.8 MHz clock", 15, MUTED)
    c.rect(30, 96, 830, 594, "#191919", radius=10)
    for number, line in enumerate(lines[-ROWS:]):
        cursor = "\u2588" if number == len(lines[-ROWS:]) - 1 else ""
        c.text(48, 126 + 22 * number, line + cursor, 14.5, "#efefef", mono=True)

    c.text(890, 122, "Simulated board (drawing)", 16, bold=True)
    c.rect(890, 136, 360, 270, GRAY_WASH, LINE, 10)
    c.text(910, 168, "LEDs 11 to 0", 14, MUTED)
    for number, state in enumerate(leds):
        x = 920 + 27.5 * number
        c.items.append(
            f'<circle cx="{x:g}" cy="196" r="9" fill="'
            f'{"#0aac23" if state == "1" else "#ffffff"}" stroke="#8a8a8a"/>'
        )
    c.text(910, 260, "Switches 7 to 0", 14, MUTED)
    for number in range(8):
        x = 912 + 41 * number
        up = number == 0
        c.rect(x, 276, 22, 48, "#d9d9d9", radius=4)
        c.rect(x + 3, 279 if up else 301, 16, 20, BLUE if up else "#8a8a8a", radius=3)
    c.text(910, 360, "Switch 7 is on: reset starts the", 14, MUTED)
    c.text(910, 380, "boot loader", 14, MUTED)
    c.text(890, 450, "What happens", 16, bold=True)
    for number, line in enumerate(caption):
        c.text(890, 480 + 26 * number, line, 17)
    return c


CAPTIONS = {
    "": ["The boot ROM waits for a", "program."],
    "load monitor": ["The PC sends monitor.bin. The", "loader checks its CRC-32 and", "starts it."],
    "i": ["The monitor shows the cycle", "and instruction counters."],
    "r 80002000 8": ["It reads its own first eight", "instructions from RAM."],
    "w 10001004 a5": ["A write to the GPIO register", "switches LEDs on."],
    "w 10001004 5000005a": ["A different pattern."],
    "r 0": [
        "Address 0 is unmapped. The",
        "access traps, the handler",
        "reports it, and the program",
        "continues.",
    ],
    "q": ["The monitor ends and the", "boot loader starts again."],
    "load blink": [
        "The next program is loaded",
        "without a reset. It counts on",
        "the LEDs with the timer",
        "interrupt.",
    ],
}


def session_scene():
    events = json.loads((MEDIA / "data/serial-session.json").read_text())
    lines, leds, caption = [""], "0" * 12, ""
    frames, clock = [], 0.0
    for index, event in enumerate(events):
        if event["kind"] == "leds":
            leds = event["data"]
        elif event["kind"] == "host":
            caption = event["data"].removesuffix(".bin")
        else:
            for character in event["data"]:
                if character == "\n":
                    lines.append("")
                elif character != "\r":
                    lines[-1] += character
            if lines[-1].startswith("> ") and lines[-1][2:] in CAPTIONS and lines[-1] != "> ":
                caption = lines[-1][2:]
        until = events[index + 1]["t"] if index + 1 < len(events) else event["t"] + 1.5
        if until - clock >= 1 / 15:  # changes closer together share one picture
            frames.append((session_frame(lines, leds, CAPTIONS[caption]), until - clock))
            clock = until
    return frames


# ---- Other scenes of the overview video ---------------------------------------------


def card(title, lines, size=52):
    c = Canvas(WIDTH, HEIGHT)
    c.rect(0, 0, 14, HEIGHT, BLUE, radius=0)
    c.text(110, 270, title, size, bold=True)
    for number, line in enumerate(lines):
        c.text(112, 336 + 42 * number, line, 25, INK if number == 0 else MUTED)
    return c


def embed(title, note, picture, scale):
    """Show another picture below a title."""
    c = Canvas(WIDTH, HEIGHT)
    c.text(30, 46, title, 24, bold=True)
    c.text(30, 74, note, 15, MUTED)
    x, y = (WIDTH - picture.width * scale) / 2, 90 + (620 - picture.height * scale) / 2
    c.items.append(
        f'<g transform="translate({x:.1f},{y:.1f}) scale({scale})">'
        + "\n".join(picture.items[1:])
        + "</g>"
    )
    return c


def plain(picture, scale):
    c = Canvas(WIDTH, HEIGHT)
    x, y = (WIDTH - picture.width * scale) / 2, (HEIGHT - picture.height * scale) / 2
    c.items.append(
        f'<g transform="translate({x:.1f},{y:.1f}) scale({scale})">'
        + "\n".join(picture.items[1:])
        + "</g>"
    )
    return c


def overview_scenes():
    return [
        (
            "title",
            [
                (
                    card(
                        "rv32-soc",
                        [
                            "A 32-bit RISC-V system-on-chip in SystemVerilog",
                            "with bare-metal firmware in C and assembly",
                            "Results are from simulation and place and route, not from a board",
                        ],
                        72,
                    ),
                    5.0,
                )
            ],
        ),
        (
            "soc",
            [
                (
                    embed(
                        "The system",
                        "One 50 MHz clock, designed for the Digilent Basys 3 board",
                        diagrams.soc(),
                        0.86,
                    ),
                    7.0,
                )
            ],
        ),
        (
            "datapath",
            [
                (
                    embed(
                        "The processor",
                        "Two pipeline stages, RV32I instruction set",
                        diagrams.pipeline(),
                        0.95,
                    ),
                    7.0,
                )
            ],
        ),
        ("pipeline", pipeline_scene()),
        ("session", session_scene()),
        ("tests", [(plain(charts.tests_by_suite(), 1.18), 5.0)]),
        ("bugs", [(plain(charts.bugs_caught(), 1.15), 6.0)]),
        ("timing", [(plain(charts.timing_steps(), 1.18), 7.0)]),
        ("size", [(plain(charts.size(), 1.2), 6.0)]),
        (
            "end",
            [
                (
                    card(
                        "Still open",
                        [
                            "Vivado build, to confirm the timing at 50 MHz",
                            "Tests and measurements on a physical Basys 3",
                            "Source, tests and evidence are in the repository",
                        ],
                    ),
                    5.0,
                )
            ],
        ),
    ]


# ---- Encoding ------------------------------------------------------------------------


def write_frames(name, frames, width):
    """Save the pictures and a list with their durations for ffmpeg."""
    folder = WORK / name
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    entries = ["ffconcat version 1.0"]
    for number, (canvas, seconds) in enumerate(frames):
        cairosvg.svg2png(
            bytestring=canvas.svg().encode(),
            output_width=width,
            write_to=str(folder / f"{number:04}.png"),
        )
        entries += [f"file {number:04}.png", f"duration {seconds:.3f}"]
    entries.append(f"file {len(frames) - 1:04}.png")
    (folder / "list.txt").write_text("\n".join(entries) + "\n")
    return folder / "list.txt", sum(seconds for _, seconds in frames)


def ffmpeg(*arguments):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *map(str, arguments)], check=True)


def make_gif(name, frames):
    """Each picture is stored once with its own duration, which keeps the file small."""
    source, _ = write_frames(f"{name}-gif", frames, 1000)
    pictures = [Image.open(path).convert("RGB") for path in sorted(source.parent.glob("*.png"))]
    # One palette for all pictures, so that unchanged areas stay identical
    sample = Image.new("RGB", (1000, pictures[0].height * 3))
    for number, picture in enumerate((pictures[0], pictures[len(pictures) // 2], pictures[-1])):
        sample.paste(picture, (0, pictures[0].height * number))
    palette = sample.quantize(128, dither=Image.Dither.NONE)
    pictures = [p.quantize(palette=palette, dither=Image.Dither.NONE) for p in pictures]
    pictures[0].save(
        MEDIA / f"{name}.gif",
        save_all=True,
        append_images=pictures[1:],
        loop=0,
        duration=[round(seconds * 100) * 10 for _, seconds in frames],
        optimize=False,
    )


def make_overview():
    parts = []
    for name, frames in overview_scenes():
        source, seconds = write_frames(f"scene-{name}", frames, 1920)
        part = WORK / f"scene-{name}.mp4"
        ffmpeg(
            "-f",
            "concat",
            "-i",
            source,
            "-t",
            f"{seconds:.2f}",
            "-vf",
            f"fps=30,fade=in:st=0:d=0.3:color=white,fade=out:st={seconds - 0.3:.2f}:d=0.3:"
            "color=white,format=yuv420p",
            "-c:v",
            "libx264",
            "-crf",
            "20",
            "-preset",
            "medium",
            part,
        )
        parts.append(f"file {part.name}")
    (WORK / "parts.txt").write_text("\n".join(parts) + "\n")
    ffmpeg(
        "-f",
        "concat",
        "-i",
        WORK / "parts.txt",
        "-c",
        "copy",
        "-movflags",
        "+faststart",
        MEDIA / "overview.mp4",
    )


def make_social_preview():
    c = Canvas(1280, 640)
    c.rect(0, 0, 14, 640, BLUE, radius=0)
    c.text(80, 150, "rv32-soc", 76, bold=True)
    c.text(
        82,
        206,
        "32-bit RISC-V system-on-chip in SystemVerilog, with bare-metal firmware",
        26,
        MUTED,
    )
    facts = [
        ("RV32I", "two-stage core"),
        ("222", "original tests pass"),
        ("46 of 46", "official RISC-V tests"),
        ("99.6%", "RTL line coverage"),
    ]
    for number, (value, label) in enumerate(facts):
        x = 82 + 290 * number
        c.text(x, 380, value, 50, bold=True)
        c.text(x, 416, label, 20, MUTED)
    c.text(82, 560, "Results are from simulation. Target board: Digilent Basys 3", 20, MUTED)
    cairosvg.svg2png(bytestring=c.svg().encode(), write_to=str(MEDIA / "social-preview.png"))


if __name__ == "__main__":
    make_gif("pipeline", pipeline_scene())
    make_gif("serial-session", session_scene())
    make_social_preview()
    make_overview()
