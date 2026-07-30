#include "gt.h"
#include <unistd.h>
#include <stdio.h>

void f(void* arg){
    int dur = *(int*) arg;
    printf("[%p] going to sleep\n", gt_self());
    gt_sleep(dur);
    printf("[%p] woke up\n", gt_self());
    gt_exit(0);
}

void g(void* _){
    for(int i = 0; i < 5; i++){
        printf("[%p] g: %d\n", gt_self(), i);
        gt_sleep(500);
    }
    printf("[%p] g: finished\n", gt_self());
    gt_exit(0);
}

int main(){
    gt_init();

    int dur_1 = 1600;
    int dur_2 = 800;
    if(!gt_new(&f, &dur_1))
        printf("Thread error: %d", gt_error());
    gt_yield();
    if(!gt_new(&f, &dur_2))
        printf("Thread error: %d", gt_error());
    gt_yield();

    gt_t main_thread = gt_new(&g ,NULL);
    if(!main_thread) 
        printf("Main thread error: %d", gt_error());
    printf("main thread %p", main_thread);
    gt_join(main_thread);

    printf("all threads removed\n");
    return 0;
}