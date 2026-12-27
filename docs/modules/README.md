# Module specifications

Each page gives a module's interface, requirements, design questions and size. Run one suite with
`make test TEST=U-ALU`. To see its signals, run `make wave TEST=U-ALU-08` and open the `.vcd` file it names
in Surfer (`brew install surfer`).

| Module | Suite | Status |
| --- | --- | --- |
| [Register file](regfile.md) | `U-RF` | Passes 4 of 4 tests in simulation |
| [ALU](alu.md) | `U-ALU` | Passes 12 of 12 tests in simulation |

## How these tests were checked

Before the modules were written, each testbench was run against a private correct implementation, which passed, and against
24 deliberately wrong ones: 10 register files and 14 ALUs. The tests caught 23, and lint caught the ALU
with a latch. Those
designs are not in this repository.
