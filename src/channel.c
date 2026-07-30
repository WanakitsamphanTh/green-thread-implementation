#include "channel.h"
#include "structure.h"

struct _channel_t {
    size_t elem_size;
    size_t buffer_size;
    size_t write_offset;
    size_t read_offset;

    queue_t write_queue;
    queue_t read_queue;

    void* buffer    
};

channel_t channel_open(size_t elem_size, size_t elem_count){
    channel_t ch = malloc(sizeof(_channel_t) + elem_size * elem_count);
    ch->elem_size = elem_size;
    ch->elem_count = elem_count;
    ch->write_offset = 0;
    ch->read_offset = 0;
    queue_init(&ch->write_queue);
    queue_init(&ch->read_queue);
    return ch;
}

int channel_read(channel_t, void* dst){
    if(ch->read_queue == ch->write_queue){
        enqueue(&ch->read_queue, gt_self());
        gt_yield();
    }
}
int channel_write(channel_t, const void* src);
void channel_close(channel_t);