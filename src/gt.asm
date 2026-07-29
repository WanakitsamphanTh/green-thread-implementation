%include "src/gt.mac"

;%define DEBUG
;%define DEBUG_SCHEDULER

section .rodata
    switching_msg db "switching...", 0
    scheduling_msg db "scheduling...", 0
    done_msg db "done", 10, 0

    debug_scheduler_msg db "[scheduler] rdi = %p state = %ld", 10, 0

section .data
    main_thread times gt_thread_t_size db 0

    dead_list dq 0
    cur_thread dq 0
    ; implemented as cyclic linked list
    ; tail->next is always null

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
    global time_msec

    extern malloc
    extern free
    
    extern printf


gt_init:
    lea rax, [rel main_thread]
    mov qword [rel cur_thread], rax
    mov qword [rax + gt_thread_t.next], rax
    mov qword [rax + gt_thread_t.prev], rax
    mov qword [rax + gt_thread_t.state], GT_RUNNING
    mov qword [rax + gt_thread_t.waiters], 0
    mov qword [rax + gt_thread_t.next_waiter], 0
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
    mov qword [rbx + gt_thread_t.waiters], 0
    mov qword [rbx + gt_thread_t.next_waiter], 0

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

    ; add to ready list
    ; new->prev = cur; cur->next->prev = new
    ; new->next = cur->next, cur->next = new
    mov r9, qword [rel cur_thread] ; r9 = current TCB
    mov r10, [r9 + gt_thread_t.next] ; r10 = next TCB to the current
    mov qword [rbx + gt_thread_t.next], r10
    mov qword [r9 + gt_thread_t.next], rbx
    mov qword [rbx + gt_thread_t.prev], r9
    mov qword [r10 + gt_thread_t.prev], rbx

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

    mov rdi, qword [rel cur_thread] ; rdi = cur
    call scheduler  ; rax = next

    mov rdi, qword [rel cur_thread] ; rdi = cur (previously destroyed by scheduler)
    cmp rax, rdi
    je .return

    mov qword [rdi + gt_thread_t.state], GT_READY
    mov qword [rax + gt_thread_t.state], GT_RUNNING
    mov qword [rel cur_thread], rax

%ifdef DEBUG
    push rax
    push rdi
    sub rsp, 8
    lea rdi, [rel done_msg]
    xor eax, eax
    call printf
    add rsp, 8
    pop rdi
    pop rax
%endif

    mov rsi, rax
    call switch_context

.return:
    ;call reaper
    ret

gt_exit:    ; void gt_exit(int code);
    ; check if this is the only running thread
    mov rsi, qword [rel cur_thread]
    mov r10, qword [rsi + gt_thread_t.next]

    cmp rsi, r10
    je .exit_program

    ; move waiters into ready list
    mov r8, qword [rsi + gt_thread_t.waiters]
.remove_waiters_loop:
    test r8, r8
    jz .remove_waiters_done

    mov r9, qword [r8 + gt_thread_t.next_waiter] ; r9 := next waiter
    
    ; mov current waiters to the next thread in ready list
    mov r10, qword [rsi + gt_thread_t.next]

    mov qword [r10 + gt_thread_t.prev], r8
    mov qword [r8 + gt_thread_t.next], r10
    mov qword [rsi + gt_thread_t.next], r8
    mov qword [r8 + gt_thread_t.prev], rsi

    mov qword [r8 + gt_thread_t.state], GT_READY
    mov qword [r8 + gt_thread_t.next_waiter], 0

    mov r8, r9

.remove_waiters_done:
    mov qword [rsi + gt_thread_t.waiters], 0

    mov r9, qword [rsi + gt_thread_t.prev]
    mov r10, qword [rsi + gt_thread_t.next]

    ; call scheduler
    push r9
    push r10
    push rsi
    call scheduler
    pop rsi
    pop r10
    pop r9

    ; remove from ready list
    mov qword [r9 + gt_thread_t.next], r10
    mov qword [r10 + gt_thread_t.prev], r9
    mov qword [rsi + gt_thread_t.state], GT_DEAD
    
    ; add to dead list
    mov rcx, qword [rel dead_list]
    mov qword [rsi + gt_thread_t.next], rcx
    mov qword [rel dead_list], rsi

    mov qword [rax + gt_thread_t.state], GT_RUNNING
    mov qword [rel cur_thread], rax

    mov rdi, rsi
    mov rsi, rax
    call switch_context

    ud2
