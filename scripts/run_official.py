#!/usr/bin/env python3
"""Build and run the official RISC-V architecture tests that apply to this core.

Each test is built twice. The first build runs on the Sail reference model, which
records the expected results. Those are compiled into the second build, which
checks itself while running on the RTL. The steps follow riscv-arch-test 4.1.0,
without its Ruby configuration tool.
"""

import argparse
import concurrent.futures
import csv
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONFIG = ROOT / "tb/official/config"
TEST_LIST = ROOT / "tb/official/act-4.1.0-tests.txt"
OUT = ROOT / "build/official"

# Values that mark positions in the signature, from the suite's sig_modify.py.
# The assembler needs a label after each.
CANARY_LABELS = {
    "4b8e2d17": "final_sig_offset",
    "7a110ff5": "final_trap_sig_offset",
    "d3a91f6c": "trap_sigptr",
}


def run(command, log):
    with log.open("w") as out:
        return (
            subprocess.call(
                [str(part) for part in command], cwd=ROOT, stdout=out, stderr=subprocess.STDOUT
            )
            == 0
        )


def write_expected_results(signature, target):
    words = [line for line in signature.read_text().splitlines() if line.strip()]
    lines = []
    for number, word in enumerate(words):
        if number == len(words) - 1:
            lines.append("sig_end_canary:")
        lines.append(f".word 0x{word}")
        lines += [f"{label}:" for canary, label in CANARY_LABELS.items() if canary in word]
    target.write_text("\n".join(lines) + "\n")


def run_test(source, suite, tools):
    name = source.stem
    base = OUT / name
    platform = json.loads((CONFIG / "sail.json").read_text())["platform"]
    compile_command = [
        tools["prefix"] + "gcc",
        "-march=rv32im_zicsr_zifencei" if tools["pipe"] else "-march=rv32i_zicsr_zifencei",
        "-mabi=ilp32",
        "-mcmodel=medany",
        "-O0",
        "-g",
        "-nostdlib",
        "-static",
        "-Wl,--no-warn-rwx-segments",
        f"-I{CONFIG}",
        f"-I{suite / 'tests/env'}",
        f"-T{CONFIG / 'link.ld'}",
        "-DTEST_FLEN=0",
        f'-DTEST_FILE="{name}"',
        source,
    ]
    reference_flags = [
        "-DSIGNATURE",
        f"-DSAIL_CLINT_BASE_ADDRESS={platform['clint']['base']:#x}",
        "-DSAIL_SIMPLE_INTERRUPT_GENERATOR_BASE_ADDRESS="
        f"{platform['simple_interrupt_generator']['base']:#x}",
    ]
    signature, results = base.with_suffix(".sig"), base.with_suffix(".results")
    reference, program = base.with_suffix(".sig.elf"), base.with_suffix(".elf")
    binary, image = base.with_suffix(".bin"), base.with_suffix(".hex")

    steps = [
        ("compile for the reference model", [*compile_command, *reference_flags, "-o", reference]),
        (
            "run the reference model",
            [
                tools["sail"],
                "--config",
                OUT / "sail.json",
                f"--test-signature={signature}",
                "--signature-granularity",
                "4",
                reference,
            ],
        ),
        (
            "compile the self-checking test",
            [
                *compile_command,
                "-DRVTEST_SELFCHECK",
                "-DXLEN=32",
                f'-DSIGNATURE_FILE="{results}"',
                "-o",
                program,
            ],
        ),
        ("convert the program", [tools["prefix"] + "objcopy", "-O", "binary", program, binary]),
        ("write the memory image", [sys.executable, ROOT / "scripts/bin2hex.py", binary, image]),
        ("run on the RTL", [tools["simulator"], f"+id={name}", f"+image={image}", "+waits=1"]),
    ]
    for number, (step, command) in enumerate(steps, 1):
        log = OUT / f"{name}.{number}.log"
        if not run(command, log):
            return name, "FAIL", f"could not {step}, see {log.relative_to(ROOT)}"
        if number == 2:
            write_expected_results(signature, results)
    if f"TB_RESULT id={name} verdict=PASS" not in log.read_text(errors="replace"):
        return name, "FAIL", f"see {log.relative_to(ROOT)}"
    return name, "PASS", ""


def main():
    global OUT
    parser = argparse.ArgumentParser(description="Run the official RISC-V architecture tests.")
    parser.add_argument("--suite", type=Path, required=True, help="riscv-arch-test checkout")
    parser.add_argument(
        "--extra",
        type=Path,
        action="append",
        default=[],
        help="also run this test source; it is not part of the 46",
    )
    parser.add_argument("--pipe", action="store_true")
    parser.add_argument("--bypass", action="store_true")
    args = parser.parse_args()
    if args.bypass:
        args.pipe = True
        OUT = ROOT / "build/official-bypass"
    elif args.pipe:
        OUT = ROOT / "build/official-pipe"
    OUT.mkdir(parents=True, exist_ok=True)
    config = json.loads((CONFIG / "sail.json").read_text())
    config["extensions"]["M"]["supported"] = args.pipe
    (OUT / "sail.json").write_text(json.dumps(config))
    tools = {
        "prefix": os.environ.get("RISCV_PREFIX", "riscv-none-elf-"),
        "sail": os.environ.get("SAIL", "sail_riscv_sim"),
        "simulator": ROOT / ("build/pipe/core/sim" if args.pipe else "build/official/core/sim"),
        "pipe": args.pipe,
    }

    if args.bypass:
        tools["simulator"] = ROOT / "build/pipe-relaxed/core/sim"

    names = [
        line for line in TEST_LIST.read_text().splitlines() if line and not line.startswith("#")
    ]
    if args.pipe:
        names += [
            f"tests/rv32i/M/M-{op}-00.S" for op in "mul mulh mulhsu mulhu div divu rem remu".split()
        ]
    sources = [args.suite / name for name in names] + args.extra
    missing = [source for source in sources if not source.exists()]
    if missing or not tools["simulator"].exists():
        print(
            f"Missing: {missing or tools['simulator']}. Run scripts/install_official.sh and "
            "make test first.",
            file=sys.stderr,
        )
        return 2

    OUT.mkdir(parents=True, exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(os.cpu_count() or 1) as pool:
        results = list(pool.map(lambda source: run_test(source, args.suite, tools), sources))
    for name, status, detail in results:
        print(f"{status}  {name}  {detail}".rstrip())
    with (OUT / "results.csv").open("w", newline="") as out:
        writer = csv.writer(out)
        writer.writerow(["test", "status", "detail"])
        writer.writerows(results)
    official = results[: len(names)]
    passed = sum(status == "PASS" for _, status, _ in official)
    print(f"\nOfficial architecture tests: {passed} of {len(official)} passed")
    return 0 if all(status == "PASS" for _, status, _ in results) else 1


if __name__ == "__main__":
    sys.exit(main())
