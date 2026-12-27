/* RV32I has no multiply or divide. GCC must therefore call its software
 * routines, which proves that the RV32I build of libgcc is installed.
 * The operands are volatile so the result cannot be computed at build time. */
#include <stdint.h>

static volatile uint32_t dividend = 1234u;
static volatile uint32_t factor = 77u;

int main(void)
{
    return (int)((dividend * factor) / 7u);
}
