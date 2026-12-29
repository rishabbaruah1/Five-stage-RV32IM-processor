#!/usr/bin/env python3
"""Draw the block diagrams in docs/media."""

from pathlib import Path

from svg import BLUE, BLUE_WASH, GRAY_WASH, LINE, MUTED, ORANGE, Canvas

MEDIA = Path(__file__).resolve().parent.parent.parent / "docs/media"


def soc():
    c = Canvas(1280, 720, title="Block diagram of the SoC")
    c.rect(190, 20, 1070, 610, GRAY_WASH, LINE, 10)
    c.text(210, 48, "Artix-7 XC7A35T", 15, MUTED)

    c.box(20, 82, 140, 44, "100 MHz clock", size=15)
    c.box(20, 142, 140, 44, "Reset button", size=15)
    c.box(215, 80, 160, 108, "Clock and reset", ["50 MHz clock,", "synchronized reset"], size=16)
    c.line([(160, 104), (215, 104)], arrow=True)
    c.line([(160, 164), (215, 164)], arrow=True)

    c.rect(450, 50, 420, 150, BLUE_WASH, BLUE, 8, 2)
    c.text(660, 78, "RV32I core", 19, anchor="middle", bold=True)
    c.box(475, 95, 165, 85, "Fetch", ["program counter"])
    c.box(680, 95, 165, 85, "Execute", ["decode, registers,", "ALU, traps"])
    c.line([(640, 137), (680, 137)], BLUE, arrow=True)

    c.box(450, 270, 420, 60, "Address decoder", ["every other address faults"])
    c.line([(557, 180), (557, 270)], BLUE, arrow=True)
    c.text(545, 240, "instructions", 14, MUTED, "end")
    c.line([(762, 180), (762, 270)], BLUE, arrow=True)
    c.text(774, 240, "data", 14, MUTED)

    c.box(215, 245, 160, 84, "RAM", ["64 KiB, dual port"])
    c.box(215, 345, 160, 64, "Boot ROM", ["4 KiB"])
    c.line([(450, 287), (375, 287)], BLUE, arrow=True)
    c.line([(450, 315), (412, 315), (412, 377), (375, 377)], BLUE, arrow=True)

    c.box(575, 370, 170, 50, "APB bridge", size=16)
    c.line([(660, 330), (660, 370)], BLUE, arrow=True)
    c.line([(660, 420), (660, 460)], BLUE, 2)
    c.line([(295, 460), (1100, 460)], BLUE, 5)
    c.text(300, 450, "APB peripheral bus", 14, MUTED)
    names = [
        ("System info", ["ID, clock rate"]),
        ("GPIO", ["32 pins, edges"]),
        ("UART", ["16-byte FIFOs"]),
        ("Interrupts", ["controller"]),
        ("Timer", ["64 bit"]),
    ]
    for number, (name, lines) in enumerate(names):
        x = 215 + 201 * number
        c.line([(x + 80, 460), (x + 80, 495)], BLUE, arrow=True)
        c.box(x, 495, 160, 70, name, lines)

    # Interrupt requests
    c.line([(550, 565), (550, 600), (870, 600), (870, 565)], ORANGE, arrow=True)
    c.line([(740, 565), (740, 600)], ORANGE)
    c.line([(930, 565), (930, 612), (1235, 612), (1235, 100), (870, 100)], ORANGE, arrow=True)
    c.line([(1179, 530), (1205, 530), (1205, 150), (870, 150)], ORANGE, arrow=True)
    c.text(890, 90, "external interrupt", 14, MUTED)
    c.text(890, 172, "timer and software interrupts", 14, MUTED)

    # Pins; a light edge separates them from the interrupt line they cross
    for x, name in ((476, "LEDs, switches, buttons, Pmod"), (690, "USB serial port")):
        c.line([(x, 567), (x, 655)], GRAY_WASH, 8)
        c.line([(x, 565), (x, 655)], arrow=True)
        c.text(x, 680, name, 15, anchor="middle")

    c.line([(960, 676), (1000, 676)], BLUE, 3)
    c.text(1008, 681, "bus", 14, MUTED)
    c.line([(1060, 676), (1100, 676)], ORANGE, 3)
    c.text(1108, 681, "interrupt", 14, MUTED)
    return c


