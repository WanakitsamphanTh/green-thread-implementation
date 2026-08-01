#pragma once
#include <tuple>
#include "gt.h"
#include <channel.h>

using std::tuple;

class GThread {
    gt_t thread;

    template<class F, class... Args>
    class GThreadGenerator {
        F handler;
        tuple<Args...> args;

    public:
        GThreadGenerator(F&& func, Args&&... args): 
            handler(std::forward<F>(func)), 
            args(std::forward<Args>(args)...) 
        {}

        static void entry(void* generator){
            auto* gen = static_cast<GThreadGenerator*>(generator);
            int ret = std::apply(gen->handler, gen->args);
            delete gen;
            gt_exit(ret);
        }

        gt_t operator()() {
            return gt_new(entry, this);
        }
    };
public:
    template<class F, class... Args>
    GThread(F&& func, Args&&... args) {
        //using Generator = GThreadGenerator<std::decay_t<F>, std::decay_t<Args>...>;
        using Generator = GThreadGenerator<F, Args...>;
        auto *generator = new Generator(std::forward<F>(func), std::forward<Args>(args)...);
        thread = (*generator)();
        if(thread == nullptr) {
            delete generator;
            throw gt_error();
        }
    }
    GThread(const GThread&) = delete;
    GThread(GThread&& other) : thread(other.thread) {
        other.thread = nullptr;
    }

    void join() {
        if(thread != nullptr)
            gt_join(thread);
    }
};

template <class T>
class Channel {
    chan_t channel;
public:
    Channel(const Channel& ch): channel(ch.channel){}
    Channel(size_t capacity) : channel(channel_open(sizeof(T), capacity)) {}
    Channel() : Channel(1) {}
    Channel& operator<<(const T& value) {
        T tmp = value;
        auto error = channel_write(channel, (void*) &tmp);
        if(error != 0)
            throw error;
        return *this;
    }
    Channel& operator>>(T& value) {
        T tmp;
        auto error = channel_read(channel, (void*) &tmp);
        if(error != 0)
            throw error;
        value = tmp;
        return *this;
    }
    void close(){
        channel_close(channel);
    }
};
