#pragma once
#include <stddef.h>
#include <stdint.h>
#define HAS_FLOAT         0
#define HAS_TIME_H        0
#define HAS_STDIO         0
#define HAS_PRINTF        0
#define HAS_C99           0
#define MULTITHREAD       1
#define MAIN_HAS_NOARGC   0
#define MAIN_HAS_NORETURN 0
#define MEM_METHOD        MEM_STACK
#define SEED_METHOD       SEED_VOLATILE
#define MEM_LOCATION      "stack"
#define COMPILER_VERSION  __VERSION__
#define COMPILER_FLAGS    FLAGS_STR
#define align_mem(x)      ((void *)(((uintptr_t)(x) + 3u) & ~3u))
typedef signed short ee_s16;
typedef unsigned short ee_u16;
typedef signed int ee_s32;
typedef unsigned int ee_u32;
typedef unsigned char ee_u8;
typedef uintptr_t ee_ptr_int;
typedef unsigned int ee_size_t;
typedef uint32_t CORE_TICKS;
typedef struct {
    ee_u8 portable_id;
} core_portable;
extern ee_u32 default_num_contexts;
void portable_init(core_portable *, int *, char **);
void portable_fini(core_portable *);
int ee_printf(const char *, ...);
