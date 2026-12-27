# Phase 5 evidence: bus and peripherals

- **Label:** Simulated
- **Results:** the 86 unit tests of this phase are part of the [Phase 6 regression](../phase-6/README.md)
- **Suites:** `U-BUS`, `U-MEM`, `U-UART`, `U-GPIO`, `U-TMR`, `U-INTC`, `U-RST`

![UART frame](uart-frame.svg)

Made with `make wave TEST=U-UART-04` and `scripts/wave_svg.py`. `U-UART-04` checks that every edge falls on
its exact clock cycle.
