# Channel
```python
def new_channel(elem_size: size_t) -> channel_t* :
    ch = malloc(sizeof(channel_t))
    if ch == NULL:
        return NULL
    ch.initialize()
    return ch

def write_channel(ch, buf):
    if ch.is_locked:
        ch.add_to_write_list(gt_self()) # triggered when preceding wrote operations finish
        yield()
    ch.lock()

    if ch.write_pos >= ch.capacity:
        ch.update_capacity()
        ch.reallocate()
    memset(ch.buffer, buf, ch.elem_size)
    ch.write_buf += ch.elem_size

    
    ch.release()
    ch.wake_reader()
    ch.wake_writer()

def read_channel(ch, buf):
    if ch.is_locked:
        ch.add_to_read_list(gt_self()) # triggered when preceding read operations finish
        yield()
    ch.lock()
    if ch.read_pos == ch.write_pos:
        ch.release()
        ch.add_to_read_list(gt_self()) #triggered when write operation happens
        yield()
    
    memset(buf, ch.buffer + ch.read_pos, ch.elem_size)
    ch.read_pos += ch.elem_size

    if ch.read_pos == ch.write_pos:
        ch.read_pos = 0
        ch.write_pos = 0

    ch.release()
    ch.wake_reder()

```