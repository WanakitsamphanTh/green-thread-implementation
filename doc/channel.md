# Channel
A channel is a conduit through which multiple threads communicate with one another. All read and write operation is atomic, allowing multiple threads to synchronize. A channel is weakly typed, meaning that while the target buffer can be any types, read/write operations only perform based on the size of the given type.
```c
channel_t channel_open(size_t elem_size, size_t elem_count);
#define channel(type, count) (channel_open(sizeof(type), count))
```
**parameter** element size and maximun number of elements
**return value** NULL if allocation failed or the pointer to the newly created channel.

```c
int channel_read(channel_t ch, void* dst);
```
**parameter** channel pointer in `ch`, and destination buffer in `dst`
**return value** 0 if the operation is successful. negative error code on failures
This function performs atomic read. If there is nothing in the buffer(unread count = 0), the thread is blocked and added to reader queue. 

```c
int channel_write(channel_t, const void* src);
```
**parameter** channel pointer in `ch`, and source buffer in `dst`
**return value** 0 if the operation is successful. negative error code on failures
This function performs atomic write. It writes into the current offset and moves the wrieable offset the size of element. If the buffer is full (unread count == len), the thread is blocked and added into the writer queue.
