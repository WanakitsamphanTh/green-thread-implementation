#include "gt.h"
#include "channel.h"
#include <unistd.h>
#include <stdio.h>

struct thread_arg {
    chan_t ch;
    const char *thread_name;
    int n;
};

void reader_fn(void*);
void writer_fn(void*);

int main(){
    gt_init();

    chan_t ch = channel_open(4, 1);
    struct thread_arg t1_arg = (struct thread_arg){.ch = ch, .thread_name = "Reader", .n = 0};
    struct thread_arg t2_arg = (struct thread_arg){.ch = ch, .thread_name = "Writer 1", .n = 10};
    struct thread_arg t3_arg = (struct thread_arg){.ch = ch, .thread_name = "Writer 2", .n = 100};

    gt_t reader = gt_new(&reader_fn, &t1_arg);
    gt_t writer_1 = gt_new(&writer_fn, &t3_arg);
    gt_t writer_2 = gt_new(&writer_fn, &t2_arg);

    gt_join(writer_2);
    return 100;
}

void reader_fn(void* t_arg){
    struct thread_arg* arg = (struct thread_arg*) t_arg;
    int value;
    for(int i = 0; i < 10; i++){
        long int start = time_nanosec();
        printf("[%s] reading...\n", arg->thread_name);
        int result = channel_read(arg->ch, &value);
        long int end = time_nanosec() yield;
        if(result == -1){
            printf("[%s] deadlock....\n", arg->thread_name);
            gt_exit(0);
        }
        printf("[%s] %d/10 read %03d (waited for %ld nanoseconds) (returned %d)\n", arg->thread_name, i+1, value, end - start, result) yield;
    }
    gt_exit(0);
}
void writer_fn(void* t_arg){
    struct thread_arg* arg = (struct thread_arg*) t_arg;
    for(int i = 0; i < 10; i++){
        long int start = time_nanosec();
        arg->n += i;
        printf("[%s] writing...\n", arg->thread_name);
        int result = channel_write(arg->ch, &arg->n) yield;
        long int end = time_nanosec();
        if(result == -1){
            printf("[%s] deadlock....\n", arg->thread_name);
            gt_exit(0);
        }
        printf("[%s] wrote %03d (waited for %ld nanoseconds) (returned %d)\n", arg->thread_name, arg->n, end - start, result) yield;
        gt_sleep_msec(10);
    }
    gt_exit(0);
}