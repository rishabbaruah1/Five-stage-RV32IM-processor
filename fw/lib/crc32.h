/* CRC-32 as used by Ethernet and zlib. */
#ifndef CRC32_H
#define CRC32_H

#include <stdint.h>

#define CRC32_INIT 0xFFFFFFFFu

/* Start with CRC32_INIT and invert the final value. */
uint32_t crc32_update(uint32_t crc, uint8_t byte);

#endif
