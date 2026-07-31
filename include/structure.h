#pragma once
#include <stdint.h>
#include <stddef.h>

typedef struct _queue_node_t {
    struct _queue_node_t *next;
} queue_node_t;

typedef struct _queue_t {
    queue_node_t *head;
    queue_node_t *tail;
} queue_t;

typedef struct {
    queue_t queue;
    int64_t (*cmp_fn)(queue_node_t*, queue_node_t*);
} priority_queue_t;

void enqueue(queue_t* q, queue_node_t* elem);
queue_node_t* dequeue(queue_t* q);
void priority_queue_init(priority_queue_t*, int64_t (*cmp_fn)(queue_node_t*, queue_node_t*));
void enqueue_priority(priority_queue_t* queue, queue_node_t* elem);

#define queue_init(q_ptr) do { q_ptr->head = q_ptr->tail = NULL; } while(0)
#define queue_node_init(node_ptr) do { node_ptr->next = NULL; } while(0)
#define container_of(node_ptr,type, member) ((type*)(node_ptr - offsetof(type, member)))