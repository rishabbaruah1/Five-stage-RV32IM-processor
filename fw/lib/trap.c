#include "trap.h"

#include "csr.h"
#include "print.h"
#include "soc.h"
#include "uart.h"

static void (*handlers[IRQ_COUNT])(void);
static volatile bool trap_armed;
static volatile struct trap_record record;

/* Prints the cause and stops. Used for exceptions nobody expected. */
static void __attribute__((noreturn)) report_and_stop(uint32_t cause)
{
    uart_flush();
    print_text("\nException: mcause=");
    print_hex(cause);
    print_text(" mepc=");
    print_hex(csr_read(mepc));
    print_text(" mtval=");
    print_hex(csr_read(mtval));
    print_text("\n");
    uart_flush();
    INFO_TEST = 0xFFFFFFFFu;
    for (;;) {
        wait_for_interrupt();
    }
}

static void call_handler(enum irq_source source, uint32_t cause)
{
    if (handlers[source] == 0) {
        report_and_stop(cause);
    }
    handlers[source]();
}

/* Called by trap_entry. */
void trap_dispatch(uint32_t cause);
void trap_dispatch(uint32_t cause)
{
    switch (cause) {
    case MCAUSE_INTERRUPT | 11: {
        uint32_t active = INTC_PENDING & INTC_ENABLE;
        if (active & (1u << IRQ_UART)) {
            call_handler(IRQ_UART, cause);
        }
        if (active & (1u << IRQ_GPIO)) {
            call_handler(IRQ_GPIO, cause);
        }
        break;
    }
    case MCAUSE_INTERRUPT | 7:
        call_handler(IRQ_TIMER, cause);
        break;
    case MCAUSE_INTERRUPT | 3:
        call_handler(IRQ_SOFTWARE, cause);
        break;
    default:
        if (!trap_armed) {
            report_and_stop(cause);
        }
        trap_armed = false;
        record.taken = true;
        record.cause = cause;
        record.epc = csr_read(mepc);
        record.value = csr_read(mtval);
        csr_write(mepc, record.epc + 4);  /* every instruction is 4 bytes long */
        break;
    }
}

void irq_set_handler(enum irq_source source, void (*handler)(void))
{
    uint32_t mie_bit = (source == IRQ_TIMER)    ? MIP_TIMER
                     : (source == IRQ_SOFTWARE) ? MIP_SOFTWARE
                                                : MIP_EXTERNAL;
    uint32_t previous = irq_global_disable();

    handlers[source] = handler;
    if (mie_bit == MIP_EXTERNAL) {
        uint32_t source_bit = 1u << source;
        INTC_ENABLE = handler ? (INTC_ENABLE | source_bit) : (INTC_ENABLE & ~source_bit);
        csr_set(mie, MIP_EXTERNAL);
    } else if (handler) {
        csr_set(mie, mie_bit);
    } else {
        csr_clear(mie, mie_bit);
    }
    irq_global_restore(previous);
}

void irq_global_enable(void)
{
    csr_set(mstatus, MSTATUS_MIE);
}

uint32_t irq_global_disable(void)
{
    uint32_t previous;
    __asm__ volatile("csrrci %0, mstatus, 8" : "=r"(previous) : : "memory");
    return previous & MSTATUS_MIE;
}

void irq_global_restore(uint32_t previous)
{
    csr_set(mstatus, previous);
}

void trap_expect(void)
{
    record.taken = false;
    trap_armed = true;
}

struct trap_record trap_taken(void)
{
    trap_armed = false;
    return (struct trap_record){
        .taken = record.taken, .cause = record.cause, .epc = record.epc, .value = record.value,
    };
}

bool probe_read(uint32_t address, uint32_t *value)
{
    trap_expect();
    *value = REG32(address);
    return !trap_taken().taken;
}

bool probe_write(uint32_t address, uint32_t value)
{
    trap_expect();
    REG32(address) = value;
    return !trap_taken().taken;
}
