#pragma once
#define configUSE_PREEMPTION                    1
#define configUSE_IDLE_HOOK                     0
#define configUSE_TICK_HOOK                     0
#define configCPU_CLOCK_HZ                      50000000UL
#define configTICK_RATE_HZ                      1000
#define configMAX_PRIORITIES                    4
#define configMINIMAL_STACK_SIZE                256
#define configTOTAL_HEAP_SIZE                   12288
#define configMAX_TASK_NAME_LEN                 12
#define configUSE_16_BIT_TICKS                  0
#define configUSE_TIMERS                        0
#define configUSE_MUTEXES                       0
#define configMTIME_BASE_ADDRESS                0x0200bff8
#define configMTIMECMP_BASE_ADDRESS             0x02004000
#define configISR_STACK_SIZE_WORDS              256
#define configUSE_PORT_OPTIMISED_TASK_SELECTION 0
#define INCLUDE_vTaskDelay                      1
