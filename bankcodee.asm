
; You may customize this and other start-up templates; 
; The location of this template is c:\emu8086\inc\0_com_template.txt

org 100h

; -------------------------
; SIMPLE BANK - COM (EMU8086)
; two accounts, login, deposit, withdraw, balance check
; -------------------------

; ---- DATA (strings must end with $ when printed with AH=09h) ----
acc1_name db "mona1$"
acc1_pin  db "1111$"
acc1_bal  dw 500

acc2_name db "zainab2$"
acc2_pin  db "2222$"
acc2_bal  dw 300

prompt      db 0Dh,0Ah,"$"
msg_welcome db 0Dh,0Ah,"Welcome - Simple Bank (COM)$"
msg_enter_user db 0Dh,0Ah,"Enter username: $"
msg_enter_pin  db 0Dh,0Ah,"Enter pin: $"
msg_login_fail db 0Dh,0Ah,"Incorrect username or password!$"
msg_login_ok db 0Dh,0Ah,"Login Successful!$"

msg_menu    db 0Dh,0Ah,"1=Deposit  2=Withdraw  3=Balance  4=Logout$"
msg_enter_amt db 0Dh,0Ah,"Enter amount (numbers): $"
msg_done    db 0Dh,0Ah,"Done. New Balance: $"
msg_insuf   db 0Dh,0Ah,"Insufficient balance!$"
msg_exit    db 0Dh,0Ah,"Thank you for using the bank. Goodbye.$"

inbuf db 20,0,20 dup(0)   ; buffer for INT 21h AH=0Ah (max 20 chars)

; ---- CODE starts here ----
start:
    ; set DS = CS (COM default safe-guard)
    push cs
    pop ax
    mov ds, ax

    ; welcome
    lea dx,  msg_welcome
    mov ah, 9
    int 21h

main_loop:
    ; ask username
    mov dx, offset msg_enter_user
    mov ah,9
    int 21h

    ; read username into inbuf
    mov dx, offset inbuf
    mov ah, 0Ah
    int 21h
    lea si, [inbuf+2]    ; si -> first char of input

    ; compare with acc1_name
    lea di, acc1_name
    call cmp_input_with_label
    jc check_acc2        ; if not equal -> check acc2
    ; username matched acc1 -> ask pin
    lea bx, acc1_pin
    call ask_pin_and_verify
    jc bad_login
    lea bx, acc1_bal     ; bx -> address of balance for acc1
    jmp account_menu

check_acc2:
    lea di, acc2_name
    lea si, [inbuf+2]
    call cmp_input_with_label
    jc bad_login
    lea bx, acc2_pin
    call ask_pin_and_verify
    jc bad_login
    lea bx, acc2_bal     ; bx -> address of balance for acc2

account_menu:
    mov dx, offset msg_menu
    mov ah,9
    int 21h

    ; read option (single char)
    mov ah,1
    int 21h
    sub al,'0'    ; convert ascii to number 1..9 -> 1..9

    cmp al,1
    je do_deposit
    cmp al,2
    je do_withdraw
    cmp al,3
    je show_balance
    cmp al,4
    je do_exit
    jmp account_menu

; ---- deposit ----
do_deposit:
    mov dx, offset msg_enter_amt
    mov ah,9
    int 21h

    mov dx, offset inbuf
    mov ah,0Ah
    int 21h
    lea si, [inbuf+2]
    call str_to_word    ; returns AX = amount

    ; add AX to [bx] where bx points to the dw balance
    mov cx, ax
    mov ax, [bx]
    add ax, cx
    mov [bx], ax

    mov dx, offset msg_done
    mov ah,9
    int 21h
    mov ax, [bx]
    call print_num
    jmp account_menu

; ---- withdraw ----
do_withdraw:
    mov dx, offset msg_enter_amt
    mov ah,9
    int 21h

    mov dx, offset inbuf
    mov ah,0Ah
    int 21h
    lea si, [inbuf+2]
    call str_to_word    ; AX = amount

    mov cx, ax
    mov ax, [bx]
    cmp ax, cx
    jb not_enough
    sub ax, cx
    mov [bx], ax

    mov dx, offset msg_done
    mov ah,9
    int 21h
    mov ax, [bx]
    call print_num
    jmp account_menu

not_enough:
    mov dx, offset msg_insuf
    mov ah,9
    int 21h
    jmp account_menu

; ---- show balance ----
show_balance:
    mov dx, offset prompt
    mov ah,9
    int 21h
    mov ax, [bx]
    call print_num
    jmp account_menu

; ---- exit ----
do_exit:
    mov dx, offset msg_exit
    mov ah,9
    int 21h
    mov ah, 4Ch
    int 21h

bad_login:
    mov dx, offset msg_login_fail
    mov ah,9
    int 21h
    jmp main_loop

; --------------------------------
; cmp_input_with_label:
;   compare ASCIIZ input (ends with CR) at SI to label string (DI ends with $)
;   returns CF=0 if equal, CF=1 if not equal
; --------------------------------
cmp_input_with_label:
push si
    push di
cmp_loop:
    mov al, [si]
    cmp al, 0Dh      ; Enter pressed (INT21h 0Ah buffer ends with CR)
    je check_label_end
    mov ah, [di]
    cmp al, ah
    jne not_equal_cmp
    inc si
    inc di
    jmp cmp_loop
check_label_end:
    mov ah, [di]
    cmp ah, '$'
    je equal_cmp
not_equal_cmp:
    stc    ; CF=1
    jmp cmp_done
equal_cmp:
    clc    ; CF=0
cmp_done:
    pop di
    pop si
    ret

; --------------------------------
; ask_pin_and_verify:
;   expects BX = pointer to stored pin (ascii with $)
;   returns CF=0 if ok, CF=1 if not
; --------------------------------
ask_pin_and_verify:
    mov dx, offset msg_enter_pin
    mov ah,9
    int 21h

    mov dx, offset inbuf
    mov ah,0Ah
    int 21h
    lea si, [inbuf+2]
    mov di, bx
    call cmp_input_with_label
    ret

; --------------------------------
; str_to_word: convert ascii digits at SI to AX (0..65535)
; stops at CR (0Dh) or non-digit
; --------------------------------
str_to_word:
    xor ax, ax
    xor bx, bx    ; BX will hold the single digit (BL)
conv_loop:
    mov bl, [si]
    cmp bl, 0Dh
    je conv_done
    sub bl, '0'
    cmp bl, 9
    ja conv_done
    ; ax = ax*10 + bl
    mov cx, ax
    shl ax, 1
    shl cx, 2
    add ax, cx    ; ax = ax*10
    add ax, bx
    inc si
    jmp conv_loop
conv_done:
    ret

; --------------------------------
; print_num: print AX as decimal (0..65535)
; uses stack to reverse digits
; --------------------------------
print_num:
    push bx
    push cx
    push dx
    cmp ax, 0
    jne p_nonzero
    mov dl, '0'
    mov ah,2
    int 21h
    pop dx
    pop cx
    pop bx
    ret
p_nonzero:
    xor cx, cx
p_loop2:
    xor dx, dx
    mov bx, 10
    div bx        ; AX / 10 -> AX = quot, DX = rem
    push dx
    inc cx
    cmp ax, 0
    jne p_loop2
out_digits:
    pop dx
    add dl, '0'
    mov ah, 2
    int 21h
    loop out_digits
    pop dx
    pop cx
    pop bx
ret




