# pragma once
typedef struct channel_t *chan_t;
chan_t channel_open(size_t, size_t);
#define channel(type) (channel_open(sizeof(type)))
int channel_read(chan_t, void* dst);
int channel_write(chan_t, const void* src);
void channel_close(chan_t);
