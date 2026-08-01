#pragma once
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif
typedef void (*handler_t)(void* args);
typedef struct gt_thread_t *gt_t;
typedef int gt_error_t;

void gt_init(void);
gt_t gt_new(handler_t handler, void* args);

void gt_yield(void);
#define yield ; gt_yield()

void gt_exit(int code);
void gt_join(gt_t thread);
gt_t gt_self(void);
gt_error_t gt_error(void);

void gt_sleep(uint64_t nanoseconds);

#define gt_sleep_msec(msec) gt_sleep(msec * 1000000);
#define gt_sleep_sec(sec) gt_sleep_msec(sec * 1000);

void gt_abort(gt_t gt);
uint64_t time_nanosec(void);

void gt_start(int argc, char** argv, handler_t main);
void gt_shutdown();

#ifdef __cplusplus
}
#endif