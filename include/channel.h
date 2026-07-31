# pragma once
#include <stddef.h>

typedef struct channel_t* chan_t;

chan_t channel_open(size_t, size_t);
#define channel(type) (channel_open(sizeof(type), 1))
#define multichannel(type, n) (channel_open(sizeof(type), n))

int channel_read(chan_t, void* dst);
int channel_write(chan_t, const void* src);
void channel_close(chan_t);
