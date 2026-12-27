# Third-party components

No third-party RTL or firmware source is in this repository.

| Component | Use | In this repository? | License |
| --- | --- | --- | --- |
| [riscv-arch-test](https://github.com/riscv/riscv-arch-test) 4.1.0 | Official instruction tests | Two adapted files, `link.ld` and `sail.json` in `tb/official/config/`; the tests are downloaded | Apache-2.0 for these files |
| [RISC-V Sail model](https://github.com/riscv/sail-riscv) 0.13.1 | Reference results for those tests | No, downloaded as a program | BSD-2-Clause |
| libgcc, part of GCC | Software multiply and divide | No, linked into the firmware | GPL-3.0 with the GCC runtime exception |
| Verilator | Simulation and lint | Tool only | LGPL-3.0 or Artistic-2.0 |
| xPack GNU RISC-V GCC | Firmware compiler | Tool only | GPL-3.0 |
| Yosys, sv2v | Size estimates | Tools only | ISC, BSD-3-Clause |
| Vivado | Bitstream | Tool only | AMD license terms |
| openFPGALoader | Board programming | Tool only | Apache-2.0 |

The pin numbers in `fpga/basys3/basys3.xdc` were checked against Digilent's
[Basys-3-Master.xdc](https://github.com/Digilent/digilent-xdc). The file itself is not copied.
`tb/fpga/unisim_models.sv` contains small original models of three AMD primitives, not AMD code.