def pipeline():
    c = Canvas(1280, 560, title="Datapath of the two-stage processor")
    c.rect(20, 50, 400, 440, GRAY_WASH, LINE, 10)
    c.rect(440, 50, 820, 440, GRAY_WASH, LINE, 10)
    c.text(40, 80, "Stage 1: fetch", 17, bold=True)
    c.text(460, 80, "Stage 2: execute", 17, bold=True)

    c.box(45, 200, 140, 76, "Next PC", ["PC + 4 or target"], size=16)
    c.box(230, 200, 70, 76, "PC", size=16)
    c.box(330, 178, 200, 120, "RAM or ROM", ["fetch port,", "registered output"], BLUE_WASH, BLUE)
    c.line([(185, 238), (230, 238)], BLUE, arrow=True)
    c.line([(300, 238), (330, 238)], BLUE, arrow=True)

    c.box(570, 110, 150, 60, "Decoder", size=16)
    c.box(570, 200, 150, 76, "Registers", ["2 reads, 1 write"], size=16)
    c.box(770, 178, 150, 56, "ALU", ["results, compare"], size=16)
    c.box(770, 256, 150, 56, "Address adder", ["rs1 or PC + offset"], size=16)
    c.box(970, 246, 150, 76, "Load/store", ["bytes, halfwords"], size=16)
    c.box(770, 344, 150, 60, "CSRs, traps", ["interrupts"], size=16)
    c.line([(530, 220), (548, 220), (548, 140), (570, 140)], BLUE, arrow=True)
    c.line([(530, 238), (570, 238)], BLUE, arrow=True)
    c.line([(720, 238), (745, 238), (745, 206), (770, 206)], BLUE, arrow=True)
    c.line([(745, 238), (745, 284), (770, 284)], BLUE, arrow=True)
    c.line([(920, 284), (970, 284)], BLUE, arrow=True)
    c.line([(720, 140), (1045, 140), (1045, 246)], MUTED, 1.5, True, "5 4")
    c.line([(845, 140), (845, 178)], MUTED, 1.5, True, "5 4")
    c.text(740, 130, "control signals", 13, MUTED)

    c.line([(1120, 268), (1175, 268), (1175, 145)], BLUE, arrow=True)
    c.box(1130, 95, 110, 50, "Data bus", size=15)

    # Write-back
    c.line([(1120, 300), (1150, 300), (1150, 445), (645, 445), (645, 276)], BLUE, arrow=True)
    c.line([(920, 206), (945, 206), (945, 445)], BLUE)
    c.line([(845, 404), (845, 445)], BLUE)
    c.text(660, 466, "write-back in the same cycle: no forwarding needed", 14, MUTED)

    # Redirect
    c.line(
        [(845, 312), (845, 328), (735, 328), (735, 374), (115, 374), (115, 276)], ORANGE, arrow=True
    )
    c.line([(770, 374), (735, 374)], ORANGE)
    c.text(130, 395, "branch, jump, trap or MRET target", 14, MUTED)
    c.text(130, 414, "costs one extra cycle", 14, MUTED)

    c.line([(24, 526), (60, 526)], BLUE, 3)
    c.text(68, 531, "data", 14, MUTED)
    c.line([(130, 526), (166, 526)], ORANGE, 3)
    c.text(174, 531, "change of program flow", 14, MUTED)
    c.line([(360, 526), (396, 526)], MUTED, 2, dash="5 4")
    c.text(404, 531, "control", 14, MUTED)
    return c


if __name__ == "__main__":
    (MEDIA / "soc-block-diagram.svg").write_text(soc().svg())
    (MEDIA / "pipeline-datapath.svg").write_text(pipeline().svg())
