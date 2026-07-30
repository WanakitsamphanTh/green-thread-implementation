%include "src/structure.mac"
%include "src/channel.mac"

section .data
    _error db 0
section .text:
    global channel_open ; channel_t* _channel(size_t);
    global channel_read ; int channel_read(channel_t*, void* dst);
    global channel_write ; int channel_write(channel_t*, const void* src);
    global channel_close; void channel_close(channel_t*);
    global channel_error ; int channel_error(void);

    extern malloc

channel_open:
    push rbp
    mov rbp, rsp
    push rdi
    sub rsp, 8

    mov rdi, channel_t_size
    call malloc
    test rax, rax
    jz .malloc_failed

    mov qword [rax + channel_t.buffer], 0
    mov rdi, qword [rbp - 8]
    mov qword [rax + channel_t.elem_size], rdi
    mov qword [rax + channel_t.capacity], 0
    mov qword [rax + channel_t.size], 0

    mov qword [rax + channel_t.read_pos], 0
    lea rdi, [rax + channel_t.read_queue]
    queue_init rdi
    mov qword [rax + channel_t.write_pos], 0
    lea rdi, [rax + channel_t.write_queue]
    queue_init rdi
    mov dword [rax + channel_t.flag], 0

.return:
    leave
    ret
.malloc_failed:
    xor rax, rax
    mov dword [_error], CHANNEL_OPEN_ERROR
    jmp .return
    

channel_read:
    ret

channel_write:
    ret

channel_close:
    ret

channel_error:
    mov eax, dword [_error]
    ret