/* Text output over the polled UART. */
#ifndef PRINT_H
#define PRINT_H

#include <stdint.h>

void print_text(const char *text);     /* sends \n as \r\n */
void print_hex(uint32_t value);        /* always 8 digits, no prefix */
void print_decimal(uint32_t value);

#endif
