%include "structure.mac"
section .text
    global enqueue  ; void enqueue(queue_t* q, queue_node_t* elem)
    global dequeue  ; queue_node_t* dequeue(queue_t* q)

    global priority_queue_init ; void priority_queue_init(priority_queue_t*, int64_t (*cmp_fn)(queue_node_t*, queue_node_t*))
    global enqueue_priority ; void enqueue_priority(priority_queue_t* queue, queue_node_t* elem)

/*
void enqueue(queue_t* q, queue_node_t* elem){
    if(!q) return;
    if(!elem) return;
    if(q->tail == NULL) {
        q->head = elem;
    }
    else {
       q->tail->next = elem
    }
    q->tail = elem;
    elem->next = NULL;
}

queue_node_t* dequeue(queue_t* q){
    if(!q) return NULL;
    void* head = q->head;
    if(head == NULL) return NULL;
    if(head == q->tail){
        q->head = NULL;
        q->tail = NULL;
    } else {
        q->head = head->next;
    }
    head->next = NULL;
    return head;
}*/
enqueue:
    test rdi, rdi
    jz .return
    test rsi, rsi
    jz .return
    mov r9, qword [rdi + queue_t.head]
    test r9, r9
    jnz .append
    mov qword [rdi + queue_t.head], rsi
    jmp .entail
.append:
    mov r9, qword [rdi + queue_t.tail]
    mov qword [r9 + queue_node_t.next], rsi
.entail:
    mov qword [rdi + queue_t.tail], rsi
    mov qword [rdi + queue_node_t.next], 0
.return:
    ret

dequeue:
    xor rax, rax
    test rdi, rdi
    jz .return
    mov rax, qword [rdi + queue_t.head]
    test rax, rax
    jz .return
    mov rcx, qword [rdi + queue_t.tail]
    cmp rcx, rax
    je .reset
    mov rcx, qword [rax + queue_node_t.next]
    mov qword [rdi + queue_t.head], rcx
    jmp .clear_next
.reset:
    mov qword [rdi + queue_t.head], 0
    mov qword [rdi + queue_t.tail], 0
.clear_next:
    mov qword [rax + queue_node_t.next], 0
.return:
    ret

priority_queue_init: ; void priority_queue_init(priority_queue_t, int64_t (*cmp_fn)(void*, void*))
    queue_init rdi
    mov qword [rdi + priority_queue_t.cmp_fn], rsi
    ret

enqueue_priority: ; void enqueue_priority(priority_queue_t* queue, queue_node_t* elem)
    test rdi, rdi
    jz .skip
    test rsi, rsi
    jz .skip

    mov r9, qword [rdi + queue_t.head]
    test r9, r9
    jnz .search
    mov qword [rdi + queue_t.head], rsi
    mov qword [rdi + queue_t.tail], rsi
    mov qword [rsi + queue_node_t.next], 0
    ret

.search:
    push rbp
    mov rbp, rsp        ;
    push r12
    mov r12, r9         ; cur_node
    push r13 
    mov r13, rsi        ; elem
    push r14            ; prev_node
    xor r14, r14
    push r15
    mov r15, rdi        ; holding queue
    push rbx
    mov rbx, qword [rdi + priority_queue_t.cmp_fn]        ; cmp_fn
.loop:
    mov rdi, r12    ; cur_node
    mov rsi, r13    ; elem
    call rbx
    
    cmp rax, 0
    jg .insert     ; insert if cur_node > elem
    mov r14, r12
    mov r12, qword [r12 + queue_node_t.next]
    cmp r14, qword [r15 + queue_t.tail]
    je .append

    jmp .loop

.insert:            ; ... > prev_node > elem > cur_node > ...
    test r14, r14
    jz .insert_head
    mov qword [r14 + queue_node_t.next], r13
    mov qword [r13 + queue_node_t.next], r12
    jmp .done
.insert_head:
    mov qword [r13, r12]
    mov qword [r15 + queue_t.head], r13
    jmp .done
.append:
    mov rcx, qword [r15 + queue_t.tail]
    mov qword [rcx + queue_node_t.next], r13
    mov qword [r15 + queue_t.tail], r13
    mov qword [r13 + queue_node_t.next], 0
.done:
    pop rbx
    pop r15
    pop r14
    pop r13
    pop r12
    leave
    ret
.skip: 
    ret