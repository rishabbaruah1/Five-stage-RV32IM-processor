/* Hardware addresses and register fields. Described in docs/registers.md. */
#ifndef SOC_H
#define SOC_H

#include <stdint.h>

#define REG32(address) (*(volatile uint32_t *)(address))

/* Memory map */
#define ROM_BASE    0x00001000u
#define TIMER_BASE  0x02000000u
#define UART_BASE   0x10000000u
#define GPIO_BASE   0x10001000u
#define INTC_BASE   0x10002000u
#define INFO_BASE   0x10003000u
#define RAM_BASE    0x80000000u
#define RAM_SIZE    0x00010000u
#define IMAGE_BASE  0x80002000u  /* programs are linked here, above the stack */

/* UART */
#define UART_DATA     REG32(UART_BASE + 0x00)
#define UART_STATUS   REG32(UART_BASE + 0x04)
#define UART_CTRL     REG32(UART_BASE + 0x08)
#define UART_BAUDDIV  REG32(UART_BASE + 0x0C)

#define UART_DATA_EMPTY        (1u << 31)
#define UART_STATUS_RX_READY   (1u << 0)
#define UART_STATUS_TX_EMPTY   (1u << 1)
#define UART_STATUS_TX_FULL    (1u << 2)
#define UART_STATUS_TX_IDLE    (1u << 3)
#define UART_STATUS_OVERRUN    (1u << 4)
#define UART_STATUS_FRAME      (1u << 5)
#define UART_STATUS_OVERFLOW   (1u << 6)
#define UART_STATUS_ERRORS     (UART_STATUS_OVERRUN | UART_STATUS_FRAME | UART_STATUS_OVERFLOW)
#define UART_CTRL_TX_ENABLE    (1u << 0)
#define UART_CTRL_RX_ENABLE    (1u << 1)
#define UART_CTRL_RX_IRQ       (1u << 2)
#define UART_CTRL_TX_IRQ       (1u << 3)
#define UART_CTRL_LOOPBACK     (1u << 4)
#define UART_FIFO_DEPTH        16u

/* GPIO */
#define GPIO_IN       REG32(GPIO_BASE + 0x00)
#define GPIO_OUT      REG32(GPIO_BASE + 0x04)
#define GPIO_OE       REG32(GPIO_BASE + 0x08)
#define GPIO_SET      REG32(GPIO_BASE + 0x0C)
#define GPIO_CLR      REG32(GPIO_BASE + 0x10)
#define GPIO_RISE_IE  REG32(GPIO_BASE + 0x14)
#define GPIO_FALL_IE  REG32(GPIO_BASE + 0x18)
#define GPIO_IRQ_STAT REG32(GPIO_BASE + 0x1C)

/* Pin assignment on the Basys 3 */
#define PINS_LEDS         0xF00000FFu  /* LEDs 0-7 and 8-11 */
#define PINS_LEDS_LOW     0x000000FFu
#define PINS_SWITCHES     0x0000FF00u
#define PIN_BOOT_LOADER   (1u << 15)   /* switch 7 */
#define PIN_BUTTON_UP     (1u << 16)
#define PIN_BUTTON_LEFT   (1u << 17)
#define PIN_BUTTON_RIGHT  (1u << 18)
#define PIN_BUTTON_DOWN   (1u << 19)
#define PINS_BUTTONS      0x000F0000u
#define PINS_PMOD         0x0FF00000u
#define PMOD_SHIFT        20u
#define LEDS_HIGH_SHIFT   28u

/* Interrupt controller */
#define INTC_PENDING  REG32(INTC_BASE + 0x00)
#define INTC_ENABLE   REG32(INTC_BASE + 0x04)

/* System information */
#define INFO_ID       REG32(INFO_BASE + 0x00)
#define INFO_CLK_HZ   REG32(INFO_BASE + 0x04)
#define INFO_SCRATCH  REG32(INFO_BASE + 0x08)
#define INFO_TEST     REG32(INFO_BASE + 0x0C)
#define INFO_ID_VALUE 0x52563332u

/* Timer */
#define TIMER_MSIP        REG32(TIMER_BASE + 0x0000)
#define TIMER_MTIMECMP_LO REG32(TIMER_BASE + 0x4000)
#define TIMER_MTIMECMP_HI REG32(TIMER_BASE + 0x4004)
#define TIMER_MTIME_LO    REG32(TIMER_BASE + 0xBFF8)
#define TIMER_MTIME_HI    REG32(TIMER_BASE + 0xBFFC)

#endif
