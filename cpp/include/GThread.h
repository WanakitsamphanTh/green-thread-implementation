#pragma once
#include <tuple>
#include "gt.h"
#include <channel.h>
#include <type_traits>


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
    Channel(size_t capacity) {
        if constexpr(std::is_trivially_copyable_v<T>) {
            channel = channel_open(sizeof(T), capacity);
        }
        else {
            channel = channel_open(sizeof(T*), capacity);
        }
    }
    Channel() : Channel(1) {}
    Channel& operator<<(const T& value) {
        int error;
        if constexpr(std::is_trivially_copyable_v<T>) {
            error = channel_write(channel, (void*) &value);
            if(error != 0)
                throw error;
        } else {
            T* ptr = new T(value);
            error = channel_write(channel, (void*) &ptr);
            if(error != 0){
                delete ptr;
                throw error;
            }
        }
        return *this;
    }
    Channel& operator<<(T&& value) {
        int error;
        if constexpr(std::is_trivially_copyable_v<T>) {
            error = channel_write(channel, (void*) &value);
            if(error != 0)
                throw error;
        } else {
            T* ptr = new T(std::move(value));
            error = channel_write(channel, (void*) &ptr);
            if(error != 0){
                delete ptr;
                throw error;
            }
        }
        return *this;
    }
    Channel& operator>>(T& ref) {
        int error;
        if constexpr(std::is_trivially_copyable_v<T>) {
            error = channel_read(channel, (void*) &ref);
        } else {
            T* ptr;
            error = channel_read(channel, (void*) &ptr);
            ref = std::move(*ptr);
            delete ptr;
        }
        if(error != 0)
            throw error;
        return *this;
    }
    void close(){
        channel_close(channel);
    }
};
