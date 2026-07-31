%include "src/structure.mac"
%include "src/channel.mac"
%include "src/gt.mac"

section .data
    extern ready_queue

section .text
    global channel_open ; chan_t channel_open(size_t, size_t);
    global channel_read ; int channel_read(chan_t, void* dst);
    global channel_write ; int channel_write(chan_t, const void* src);
    global channel_close ; void channel_close(chan_t);

    extern scheduler
    extern gt_self
    extern switch_context

    extern malloc
    extern memcpy
    extern enqueue
    extern dequeue

channel_open:
    push rbp
    mov rbp, rsp
    push r12
    mov r12, rdi
    push r13
    mov r13, rsi

    mov rdi, r12
    imul rdi, r13
    add rdi, channel_t_size
    call malloc

    test rax, rax
    jz .malloc_failed

    mov qword [rax + channel_t.elem_size], r12
    mov qword [rax + channel_t.len], r13
    mov qword [rax + channel_t.write_pos], 0
    mov qword [rax + channel_t.read_pos], 0
    mov qword [rax + channel_t.count], 0
    mov qword [rax + channel_t.active], 1

    lea rdi, [rax + channel_t.write_queue]
    queue_init rdi
    lea rdi, [rax + channel_t.read_queue]
    queue_init rdi

.return:
    pop r13
    pop r12
    leave
    ret
.malloc_failed:
    xor rax, rax
    jmp .return
    

channel_read:
    test rdi, rdi
    jz .null_channel
    test rsi, rsi
    jz .null_buffer
    push rbp
    mov rbp, rsp
    push r12
    mov r12, rdi    ; ch
    push r13
    mov r13, rsi    ; buf
    push r14
    mov r14, qword [r12 + channel_t.read_pos]
    push r15

    ; if count > 0, read
.check_state:
    mov r15, qword [r12 + channel_t.count]
    test r15, r15
    jnz .read

    ; if len == 0 and inactive, return 
    mov rcx, qword [r12 + channel_t.active]
    test rcx, rcx
    jz .inactive

    ; call schedule and check deadlock 
    call scheduler
    test rax, rax
    jz .deadlock

    ;block and switch
    push rax
    sub rsp, 8
    call gt_self
    mov qword [rax + gt_thread_t.state], GT_BLOCKED
    lea rdi, [r12 + channel_t.read_queue]
    lea rsi, [rax + gt_thread_t.queue_node]
    call enqueue
    add rsp, 8
    pop rsi

    mov rdi, rax
    call switch_context

    jmp .check_state

    ; read
.read:
    mov rdi, r13
    lea rsi, [r12 + channel_t.buffer]
    add rsi, r14
    mov rdx, [r12 + channel_t.elem_size]
    call memcpy

    ; mov offset    ; read_pos = (read_pos + elem_size) % (len * elem_size)
    mov rax, qword [r12 + channel_t.elem_size]
    mov rcx, qword [r12 + channel_t.len]
    imul rcx, rax
    add rax, r14
    xor rdx, rdx
    div rcx
    mov r14, rdx

    mov qword [r12 + channel_t.read_pos], r14

    ; decrement count
    dec r15
    mov qword [r12 + channel_t.count], r15

    ; wake up one writer
    lea rdi, [r12 + channel_t.write_queue]
    call dequeue
    test rax, rax
    jz .done
    container_of rcx, rax, gt_thread_t.queue_node
    mov qword [rcx + gt_thread_t.state], GT_READY
    lea rdi, [rel ready_queue]
    mov rsi, rax
    call enqueue
.done:
    xor eax, eax
.return:
    pop r15
    pop r14
    pop r13
    pop r12
    leave
    ret
.null_channel:
    mov eax, CHANNEL_NULL
    ret
.null_buffer:
    mov eax, CHANNEL_NO_BUFFER
    ret
.deadlock:
    mov eax, CHANNEL_DEADLOCK
    jmp .return
.inactive:
    mov eax, CHANNEL_CLOSED
    jmp .return

channel_write:
    test rdi, rdi
    jz .null_channel
    test rsi, rsi
    jz .null_buffer
    push rbp
    mov rbp, rsp
    push r12
    mov r12, rdi    ; ch
    push r13
    mov r13, rsi    ; buf
    push r14
    mov r14, qword [r12 + channel_t.write_pos]
    push r15

    ; if count< len, write
.check_state:
    mov r15, qword [r12 + channel_t.count]
    cmp r15, qword [r12 + channel_t.len]
    jb .write

    ; call scheduler and check deadlock
    call scheduler
    test rax, rax
    jz .deadlock

    push rax
    sub rsp, 8
    call gt_self
    mov qword [rax + gt_thread_t.state], GT_BLOCKED
    lea rdi, [r12 + channel_t.write_queue]
    lea rsi, [rax + gt_thread_t.queue_node]
    call enqueue
    add rsp, 8
    pop rsi

    ; block and switch
    mov rdi, rax
    call switch_context

    jmp .check_state

.write:
    ; if inactive, return 
    mov rcx, qword [r12 + channel_t.active]
    test rcx, rcx
    jz .inactive

    ; write buffer
    lea rdi, [r12 + channel_t.buffer]
    add rdi, r14
    mov rsi, r13
    mov rdx, [r12 + channel_t.elem_size]
    call memcpy

    ; update offset ; write_pos = (write_pos + elem_size) % (len * elem_size)
    mov rax, qword [r12 + channel_t.elem_size]
    mov rcx, qword [r12 + channel_t.len]
    imul rcx, rax
    add rax, r14
    xor rdx, rdx
    div rcx
    mov r14, rdx

    ; increment count
    inc r15
    mov qword [r12 + channel_t.count], r15

    ; wake up one reader
    lea rdi, [r12 + channel_t.read_queue]
    call dequeue
    test rax, rax
    jz .done
    container_of rcx, rax, gt_thread_t.queue_node
    mov qword [rcx + gt_thread_t.state], GT_READY
    lea rdi, [rel ready_queue]
    mov rsi, rax
    call enqueue
.done:
    xor eax, eax
.return:
    pop r15
    pop r14
    pop r13
    pop r12
    leave
    ret
.null_channel:
    mov eax, CHANNEL_NULL
    ret
.null_buffer:
    mov eax, CHANNEL_NO_BUFFER
    ret
.deadlock:
    mov eax, CHANNEL_DEADLOCK
    jmp .return
.inactive:
    mov eax, CHANNEL_CLOSED
    jmp .return

channel_close:
    mov qword [rdi + channel_t.active], 0
    ret
