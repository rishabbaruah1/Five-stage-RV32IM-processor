/* Interrupt handlers and exception reporting. */
#ifndef TRAP_H
#define TRAP_H

#include <stdbool.h>
#include <stdint.h>

/* The two external sources come first and use their interrupt controller bit
 * numbers. */
enum irq_source { IRQ_UART, IRQ_GPIO, IRQ_SOFTWARE, IRQ_TIMER, IRQ_COUNT };

/* Installs a handler and enables the source. The handler must end the request
 * in the peripheral. A null handler disables the source. */
void irq_set_handler(enum irq_source source, void (*handler)(void));

void irq_global_enable(void);

/* For short critical sections: restore what irq_global_disable() returned. */
uint32_t irq_global_disable(void);
void irq_global_restore(uint32_t previous);

/* Read or write one word at an address that may not exist. Return false if the
 * access faulted. */
bool probe_read(uint32_t address, uint32_t *value);
bool probe_write(uint32_t address, uint32_t value);

/* Runs an instruction sequence that is expected to raise an exception.
 * trap_expect() arms it, the handler records the cause and skips the
 * instruction, and trap_taken() returns the record. */
struct trap_record {
    bool     taken;
    uint32_t cause;
    uint32_t epc;
    uint32_t value;
};
void trap_expect(void);
struct trap_record trap_taken(void);

#endif
