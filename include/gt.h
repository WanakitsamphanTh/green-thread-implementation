#pragma once
#include <stdint.h>

typedef void (*handler_t)(void* args);
typedef struct gt_thread *gt_t;
typedef int gt_error_t;

void gt_init(void);
gt_t gt_new(handler_t handler, void* args);
void gt_yield(void);
void gt_exit(int code);
void gt_join(gt_t thread);
gt_t gt_self(void);
gt_error_t gt_error(void);

gt_t gt_sleep(int milliseconds);
gt_t gt_abort(gt_t gt);
int time_msec(void);

/*
typedef struct {
    size_t size;
    int pipe[2];
} channel_t;

channel_t* _channel(size_t);
#define channel_open(type) (_channel(sizeof(type)))
int channel_read(channel_t*, void* dst);
int channel_write(channel_t*, const void* src);
void channel_close(channel_t*);
*/