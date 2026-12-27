#include "crc32.h"

#define CRC32_POLYNOMIAL 0xEDB88320u  /* reflected form */

uint32_t crc32_update(uint32_t crc, uint8_t byte)
{
    crc ^= byte;
    for (int bit = 0; bit < 8; bit++) {
        crc = (crc >> 1) ^ ((crc & 1u) ? CRC32_POLYNOMIAL : 0u);
    }
    return crc;
}
