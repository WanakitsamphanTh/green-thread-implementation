#include "GThread.h"
#include <iomanip>
#include <iostream>
#include <string>
#include <vector>

using namespace std;

int writer(string thread_name, int ms, Channel<int>& ch){
    for(int i = 0; i < 20; i++){
        auto start = (uint64_t) time_nanosec();
        ch << (ms + i);
        auto end = (uint64_t) time_nanosec();
        cout << thread_name << " writes " << ms + i << " in " << setprecision(6) << (double)(end - start) / 1000000 << " ms" << endl yield;
        gt_sleep_msec(ms);
    }
    return 0;
}

int reader(string thread_name, Channel<int>& ch){
    int i;
    for(;;){
        try {
            auto start = (uint64_t) time_nanosec();
            ch >> i;
            auto end = (uint64_t) time_nanosec();
            cout << thread_name << " received " << i << " in " << setprecision(6) << (double)(end - start) / 1000000 << " ms" << endl yield;
        } catch(int error){
            cout << "Error: " << error << endl;
            return error;
        }
    }
    return 0;
}

int _main(){
    gt_init();
    Channel<int> ch yield;
    GThread w1(writer, string("writer 1"), 300, ch) yield;
    GThread rt(reader, string("reader"), ch) yield;
    GThread w2(writer, string("writer 2"), 500, ch) yield;

    rt.join();

    return 0;
}