.exit_program:
    mov rax, rax
    syscall

gt_join:    ; rdi := target threat
    push rbp
    mov rbp, rsp
    push r12
    push r13

    test rdi, rdi
    jz .return
    
    mov r12, [rel cur_thread]   ; r12 := current thread
    cmp r12, rdi    ; error if join oneself
    je .self_join_error

    mov r9, qword [rdi + gt_thread_t.state]
    cmp r9, GT_DEAD
    je .join_dead_thread

    ; change state
    mov qword [r12 + gt_thread_t.state], GT_BLOCKED

    ; remove r12 from ready list
    mov r8, [r12 + gt_thread_t.prev] ; r8 = prev
    mov r9, [r12 + gt_thread_t.next] ; r9 = next
    mov qword [r8 + gt_thread_t.next], r9
    mov qword [r9 + gt_thread_t.prev], r8

    ; add r12 in rdi waiters list
    mov r8, qword [rdi + gt_thread_t.waiters]
    mov qword [r12 + gt_thread_t.next_waiter], r8
    mov qword [rdi + gt_thread_t.waiters], r12

    ; call scheduler
    call scheduler
    mov r13, rax

    ; set next thread state: running
    mov qword [r13 + gt_thread_t.state], GT_RUNNING
    mov qword [rel cur_thread], r13


    ; switch context
    mov rdi, r12
    mov rsi, r13
    call switch_context

.return:
    pop r13
    pop r12
    leave
    ret

.self_join_error:
    mov dword [rel _gt_error], GT_SELF_JOIN_ERROR
    jmp .return
.join_dead_thread:
    jmp .return

gt_self:
    mov rax, qword [rel cur_thread]
    ret

gt_error:
    mov eax, dword [rel _gt_error]
    ret

gt_sleep: 
    push rbp
    mov rbp, rsp
    push r12
    push r13
    mov r12d, edi    ; duration
    
    call time_msec
    mov r13d, eax    ; start

.loop:
    call time_msec
    sub eax, r13d
    cmp eax, r12d
    jge .done

    call gt_yield

    jmp .loop
.done:
    pop r13
    pop r12
    leave
    ret

gt_abort:
    add rsp, 8
    pop r13
    ret

switch_context:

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
    mov rdi, qword [rel cur_thread]
    mov rax, rdi
.next:
    mov rdi, qword [rdi + gt_thread_t.next]

%ifdef DEBUG_SCHEDULER
    push rdi
    push rax
    mov rsi, rdi
    lea rdi, [rel debug_scheduler_msg]
    mov rdx, qword [rsi + gt_thread_t.state]
    xor eax, eax
    call printf
    pop rax
    pop rdi
%endif

    cmp rdi, rax
    je .no_other_thread
    mov rcx, qword [rdi + gt_thread_t.state]
    cmp rcx, GT_READY
    jne .next
.return:
    mov rax, rdi
    ret
.no_other_thread:
    ret

thread_entry:
    push rbp
    mov rbp, rsp
    mov r9, qword [rel cur_thread]
    mov rdi, qword [r9 + gt_thread_t.args]
    call qword [r9 + gt_thread_t.handler]
    call gt_exit

reaper:
    push rbp
    mov rbp, rsp
    push r12
    push r13
    mov r12, qword [rel dead_list]  ; cur

    lea rcx, [rel main_thread]  ; for comparing with main thread
.loop:
    test r12, r12
    jz .done

    mov r13, qword [r12 + gt_thread_t.next] ; next

    cmp r12, rcx
    je .next

    mov rdi, qword [r12 + gt_thread_t.stack]
    call free

    mov rdi, r12
    call free

.next:
    mov r12, r13
    jmp .loop
.done:
    mov qword [rel dead_list], 0
    pop r13
    pop r12
    leave
    ret

time_msec:
    push rbp
    mov rbp, rsp
    sub rsp, 16     ; timespec

    mov rax, 228    ; sys_clock_gettime
    xor rdi, rdi    ; CLOCK_REALTIME
    lea rsi, [rbp - 16] ; &timespec
    syscall

    mov rcx, qword [rbp - 16]   ; tv_sec
    imul rcx, 1000    
    xor rdx, rdx
    mov rax, qword [rbp - 8]   ; tv_nsec
    add rax, 500000
    mov rsi, 1000000
    div rsi
    add rax, rcx

.return:
    leave
    ret