# Third-party components

No third-party RTL or firmware source is in this repository.

| Component | Use | In this repository? | License |
| --- | --- | --- | --- |
| [riscv-arch-test](https://github.com/riscv/riscv-arch-test) 4.1.0 | Official instruction tests | Two adapted files, `link.ld` and `sail.json` in `tb/official/config/`; the tests are downloaded | Apache-2.0 for these files |
| [RISC-V Sail model](https://github.com/riscv/sail-riscv) 0.13.1 | Reference results for those tests | No, downloaded as a program | BSD-2-Clause |
| libgcc, part of GCC | Software multiply and divide | No, linked into the firmware | GPL-3.0 with the GCC runtime exception |
| Verilator | Simulation and lint | Tool only | LGPL-3.0 or Artistic-2.0 |
| xPack GNU RISC-V GCC | Firmware compiler | Tool only | GPL-3.0 |
| Yosys, sv2v | Synthesis for size, timing and netlist simulation | Tools only | ISC, BSD-3-Clause |
| [nextpnr](https://github.com/openXC7/nextpnr), [Project X-Ray](https://github.com/openXC7/prjxray) | Place and route, bitstream | Tools only | ISC, ISC |
| Ruff, clang-format, ShellCheck, Verible, actionlint | Style checks | Tools only | MIT, Apache-2.0 with LLVM exception, GPL-3.0, Apache-2.0, MIT |
| Vivado | Bitstream | Tool only | AMD license terms |
| openFPGALoader | Board programming | Tool only | Apache-2.0 |

The pin numbers in `fpga/basys3/basys3.xdc` were checked against Digilent's
[Basys-3-Master.xdc](https://github.com/Digilent/digilent-xdc). The file itself is not copied.
`tb/fpga/unisim_models.sv` contains small original models of three AMD primitives, not AMD code.

The ten generated register-operation models under `formal/spec` come from
[riscv-formal](https://github.com/YosysHQ/riscv-formal/tree/main/insns).
See [COPYING](formal/spec/COPYING) for the ISC permission notice.

[CoreMark](https://github.com/eembc/coremark) by EEMBC is vendored in
`benchmarks/coremark` with its original source headers, digest list and
[license and trademark terms](benchmarks/coremark/LICENSE.md). The RV32 port and
simulation instrumentation are local. Short characterization runs do not produce valid scores.

`make rtos` fetches [FreeRTOS-Kernel V11.2.0](https://github.com/FreeRTOS/FreeRTOS-Kernel/tree/V11.2.0)
and verifies its SHA-256 before extraction. The upstream GCC RISC-V port, kernel and heap_4
allocator are used under the [MIT license](https://github.com/FreeRTOS/FreeRTOS-Kernel/blob/V11.2.0/LICENSE.md).
The board configuration and two tasks are in `fw/rtos`.

The streamed layouts include unmodified SKY130 HD standard cells from the
[SkyWater PDK](https://github.com/google/skywater-pdk), copyright 2020 The SkyWater PDK Authors,
distributed under [Apache 2.0](asic/LICENSE-SKY130). The flow uses the sky130hd platform
distributed in [OpenROAD-flow-scripts](https://github.com/The-OpenROAD-Project/OpenROAD-flow-scripts).
OpenROAD and KLayout are external build tools.
