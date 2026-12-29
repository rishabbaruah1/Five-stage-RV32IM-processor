#include "FreeRTOS.h"
#include "soc.h"
#include "task.h"

static volatile unsigned progress;

static void worker(void *arg)
{
    (void)arg;
    for (;;) {
        ++progress;
        GPIO_OUT = progress;
        vTaskDelay(2);
    }
}

static void monitor(void *arg)
{
    (void)arg;
    unsigned previous = 0;
    for (unsigned i = 1; i <= 10; ++i) {
        vTaskDelay(5);
        unsigned now = progress;
        if (now <= previous || xTaskGetTickCount() < i * 5)
            INFO_TEST = 3;
        previous = now;
        INFO_SCRATCH = i;
    }
    INFO_TEST = 1;
    for (;;)
        vTaskDelay(1000);
}

int main(void)
{
    GPIO_OE = PINS_LEDS_LOW;
    if (xTaskCreate(worker, "LED", 256, NULL, 1, NULL) == pdPASS &&
        xTaskCreate(monitor, "check", 256, NULL, 2, NULL) == pdPASS)
        vTaskStartScheduler();
    INFO_TEST = 5;
    return 1;
}
