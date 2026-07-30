section .text
    global update_capability   ; size_t update_capability(size_t* elem_size, size_t capability);

update_capability:
    cmp rsi, rdi
    jl .init
    mov rax, rsi
    shl rax, 1
    ret
.init:
    mov rax, rdi
    ret

