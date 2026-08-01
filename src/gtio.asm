%include "src/structure.mac"
%include "src/gt.mac"
%include "src/gtio.mac"

section .bss
    file_table resb file_hash_table_size

section .text
    extern gt_openf ;gt_file_t gt_openf(const char* name, int mode);
    extern gt_closef ;void gt_closef(gt_file_t);

    extern gt_read ; int gt_read(gt_file_t, void* buffer, size_t size);
    extern gt_write ; int gt_write(gt_file_t, void* buffer, size_t size);
    extern gt_bwrite ; int gt_bwrite(gt_file_t, uint8_t);
    extern gt_bread ; uint8_t gt_bread(gt_file_t);

    extern init_table    ; called by gt_init

; ========== file IO ========== 
gt_openf:
    ret

gt_closef:
    ret

gt_read:
    ret

gt_write:
    ret

gt_bwrite:
    ret

gt_bread:
    ret

; ========== file table ========== 
init_table:
    ret

table_add:
    ret

table_get:
    ret

table_extend:
    ret