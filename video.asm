; ============================================================
; video.asm -- back buffer, rectangles, vsync
;
; We never draw straight to the screen (that flickers). We draw into
; a hidden 64000-byte buffer, wait for the vertical retrace, then
; copy the whole thing to video memory in one go.
; ============================================================

; clear_buffer: fill the back buffer with the sky color
; Uses: nothing preserved needed (saves what it touches)
clear_buffer:
        push    es
        push    di
        push    cx
        push    ax
        mov     ax, [backbuf_seg]
        mov     es, ax
        xor     di, di
        mov     cx, SCREEN_W * SCREEN_H / 2     ; 32000 words
        mov     al, COL_SKY
        mov     ah, al                          ; two pixels per word
        rep     stosw
        pop     ax
        pop     cx
        pop     di
        pop     es
        ret

; fill_rect: draw a solid rectangle into the back buffer
; In:  AX = x, BX = y, CX = width, DX = height, SI = color (low byte)
; Clipped on all four screen edges, so tiles can scroll in and out and
; things can fall off the bottom without scribbling over other memory.
; All registers are preserved.
fill_rect:
        pusha
        push    es

        test    ax, ax                  ; starts left of the screen?
        jns     .left_ok
        add     cx, ax                  ; cut off the hidden part of the width
        xor     ax, ax
.left_ok:
        test    cx, cx
        jle     .skip                   ; nothing left to draw
        mov     di, SCREEN_W
        sub     di, ax                  ; DI = room between x and the right edge
        cmp     cx, di
        jle     .right_ok
        mov     cx, di                  ; cut off the part past the right edge
.right_ok:
        test    cx, cx
        jle     .skip

        test    bx, bx                  ; starts above the screen?
        jns     .top_ok
        add     dx, bx                  ; cut off the hidden rows
        xor     bx, bx
.top_ok:
        test    dx, dx
        jle     .skip
        mov     di, SCREEN_H
        sub     di, bx                  ; DI = rows between y and the bottom edge
        cmp     dx, di
        jle     .bottom_ok
        mov     dx, di                  ; cut off the rows below the screen
.bottom_ok:
        test    dx, dx
        jle     .skip

        mov     bp, dx                  ; BP = rows left to draw
        mov     dx, [backbuf_seg]
        mov     es, dx

        push    ax                      ; remember x
        mov     ax, SCREEN_W
        mul     bx                      ; AX = y * 320
        mov     di, ax
        pop     ax
        add     di, ax                  ; DI = y * 320 + x  (first pixel)

        mov     ax, si                  ; AL = color for stosb
.row:
        push    di
        push    cx
        rep     stosb                   ; one horizontal line
        pop     cx
        pop     di
        add     di, SCREEN_W            ; down one row
        dec     bp
        jnz     .row

.skip:
        pop     es
        popa
        ret

; wait_vsync: block until the start of the next vertical retrace
wait_vsync:
        push    ax
        push    dx
        mov     dx, 3DAh                ; VGA input status register
.wait_end:                              ; if already in retrace, let it finish
        in      al, dx
        test    al, 08h
        jnz     .wait_end
.wait_start:                             ; now wait for the next one to begin
        in      al, dx
        test    al, 08h
        jz      .wait_start
        pop     dx
        pop     ax
        ret

; flip_buffer: copy the back buffer to the screen
flip_buffer:
        push    ds
        push    es
        push    si
        push    di
        push    cx
        mov     ax, [backbuf_seg]
        mov     ds, ax                  ; source      = back buffer
        mov     ax, VGA_SEG
        mov     es, ax                  ; destination = video memory
        xor     si, si
        xor     di, di
        mov     cx, SCREEN_W * SCREEN_H / 2
        rep     movsw
        pop     cx
        pop     di
        pop     si
        pop     es
        pop     ds
        ret
