# Phase 2 review: repository and test infrastructure

**State:** approved on December 26, 2026. `make check` passes on Linux and on the project owner's Apple
silicon Mac. One part of the exit criteria is still open: the GitHub Actions workflow has not run.

## Completed

- Repository, README, license, and the approved design documents
- Precise definitions for AC-1, AC-3, AC-5, AC-8, AC-9, AC-11 and AC-13
- Pinned tool versions, a compiler installer that verifies its download, and `make doctor`
- A test runner with 3 regression tests and 6 deliberate faults, checked by 7 self-tests
- Line coverage collection for `rtl/`
- An RV32I compiler check that inspects every linked instruction, with 3 self-tests
- A CI workflow for Linux and Apple silicon, not yet run

None of the current tests count toward AC-3.

## Decisions

- **A pass needs positive proof.** The runner looks for a verdict line with at least one comparison.
  Relying on the exit code alone would accept a testbench that stops early.
- **Faults are part of the test suite.** `make selftest` fails if the runner stops detecting any of
  them. `make test` stays green because the faults live in a separate manifest.
- **Warnings are errors in every build.** A lint problem stops the simulation from building, so it
  cannot be postponed.
- **The instruction check uses an allowlist.** Anything not known to be supported is rejected, so an
  unexpected extension cannot slip through.
- **Version differences warn, missing tools fail.** Homebrew cannot easily install an older Verilator.

## Challenges

- **The first testbenches did not build.** Verilator 5.054 warns when a clock is given an initial value
  and also assigned in a process. The clocks now start inside an `initial` block. At that point every
  deliberate fault was also "failing", but for the wrong reason, so the self-tests check the reason too.
- **A coverage option broke older Verilator.** The runner passed a coverage file name even to builds
  without coverage. Version 5.054 ignored it and 5.020 rejected it. Running the suite on both versions
  exposed the bug, and the option is now passed only when coverage is on.
- **Five official tests did not match the planned list.** Selecting by extension alone gave 51 tests
  instead of 46. The extra five need hardware support for misaligned access, which this core does not
  provide, so they are excluded with that reason.
- **The planned reference model version was wrong.** The Phase 1 plan paired the official test release
  4.1.0 with Sail 0.17.1, which belongs to a newer development version. Release 4.1.0 names 0.13.1.

## Technical questions

1. **How do you know the test runner works?** It is run against six deliberate faults: a design bug, a
   failed assertion, a hang, a missing verdict, a test with no comparisons and a build error. Each must be
   reported with the expected reason. Five ways of breaking the runner itself were also tried by hand,
   and the self-tests caught all five.
2. **Why do inputs change on the falling clock edge in the testbench?** The design samples on the rising
   edge. Changing inputs half a period earlier avoids a race over which happens first.
3. **Verilator has no unknown (X) state. How do you find missing resets?** Uninitialized values are set
   to random ones that depend on the seed. A design that relies on power-up contents then fails for some
   seeds. This is weaker than X propagation, so reset behavior also gets directed tests.
4. **Why check the linked firmware if the compiler already has `-march=rv32i`?** That flag affects only
   the code being compiled. A prebuilt library for another instruction set could still be linked, and the
   core would trap when it reached an unsupported instruction.
5. **What does 95% line coverage prove?** Only that those lines ran. It does not show that a wrong
   result would be noticed. Injecting known bugs (AC-4) tests that.

## Remaining limitations

- The macOS result is a reported summary; its raw log and Make and Bash versions were not recorded.
- The CI workflow has been checked for syntax only.
- Rule 2 of the AC-3 counting method, that each test checks something new, relies on human review.
- A one-line `if` can count as covered even if its body never runs. RTL will put bodies on their own line.
- Waveform output is not set up. It will be added in Phase 3, when there is RTL to look at.
