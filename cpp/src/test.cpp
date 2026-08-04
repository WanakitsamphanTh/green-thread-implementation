#include "GThread.h"
#include <iomanip>
#include <iostream>
#include <string>
#include <vector>

using namespace std;

int writer(string thread_name, int ms, Channel<string>& ch){
    string s = "Hello";
    try {
        ch << s yield;
        gt_sleep_msec(ms);
        s = "World";
        ch << s yield;
        gt_sleep_msec(ms);
        s = "From";
        ch << s yield;
        gt_sleep_msec(ms);
        s = thread_name;
        ch << s yield;
        gt_sleep_msec(ms);
    } catch(int& error){
        if(error == -4) 
                return 0;
        cout << "[" << thread_name << "] error " << error << endl;
    }
    return 0;
}

int reader(string thread_name, Channel<string>& ch){
    string s;
    for(;;){
        try {
            auto start = (uint64_t) time_nanosec();
            ch >> s;
            auto end = (uint64_t) time_nanosec();
            cout << thread_name << " received " << s << " in " << setprecision(6) << (double)(end - start) / 1000000 << " ms" << endl yield;
        } catch(int error){
            if(error == -4) 
                return 0;
            cout << "[" << thread_name << "] error " << error << endl;
            return error;
        }
    }
    return 0;
}

int main(){
    gt_init();
    Channel<string> ch yield;
    GThread rt(reader, string("reader"), ch) yield;
    GThread w1(writer, string("writer 1"), 300, ch) yield;
    GThread w2(writer, string("writer 2"), 500, ch) yield;

    rt.join();

    return 0;
}