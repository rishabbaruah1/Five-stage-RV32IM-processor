/* How riscv-arch-test programs end and print on core_tb. See core_tb.sv. */
#ifndef _RVMODEL_MACROS_H
#define _RVMODEL_MACROS_H

#define STANDARD_SM_SUPPORTED
#define RVMODEL_DATA_SECTION

/* No memory answers at this address. */
#define RVMODEL_ACCESS_FAULT_ADDRESS 0x40000000

/* Count one check, because the testbench rejects a pass without any. */
#define RVMODEL_HALT_PASS   \
    li t0, 0xF0000000      ;\
    li t1, 1               ;\
    sw t1, 4(t0)           ;\
    sw t1, 0(t0)           ;\
1:  j  1b

#define RVMODEL_HALT_FAIL   \
    li t0, 0xF0000000      ;\
    li t1, 3               ;\
    sw t1, 0(t0)           ;\
1:  j  1b

#define RVMODEL_IO_WRITE_STR(_R1, _R2, _R3, _STR_PTR) \
    li   _R2, 0xF0000018   ;\
1:  lbu  _R1, 0(_STR_PTR)  ;\
    beqz _R1, 2f           ;\
    sw   _R1, 0(_R2)       ;\
    addi _STR_PTR, _STR_PTR, 1 ;\
    j    1b                ;\
2:

#define RVMODEL_INTERRUPT_LATENCY 10
#define RVMODEL_TIMER_INT_SOON_DELAY 100
#define RVMODEL_SET_MEXT_INT(_R1, _R2)
#define RVMODEL_CLR_MEXT_INT(_R1, _R2)
#define RVMODEL_SET_MSW_INT(_R1, _R2)
#define RVMODEL_CLR_MSW_INT(_R1, _R2)
#define RVMODEL_SET_SEXT_INT(_R1, _R2)
#define RVMODEL_CLR_SEXT_INT(_R1, _R2)
#define RVMODEL_SET_SSW_INT(_R1, _R2)
#define RVMODEL_CLR_SSW_INT(_R1, _R2)

#endif
