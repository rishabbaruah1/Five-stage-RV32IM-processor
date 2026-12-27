# Writing a module

Each page here is the specification for one module: interface, requirements, and the tests that check
them. The tests exist before the module does.

1. Read the page and answer its questions first.
2. Create a branch: `git switch -c feat/timer`.
3. Fill in the stub under `rtl/`. Delete the lines marked `STUB`.
4. Run the suite: `make test TEST=U-TMR`. One test: `make test TEST=U-TMR-03`.
5. When a test fails, read the first mismatch it prints. All of them are in `build/sim/<test>.seed1.log`.
6. To see the signals, run `make wave TEST=U-TMR-03` and open the `.vcd` file it names in Surfer
   (`brew install surfer`).
7. When the suite passes, remove `"pending": true` from its entries in `tb/tests.json`. The tests then join
   the regression and count toward AC-3. Finish with `make check`.
8. Commit, then ask for a review.

A `BUILD_ERROR` means the code did not compile or has a lint warning. Fix warnings instead of hiding them.

| Module | Suite | Status |
| --- | --- | --- |
| [Register file](regfile.md) | `U-RF` | Passes 4 of 4 tests in simulation |
| [ALU](alu.md) | `U-ALU` | Passes 12 of 12 tests in simulation |

## How these tests were checked

Before the modules were written, each testbench was run against a private correct implementation, which passed, and against
24 deliberately wrong ones: 10 register files and 14 ALUs. The tests caught 23, and lint caught the ALU
with a latch. Those
designs are not in this repository.
