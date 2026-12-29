/* March test of all RAM behind the program, then a byte and halfword pattern. */
#include "soc.h"
#include "test.h"

extern uint32_t __image_end[];

int main(void)
{
    volatile uint32_t *const first = __image_end;
    volatile uint32_t *const end = (uint32_t *)(RAM_BASE + RAM_SIZE);
    volatile uint32_t *word;
    uint32_t bad = 0;

    test_begin("memory");
    CHECK(end - first > 8 * 1024); /* covers more than half of the RAM */

    /* clang-format off */
    /* March C-: finds stuck bits, address faults and coupling between cells. */
    for (word = first; word < end; word++) { *word = 0; }
    for (word = first; word < end; word++) { bad += *word != 0;   *word = ~0u; }
    for (word = first; word < end; word++) { bad += *word != ~0u; *word = 0; }
    for (word = end; word-- > first;)      { bad += *word != 0;   *word = ~0u; }
    for (word = end; word-- > first;)      { bad += *word != ~0u; *word = 0; }
    for (word = first; word < end; word++) { bad += *word != 0; }
    /* clang-format on */
    CHECK(bad == 0);

    /* Every word holds its own address. */
    for (word = first; word < end; word++) {
        *word = (uint32_t)word;
    }
    for (word = first; word < end; word++) {
        bad += *word != (uint32_t)word;
    }
    CHECK(bad == 0);

    volatile uint8_t *bytes = (volatile uint8_t *)first;
    volatile uint16_t *halves = (volatile uint16_t *)first;
    for (uint32_t i = 0; i < 256; i++) {
        bytes[i] = (uint8_t)(i ^ 0x5Au);
    }
    for (uint32_t i = 0; i < 64; i++) {
        uint32_t b = (4u * i) ^ 0x5Au; /* bits 1:0 of the pattern are 2, 3, 0, 1 */
        uint32_t want = b | ((b ^ 1u) << 8) | ((b ^ 2u) << 16) | ((b ^ 3u) << 24);
        CHECK(first[i] == want);
        CHECK(halves[2 * i] == (uint16_t)want);
        CHECK(halves[2 * i + 1] == want >> 16);
    }
    for (uint32_t i = 0; i < 128; i++) {
        halves[i] = (uint16_t)(0x8000u | i);
    }
    for (uint32_t i = 0; i < 128; i++) {
        CHECK(bytes[2 * i] == i);
        CHECK(((volatile int8_t *)bytes)[2 * i + 1] == -128);
        CHECK(((volatile int16_t *)halves)[i] == (int16_t)(0x8000u | i));
    }
    test_pass();
}
