#include "gt.h"
#include "channel.h"
#include <unistd.h>
#include <stdio.h>

struct thread_arg {
    chan_t ch;
    const char *thread_name;
    long int wait;
    int n;
};

void reader_fn(void*);
void writer_fn(void*);
void background_fn(void*);

int main(){
    gt_init();

    chan_t ch = channel(int);
    struct thread_arg t1_arg = (struct thread_arg){.ch = ch, .thread_name = "Reader", .n = 0, .wait = 0};
    struct thread_arg t2_arg = (struct thread_arg){.ch = ch, .thread_name = "Writer 1", .n = 10, .wait = 1};
    struct thread_arg t3_arg = (struct thread_arg){.ch = ch, .thread_name = "Writer 2", .n = 100, .wait = 2};

    gt_t reader = gt_new(&reader_fn, &t1_arg) yield;
    gt_t writer_1 = gt_new(&writer_fn, &t2_arg) yield;
    gt_t writer_2 = gt_new(&writer_fn, &t3_arg) yield;
    gt_t bg = gt_new(&background_fn, NULL) yield;

    gt_join(bg);
    return 100;
}

void reader_fn(void* t_arg){
    struct thread_arg* arg = (struct thread_arg*) t_arg;
    int value;
    const int times = 50;
    for(int i = 0; i < times; i++){
        uint64_t start = time_nanosec();
        printf("[%s] reading...\n", arg->thread_name);
        int result = channel_read(arg->ch, &value);
        uint64_t end = time_nanosec() yield;
        if(result == -1){
            printf("[%s] deadlock....\n", arg->thread_name);
            gt_exit(0);
        }
        printf("[%s] %d/%d read %03d (waited for %lu nanoseconds) (returned %d)\n", arg->thread_name, i+1, times, value, end - start, result) yield;
    }
    gt_exit(0);
}
void writer_fn(void* t_arg){
    struct thread_arg* arg = (struct thread_arg*) t_arg;
    for(int i = 0; i < 10; i++){
        uint64_t start = time_nanosec();
        arg->n += i;
        //printf("[%s] writing...\n", arg->thread_name);
        int result = channel_write(arg->ch, &arg->n) yield;
        uint64_t end = time_nanosec();
        if(result == -1){
            printf("[%s] deadlock....\n", arg->thread_name);
            gt_exit(0);
        }
        printf("[%s] wrote %03d (waited for %lu nanoseconds) (returned %d)\n", arg->thread_name, arg->n, end - start, result) yield;
        gt_sleep_msec(1000 * arg->wait);
    }
    printf("[%s] finished\n", arg->thread_name);
    gt_exit(0);
}

void background_fn(void* _){
    for(int i = 0; i < 30; i++){
        printf("\033[31m[background] time passed: %d secs\n\033[0m", i);
        gt_sleep_sec(1);
    }
}