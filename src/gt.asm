%include "src/gt.mac"
%include "src/structure.mac"

;%define DEBUG

section .rodata
%ifdef DEBUG
    switching_msg db "switching...", 10, 0
    scheduling_msg db "scheduling...", 10, 0
    done_msg db "done", 10, 0
    scheduler_debug_fmt db "[scheduler.return] rdi = %p state = %ld", 10, 0
    scheduler_debug_wakeup_fmt db "[scheduler.wakeup] rdi = %p state = %ld", 10, 0
    scheduler_debug_ready_fmt db "[scheduler.ready] rdi = %p state = %ld", 10, 0
%endif

section .data
    main_thread times gt_thread_t_size db 0

    dead_list dq 0
    cur_thread dq 0

    ready_queue times queue_t_size db 0
    global ready_queue

    dead_queue times queue_t_size db 0

    sleeping_queue times priority_queue_t_size db 0
    sleeping_queue_initialized dq 0

    _gt_error dw 0
    global _gt_error

section .bss
section .text
    global gt_init
    global gt_new
    global gt_yield
    global gt_exit
    global gt_join
    global gt_self
    global gt_error
    global gt_sleep
    global gt_abort
    global time_nanosec

    global switch_context
    global scheduler

    extern enqueue
    extern dequeue
    extern enqueue_priority
    extern priority_queue_init

    extern malloc
    extern free
    
    extern printf


gt_init:
    lea rax, [rel main_thread]
    mov qword [rel cur_thread], rax
    mov qword [rax + gt_thread_t.state], GT_RUNNING
    mov qword [rax + gt_thread_t.wakeup_time], 0

    mov r9, rax 
    add r9, gt_thread_t.waiter_queue
    queue_init r9

    mov r9, rax
    add r9, gt_thread_t.queue_node
    queue_node_init r9

    lea r9, [rel ready_queue]
    queue_init r9
    lea r9, [rel sleeping_queue]
    queue_init r9
    

    ret

gt_new:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    mov r12, rdi
    push r13
    mov r13, rsi

    ; allocate and initialize
    mov rdi, gt_thread_t_size
    call malloc
    test rax, rax
    jz .tcb_failed
    mov rbx, rax    ; rbx := new TCB

    mov qword [rbx + gt_thread_t._rbx], 0
    mov qword [rbx + gt_thread_t._r12], 0
    mov qword [rbx + gt_thread_t._r13], 0
    mov qword [rbx + gt_thread_t._r14], 0
    mov qword [rbx + gt_thread_t._r15], 0
    mov qword [rbx + gt_thread_t.handler], r12
    mov qword [rbx + gt_thread_t.args], r13
    mov qword [rbx + gt_thread_t.state], GT_READY
    mov qword [rbx + gt_thread_t.wakeup_time], 0

    ; init waiter queue and queue_node
    mov r9, rbx 
    add r9, gt_thread_t.waiter_queue
    queue_init r9
    mov r9, rbx
    add r9, gt_thread_t.queue_node
    queue_node_init r9

    ; allocate & initialize stack
    mov rdi, STACK_SIZE
    call malloc
    test rax, rax
    jz .stack_failed
    mov qword [rbx + gt_thread_t.stack], rax
    add rax, STACK_SIZE
    and rax, -16
    sub rax, 8
    mov qword [rax], 0
    sub rax, 8
    mov qword [rax], thread_entry   ; init an entry frame
    mov qword [rbx + gt_thread_t._rsp], rax
    mov qword [rbx + gt_thread_t._rbp], rax

    ; add to ready queue
    lea rdi, [rel ready_queue]
    lea rsi, [rbx + gt_thread_t.queue_node]
    call enqueue

    mov rax, rbx
.return:
    pop r13
    pop r12
    pop rbx
    leave
    ret
.tcb_failed:
    xor rax, rax
    mov dword [rel _gt_error], GT_TCB_ALLOC_FAILED
    jmp .return
.stack_failed:
    mov rdi, rbx
    call free
    mov dword [rel _gt_error], GT_STACK_ALLOC_FAILED
    xor rax, rax
    jmp .return

gt_yield:
%ifdef DEBUG
    push rax
    lea rdi, [rel scheduling_msg]
    xor eax, eax
    call printf
    pop rax
%endif

    call scheduler
    test rax, rax
    jz .return      ; no ready threads

    mov rsi, qword [rel cur_thread] ; rsi = cur
    mov qword [rsi + gt_thread_t.state], GT_READY
    push rax
    push rsi
    lea rdi, qword [rel ready_queue]
    lea rsi, [rsi + gt_thread_t.queue_node]
    call enqueue
    pop rsi
    pop rax

%ifdef DEBUG
    push rax
    push rsi
    sub rsp, 8
    lea rdi, [rel done_msg]
    xor eax, eax
    call printf
    add rsp, 8
    pop rsi
    pop rax
%endif

    mov rdi, rsi
    mov rsi, rax
    call switch_context

.return:
    ;call reaper
    %ifdef DEBUG
    push rax
    push rsi
    sub rsp, 8
    lea rdi, [rel done_msg]
    xor eax, eax
    call printf
    add rsp, 8
    pop rsi
    pop rax
    %endif
    ret

