#pragma once
#include <stdint.h>

typedef gt_async_file_t *gt_file_t;

gt_file_t gt_openf(const char* name, int mode);
void gt_closef(gt_file_t);

int gt_read(gt_file_t, void* buffer, size_t size);
int gt_write(gt_file_t, void* buffer, size_t size);
int gt_bwrite(gt_file_t, uint8_t);
uint8_t gt_bread(gt_file_t);
#define gt_putchar gt_bwrite
#define gt_getchar gt_bread

#define gt_readone(file, dst) gt_read(file, &dst, sizeof(dst))
#define gt_writeone(file, src) gt_read(file, &src, sizeof(src))