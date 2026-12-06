; ============================================================
; input.asm -- keyboard
;
; The BIOS only reports one key at a time, which is useless for a
; game (you can't hold RIGHT and press SPACE). So we replace the
; keyboard interrupt (INT 9) with our own handler that keeps a table:
;
;     keys[scancode] = 1 while the key is held, 0 when released
;
; The rest of the game just reads that table, e.g.
;     cmp byte [keys + KEY_LEFT], 0
; ============================================================

; install_keyboard: remember the old handler, install ours
install_keyboard:
        push    es
        mov     ax, 3509h               ; DOS: get vector of INT 9
        int     21h                     ; -> ES:BX
        mov     [old_int9_off], bx
        mov     [old_int9_seg], es
        pop     es

        mov     dx, keyboard_isr        ; DS = CS in a .COM file
        mov     ax, 2509h               ; DOS: set vector of INT 9
        int     21h
        ret

; remove_keyboard: give the keyboard back to DOS (MUST run before exit!)
remove_keyboard:
        push    ds
        mov     dx, [old_int9_off]
        mov     ax, [old_int9_seg]
        mov     ds, ax
        mov     ax, 2509h
        int     21h
        pop     ds
        ret

; keyboard_isr: runs on every key press AND release
keyboard_isr:
        push    ax
        push    bx
        push    ds
        mov     ax, cs
        mov     ds, ax                  ; so we can reach our own data

        in      al, 60h                 ; read the scan code from the keyboard
        cmp     al, 0E0h                ; prefix byte for arrow keys: ignore it,
        je      .done                   ; the real code follows in the next byte

        mov     ah, al
        shr     ah, 7                   ; AH = 1 if this is a RELEASE (bit 7 set)
        xor     ah, 1                   ; AH = 1 if pressed, 0 if released
        and     al, 7Fh                 ; strip the release bit -> plain scan code
        xor     bh, bh
        mov     bl, al
        mov     [keys + bx], ah         ; update the table
.done:
        mov     al, 20h                 ; tell the interrupt controller we're done
        out     20h, al
        pop     ds
        pop     bx
        pop     ax
        iret

; ---------- data ----------
keys            times 128 db 0
old_int9_off    dw 0
old_int9_seg    dw 0
