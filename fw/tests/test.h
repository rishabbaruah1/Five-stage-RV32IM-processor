/* Reporting for the firmware tests. The result goes to the UART for a person or
 * the board test script, and to the TEST register for the simulator. */
#ifndef TEST_H
#define TEST_H

#include <stdbool.h>
#include <stdint.h>

void test_begin(const char *name);
void test_check(bool passed, uint32_t line);
void __attribute__((noreturn)) test_pass(void);

#define CHECK(condition) test_check((condition), __LINE__)

/* A xorshift generator: repeatable test data without a table. */
uint32_t test_random(uint32_t *state);

#endif