gt_exit:    ; void gt_exit(int code);
    push rdi
    call scheduler
    pop rdi

    ; check if this is the only running thread
    test rax, rax
    jz .exit_program

    push rbp
    mov rbp, rsp
    push r12
    mov r12, qword [rel cur_thread]
    push r13
    mov r13, rax    ; next thread
.wake_waiters:
    lea rdi, [r12 + gt_thread_t.waiter_queue]
    call dequeue
    test rax, rax
    jz .done
    container_of rcx, rax, gt_thread_t.queue_node
    mov qword [rcx + gt_thread_t.state], GT_READY
    lea rdi, [rel ready_queue]
    mov rsi, rax
    call enqueue
    jmp .wake_waiters
.done:
    mov qword [r12 + gt_thread_t.state], GT_DEAD
    mov qword [r13 + gt_thread_t.state], GT_RUNNING

    lea rdi, [rel dead_queue]
    lea rsi, [r12 + gt_thread_t.queue_node]
    call enqueue 

    mov rdi, r12
    mov rsi, r13
    pop r13
    pop r12
    mov rsp, rbp
    pop rbp
    call switch_context
    ud2
.exit_program:
    mov rax, 60
    movzx rdi, edi
    syscall

gt_join:   
    cmp rdi, qword [rel cur_thread]
    je .self_join
    mov rcx, qword [rdi + gt_thread_t.state]
    cmp rcx, GT_DEAD
    je .dead_join

    ; block current thread
    mov rcx, qword [rel cur_thread]
    mov qword [rcx + gt_thread_t.state], GT_BLOCKED

    ; add to waiter list
    lea rdi, [rdi + gt_thread_t.waiter_queue]
    lea rsi, [rcx + gt_thread_t.queue_node]
    call enqueue

    ; schedule
    call scheduler
    test rax,  rax
    jz .join_error

    ; switch context
    mov rdi, qword [rel cur_thread]
    mov rsi, rax
    call switch_context

    ret

.self_join:
    ret
.dead_join:
    ret
.join_error:
    ret

gt_self:
    mov rax, qword [rel cur_thread]
    ret


gt_error:
    mov eax, dword [rel _gt_error]
    ret


gt_sleep: 
    ; init sleeping queue if called first time
    cmp qword [sleeping_queue_initialized], 0
    jne .sleep
    lea rdi, [rel sleeping_queue]
    lea rsi, [rel cmp_wakeup_time]
    call priority_queue_init
    mov qword [sleeping_queue_initialized], 1

.sleep:    
    push rbp
    mov rbp, rsp
    push r12
    push r13
    mov r12, rdi    ; duration
    mov r13, qword [rel cur_thread]
    
    call time_nanosec
    add rax, r12
    xor rdx, rdx
    mov rcx, 1000000000
    div rcx
    mov qword [r13 + gt_thread_t.wakeup_time], rax
    mov qword [r13 + gt_thread_t.wakeup_time + 8], rdx

    mov qword [r13 + gt_thread_t.state], GT_BLOCKED

    lea rdi, [rel sleeping_queue]
    lea rsi, [r13 + gt_thread_t.queue_node]
    call enqueue_priority

.schedule:
    call scheduler
    cmp rax, qword [cur_thread]
    je .return
    mov rdi, r13
    mov rsi, rax
    call switch_context
.return:
    pop r13
    pop r12
    leave
    ret

gt_abort:
    ; mark as dead
    ; wake up joiners
    ; if self aborted:
    ;   schedule
    ;   if this is the only running thread:
    ;       exit
    ;   switch context
    push rbp
    mov rbp, rsp
    push r12
    mov r12, rdi    ; aborted thread
    sub rsp, 8

.wakeup_waiters:
    lea rdi, [r12 + gt_thread_t.waiter_queue]
    call dequeue
    test rax, rax
    jz .wakeup_done
    container_of rcx, rax, gt_thread_t.queue_node
    mov qword [rcx + gt_thread_t.state], GT_READY
    lea rdi, [rel ready_queue]
    mov rsi, rax
    call enqueue
    jmp .wakeup_waiters
.wakeup_done:
    mov qword [r12 + gt_thread_t.state], GT_DEAD
    lea rdi, [rel dead_queue]
    lea rsi, [r12 + gt_thread_t.queue_node]
    call enqueue

    cmp r12, qword [cur_thread]
    jne .return

    call scheduler
    test rax, rax      ; is this the only running thread?
    jz .exit_program
    mov rdi, r12
    mov rsi, rax
    call switch_context

.return:
    add rsp, 8
    pop r12
    mov rsp, rbp
    pop rbp
    ret
.exit_program:
    mov rax, 60
    mov edi, -1
    syscall

