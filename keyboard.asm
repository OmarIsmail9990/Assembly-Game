; ============================================================
; keyboard.asm -- know which keys are held down
;
; The BIOS only reports one key at a time, so you couldn't hold RIGHT
; and press SPACE. Instead we take over the keyboard interrupt (INT 9)
; and keep a table:  keys[scan code] = 1 while held, 0 when released.
; ============================================================

; keyboard_on: save the old keyboard handler and install ours
keyboard_on:
        mov     ax, 3509h               ; DOS: get INT 9 handler -> ES:BX
        int     21h
        mov     [old_int9], bx
        mov     [old_int9 + 2], es
        push    cs
        pop     es
        mov     dx, keyboard_handler
        mov     ax, 2509h               ; DOS: set INT 9 handler to DS:DX
        int     21h
        ret

; keyboard_off: give the keyboard back to DOS (must run before exiting!)
keyboard_off:
        push    ds
        lds     dx, [old_int9]
        mov     ax, 2509h
        int     21h
        pop     ds
        ret

; keyboard_handler: runs on every key press and release
keyboard_handler:
        push    ax
        push    bx
        push    ds
        push    cs
        pop     ds
        in      al, 60h                 ; scan code; bit 7 set = released
        cmp     al, 0E0h                ; prefix sent before arrow keys: skip it
        je      .done
        mov     bl, al
        and     bx, 7Fh                 ; BX = scan code without the release bit
        shr     al, 7
        xor     al, 1                   ; AL = 1 pressed, 0 released
        mov     [keys + bx], al
.done:
        mov     al, 20h                 ; tell the interrupt controller we're done
        out     20h, al
        pop     ds
        pop     bx
        pop     ax
        iret

; ---------- data ----------
keys        times 128 db 0
old_int9    dd 0
