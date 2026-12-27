/* Machine timer driver. */
#ifndef TIMER_H
#define TIMER_H

#include <stdint.h>

uint64_t timer_now(void);                      /* clock cycles since reset */
void timer_set_deadline(uint64_t deadline);
uint32_t timer_cycles_from_us(uint32_t us);    /* at most 1 second */

/* The unit conversion takes about 800 cycles without a hardware divider, so at
 * 50 MHz shorter delays than 16 us are not possible. */
void timer_delay_us(uint32_t us);

/* Calls tick() from the timer interrupt every `period` cycles. Deadlines are
 * computed from each other, so late handling does not accumulate as drift. */
void timer_start_periodic(uint32_t period, void (*tick)(void));
void timer_stop(void);

#endif