switch_context:
    mov qword [rel cur_thread], rsi
    mov qword [rsi + gt_thread_t.state], GT_RUNNING

    mov qword [rdi + gt_thread_t._rsp], rsp
    mov qword [rdi + gt_thread_t._rbx], rbx
    mov qword [rdi + gt_thread_t._rbp], rbp
    mov qword [rdi + gt_thread_t._r12], r12
    mov qword [rdi + gt_thread_t._r13], r13
    mov qword [rdi + gt_thread_t._r14], r14
    mov qword [rdi + gt_thread_t._r15], r15

    mov rsp, qword [rsi + gt_thread_t._rsp]
    mov rbx, qword [rsi + gt_thread_t._rbx]
    mov rbp, qword [rsi + gt_thread_t._rbp]
    mov r12, qword [rsi + gt_thread_t._r12]
    mov r13, qword [rsi + gt_thread_t._r13]
    mov r14, qword [rsi + gt_thread_t._r14]
    mov r15, qword [rsi + gt_thread_t._r15]

    ret

scheduler:
.wakeup_loop:
    lea rdi, [rel sleeping_queue]
    call dequeue
    test rax, rax
    jz .ready

    push rax
    call time_nanosec
    pop rcx             ; rax : now, rcx : node

    container_of rdx, rcx, gt_thread_t.queue_node

%ifdef DEBUG
    push rax
    push rcx
    sub rsp, 8
    lea rdi, [rel scheduler_debug_wakeup_fmt]
    mov rsi, rax
    mov rdx, [rax + gt_thread_t.state]
    xor eax, eax
    call printf
    add rsp, 8
    pop rcx
    pop rax
%endif

    cmp qword [rdx + gt_thread_t.state], GT_DEAD
    je .kill

    lea rdx, [rdx + gt_thread_t.wakeup_time]
    cvt_nanosec r9, rdx

    cmp rax, r9
    jb .wakeup_loop_done
    
    lea rdi, [rel ready_queue]
    mov rsi, rcx
    call enqueue
    jmp .wakeup_loop

.kill:
    lea rdi, [rel dead_queue]
    mov rsi, rcx
    call enqueue
    jmp .wakeup_loop
    
.wakeup_loop_done:
    lea rdi, [rel sleeping_queue]
    mov rsi, rcx
    call enqueue_priority

.ready:
    lea rdi, [rel ready_queue]
    call dequeue
    test rax, rax
    jz .wait
    mov rcx, rax
    container_of rax, rcx, gt_thread_t.queue_node

%ifdef DEBUG
    push rax
    lea rdi, [rel scheduler_debug_ready_fmt]
    mov rsi, rax
    mov rdx, [rax + gt_thread_t.state]
    xor eax, eax
    call printf
    pop rax
%endif

    cmp qword [rax + gt_thread_t.state], GT_DEAD
    je .ready

.return:
%ifdef DEBUG
    push rax
    lea rdi, [rel scheduler_debug_fmt]
    mov rsi, rax
    mov rdx, [rax + gt_thread_t.state]
    xor eax, eax
    call printf
    pop rax
%endif

    ret
.wait:
    lea rdi, [rel sleeping_queue]
    call dequeue
    test rax, rax
    jz .return_null

    mov rcx, rax
    container_of rax, rcx, gt_thread_t.queue_node

    push rax            ; -8
    lea r9, [rax + gt_thread_t.wakeup_time]
    cvt_nanosec rcx, r9

    push rcx        ; -16
    sub rsp, 8
    call time_nanosec
    add rsp, 8
    pop rcx         ; -8

    sub rcx, rax
    sub rsp, 16         ; -24
    mov qword [rsp], 0          ; tv_sec
    mov qword [rsp + 8], rcx    ; tv_nsec

    mov rax, 35     ; sys_nanosleep
    lea rdi, [rsp]  ; &time
    xor rsi, rsi    ; remaining
    syscall 

    add rsp, 16
    pop rax

    ret
.return_null:
    xor rax, rax
    ret

thread_entry:
    push rbp
    mov rbp, rsp
    mov r9, qword [rel cur_thread]
    mov rdi, qword [r9 + gt_thread_t.args]
    call qword [r9 + gt_thread_t.handler]
    call gt_exit

reaper:
    push rbx
.loop:
    lea rdi, [rel dead_queue]
    call dequeue
    test rax, rax
    jz .done
    
    container_of rbx, rax, gt_thread_t.queue_node
    mov rdi, qword [rbx + gt_thread_t.stack]
    call free
    mov rdi, rbx
    call free
    jmp .loop
.done:
    pop rbx
    ret

time_nanosec:
    push rbp
    mov rbp, rsp
    sub rsp, 16     ; timespec

    mov rax, 228    ; sys_clock_gettime
    mov rdi, 1    ; CLOCK_MONOTONIC
    lea rsi, [rbp - 16] ; &timespec
    syscall

    lea rdi, [rbp - 16]
    cvt_nanosec rax, rdi
.return:
    leave
    ret

cmp_wakeup_time:
    ; int64_t cmp_wakeup_time(queue_node_t*, queue_node_t*)
    container_of r9, rdi, gt_thread_t.queue_node
    container_of r10, rsi, gt_thread_t.queue_node
    lea rcx, [r9 + gt_thread_t.wakeup_time]
    cvt_nanosec rax, rcx
    lea  rcx, [r10 + gt_thread_t.wakeup_time]
    cvt_nanosec rdx, rcx
    sub rax, rdx
    ret