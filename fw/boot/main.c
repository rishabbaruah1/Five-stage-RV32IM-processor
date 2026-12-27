/* Boot ROM: starts the program in RAM, or loads a new one over the UART first.
 *
 * Load frame, all words little-endian:
 *   "RV32"  length  entry  payload[length]  CRC-32 of length, entry and payload
 *
 * Every frame is answered with one letter, and after an error the loader waits
 * for the next frame. The host may send a frame at any time: bytes before the
 * "RV32" marker are ignored. */
#include <stdbool.h>
#include <stdint.h>

#include "crc32.h"
#include "print.h"
#include "soc.h"
#include "timer.h"
#include "uart.h"

#define REPLY_OK      'K'
#define REPLY_LENGTH  'L'  /* the length or entry address is not usable */
#define REPLY_CRC     'C'
#define REPLY_TIMEOUT 'T'  /* the sender stopped in the middle of a frame */

#define FRAME_MARKER  0x32335652u  /* "RV32" in the order of arrival */
#define TIMEOUT_US    500000u
#define IMAGE_LIMIT   (RAM_BASE + RAM_SIZE)

struct receiver {
    uint32_t crc;
    uint32_t timeout_cycles;
    bool     timed_out;
};

static uint8_t receive_byte(struct receiver *rx)
{
    uint8_t byte = 0;
    uint32_t start = TIMER_MTIME_LO;

    while (!rx->timed_out && !uart_try_get(&byte)) {
        rx->timed_out = TIMER_MTIME_LO - start > rx->timeout_cycles;
    }
    rx->crc = crc32_update(rx->crc, byte);
    return byte;
}

static uint32_t receive_word(struct receiver *rx)
{
    uint32_t word = 0;
    for (uint32_t shift = 0; shift < 32; shift += 8) {
        word |= (uint32_t)receive_byte(rx) << shift;
    }
    return word;
}

static void wait_for_marker(void)
{
    uint32_t last_bytes = 0;
    while (last_bytes != FRAME_MARKER) {
        last_bytes = (last_bytes >> 8) | ((uint32_t)uart_get() << 24);
    }
}

/* Returns the reply letter and, if it is REPLY_OK, the entry address. */
static char receive_frame(uint32_t *entry)
{
    struct receiver rx = {
        .crc = CRC32_INIT,
        .timeout_cycles = timer_cycles_from_us(TIMEOUT_US),
    };

    uint32_t length = receive_word(&rx);
    *entry = receive_word(&rx);
    if (rx.timed_out) {
        return REPLY_TIMEOUT;
    }
    if (length == 0 || length % 4 != 0 || length > IMAGE_LIMIT - IMAGE_BASE ||
        *entry % 4 != 0 || *entry < IMAGE_BASE || *entry - IMAGE_BASE >= length) {
        return REPLY_LENGTH;
    }
    for (uint32_t address = IMAGE_BASE; address < IMAGE_BASE + length; address += 4) {
        REG32(address) = receive_word(&rx);
        if (rx.timed_out) {
            return REPLY_TIMEOUT;
        }
    }
    uint32_t expected = ~rx.crc;
    uint32_t received = receive_word(&rx);
    if (rx.timed_out) {
        return REPLY_TIMEOUT;
    }
    return (received == expected) ? REPLY_OK : REPLY_CRC;
}

uint32_t boot_main(void);
uint32_t boot_main(void)
{
    uint32_t entry = IMAGE_BASE;
    char reply;

    if (!(GPIO_IN & PIN_BOOT_LOADER)) {
        return entry;
    }
    uart_init(UART_BAUD);
    print_text("rv32-soc loader\n");
    do {
        wait_for_marker();
        reply = receive_frame(&entry);
        uart_put((uint8_t)reply);
    } while (reply != REPLY_OK);
    uart_flush();
    return entry;
}
