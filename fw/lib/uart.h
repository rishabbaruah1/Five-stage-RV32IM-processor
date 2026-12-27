/* UART driver: polled access, and interrupt-driven access through ring buffers.
 * Use only one of the two styles at a time. */
#ifndef UART_H
#define UART_H

#include <stdbool.h>
#include <stdint.h>

#define UART_BAUD 115200u

/* Polled (uart.c) */
void uart_init(uint32_t baud);
void uart_put(uint8_t byte);           /* waits for space */
uint8_t uart_get(void);                /* waits for data */
bool uart_try_get(uint8_t *byte);
void uart_flush(void);                 /* waits until everything has been sent */
uint32_t uart_take_errors(void);       /* returns and clears UART_STATUS_ERRORS bits */

/* Interrupt-driven (uart_buffered.c). Call after uart_init(). */
#define UART_BUFFER_SIZE 256u          /* power of two; holds one byte less */
void uart_buffered_init(void);
bool uart_buffered_put(uint8_t byte);  /* false if the buffer is full */
bool uart_buffered_get(uint8_t *byte); /* false if nothing was received */
uint32_t uart_buffered_dropped(void);  /* received bytes lost to a full buffer */

#endif
