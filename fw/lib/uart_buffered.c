/* Each ring buffer has one writer and one reader, the interrupt handler and the
 * main program, and each side changes only its own index. No locking is needed
 * for the data. */
#include "soc.h"
#include "trap.h"
#include "uart.h"

struct ring {
    volatile uint32_t head;  /* next slot to write */
    volatile uint32_t tail;  /* next slot to read */
    volatile uint8_t  data[UART_BUFFER_SIZE];
};

static struct ring rx, tx;
static volatile uint32_t dropped;

static bool ring_put(struct ring *ring, uint8_t byte)
{
    uint32_t next = (ring->head + 1) % UART_BUFFER_SIZE;
    if (next == ring->tail) {
        return false;
    }
    ring->data[ring->head] = byte;
    ring->head = next;
    return true;
}

static bool ring_get(struct ring *ring, uint8_t *byte)
{
    if (ring->head == ring->tail) {
        return false;
    }
    *byte = ring->data[ring->tail];
    ring->tail = (ring->tail + 1) % UART_BUFFER_SIZE;
    return true;
}

static void uart_handler(void)
{
    uint8_t byte;

    while (uart_try_get(&byte)) {
        if (!ring_put(&rx, byte)) {
            dropped++;
        }
    }
    if (UART_STATUS & UART_STATUS_TX_EMPTY) {
        for (uint32_t space = UART_FIFO_DEPTH; space != 0; space--) {
            if (!ring_get(&tx, &byte)) {
                UART_CTRL &= ~UART_CTRL_TX_IRQ;  /* nothing left to send */
                break;
            }
            UART_DATA = byte;
        }
    }
}

void uart_buffered_init(void)
{
    irq_set_handler(IRQ_UART, 0);
    rx.head = rx.tail = tx.head = tx.tail = 0;
    dropped = 0;
    UART_CTRL |= UART_CTRL_RX_IRQ;
    irq_set_handler(IRQ_UART, uart_handler);
}

bool uart_buffered_put(uint8_t byte)
{
    if (!ring_put(&tx, byte)) {
        return false;
    }
    /* The handler also changes UART_CTRL, so this update must not be split. */
    uint32_t previous = irq_global_disable();
    UART_CTRL |= UART_CTRL_TX_IRQ;
    irq_global_restore(previous);
    return true;
}

bool uart_buffered_get(uint8_t *byte)
{
    return ring_get(&rx, byte);
}

uint32_t uart_buffered_dropped(void)
{
    return dropped;
}
