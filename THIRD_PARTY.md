# Third-party components

No third-party source code is in this repository.

| Component | Use | Linked or shipped? | License |
| --- | --- | --- | --- |
| Verilator | Simulation and lint | Tool only | LGPL-3.0 or Artistic-2.0 |
| xPack GNU RISC-V GCC | Firmware compiler | Tool only | GPL-3.0 |
| libgcc, part of GCC | Software multiply and divide | Linked into firmware | GPL-3.0 with the GCC runtime exception |

## Planned

| Component | Use | Phase | License |
| --- | --- | --- | --- |
| riscv-arch-test 4.1.0 | Official instruction tests | 3 | BSD-3-Clause or Apache-2.0 for code |
| RISC-V Sail 0.13.1 | Reference model for those tests | 3 | To be confirmed when added |
| Digilent Basys 3 constraints | Pin locations | 5 | To be confirmed before copying |
| AMD clocking primitives | 50 MHz clock | 5 | Vivado license terms |
