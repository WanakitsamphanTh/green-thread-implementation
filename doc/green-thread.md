# Green Thread
```c
typedef void (*handler_t)(void* args);
```
```c
void gt_init(void);
```
This function is called at the beginning of the program. The function is responsible for 
1. creating a thread context block for main
2. set main as the running thread
3. initializing the ready queue, the dead queue, and the sleeping queue

```c
gt_t gt_new(handler_t handler, void* args);
```
**parameters** `handler`the function to be executed, `args` a pointer to the argument passed into the function. \
**return value** thread id on success and `NULL` on failure \
This function is responsible for creating a new thread and allocate the stack. After thread creation, the newly created thread is added to the ready list. On the first launch, the `handler` is called with `args` passed as its parameter.

```c
void gt_yield(void);
```
This function is called when the current thread voluntarily give it cpu time to another thread to run. The flow follows this algorithm.
1. call the scheduler
2. if the scheduler returns NULL, return and continue the current thread because there is no ready thread.
3. set current thread as READY
4. add current thread to the ready queue
5. switch context

```c
void gt_exit(int code);
```
This function is the terminating point for a thread. Thread, this function can be either directly called by the running thread to terminate itself, or implicitly called after `return` statement. \
~~If the caller thread is the only running thread, it calls `gt_cleanup` and terminate the program. Quiting the main thread, either with return or `gt_exit` does not terminate other threads.~~
All joiner threads wake up as soon as the joint thread is terminated. \
The function follows the following algorithm:
1. release joiner threads from the queue
2. mark current thread as DEAD and add to dead queue
3. call the scheduler
4. if the scheduler returns NULL, terminate the program since there is no threads waiting to run
5. switch context

```c
void gt_join(gt_t thread);
```
Suspend the current thread until the joint thread is terminated. \
The function follows the following algorithm:
1. if the joint thread is the caller itself, return
2. if the joint thread is dead, return
3. mark current thread as BLOCKED
4. add current thread to the waiter queue of the target thread
4. call the scheduler
5. if the scheduler returns NULL (deadlock), restore the current thread and set erorr flag to deadlock
6. switch context

```c
gt_t gt_self(void);
```
**return value** the id of the caller threadcurrent thread

```c
gt_error_t gt_error(void);
```
**return value** the last error flag

```c
void gt_sleep(uint64_t nanoseconds);
```
**parameter** duration in nanoseconds \
The function implementation follows this algorithm:
1. mark the running thread as BLOCKED
2. add the current thread into the sleeping queue
3. call scheduler until it returns a ready thread
4. if the scheduler returns a different thread, switch context

```c
void gt_abort(gt_t gt);
```
**parameter** the thread to abort \
The function is implemented as the following:
1. if gt is a dead thread, return
2. set gt as DEAD and add to dead queue
3. wake up the gt's joiner threads
4. if gt is the running thread, terminate the current thread. The program is terminated if gt is the only remaining thread

## Scheduler
- The scheduler checks the sleeping queue. If there are any blocked threads, the scheduler removes threads whose wake up times have passed and add them to the ready queue.
- The scheduler removes one thread from the ready queue and return it to the caller
- If there is no ready thread and at least one thread is sleeping, the scheduler waits for it wake up time, remove from the sleeping queue, and return the thread
- If there is no ready thread nor sleeping thread, the scheduler returns NULL.