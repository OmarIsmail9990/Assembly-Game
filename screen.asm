; ============================================================
; screen.asm -- drawing
;
; We never draw straight to the screen (that flickers). Everything is
; drawn into a hidden back buffer, then copied to the screen in one go.
; ============================================================

; init_screen: 320x200 graphics mode, back buffer, BIOS font
init_screen:
        mov     ax, cs
        add     ax, 1000h               ; back buffer = the 64 KB after our segment
        mov     [backbuf], ax
        mov     ax, 0013h               ; 320x200, 256 colors
        int     10h
        mov     ax, 1130h               ; ask the BIOS where its 8x8 font is
        mov     bh, 3
        int     10h                     ; -> ES:BP
        mov     [font_seg], es
        mov     [font_off], bp
        push    cs
        pop     es

        mov     si, picture_colors      ; load the pictures' colors into the palette
.color:
        lodsb                           ; palette slot (0 = end of the list)
        test    al, al
        jz      .done
        mov     dx, 3C8h                ; VGA: which slot to change
        out     dx, al
        inc     dx                      ; VGA: its red, green and blue
        mov     cx, 3
.rgb:
        lodsb
        out     dx, al
        loop    .rgb
        jmp     .color
.done:
        ret

; draw_picture: AX = x, BX = y, SI = picture, CL = width, CH = height
; The picture is text, one character per pixel. '.' is see-through; any
; other character is drawn using itself as the color number.
; Keeps all registers.
draw_picture:
        pusha
        mov     bp, si                  ; BP -> next pixel of the picture
        mov     di, ax                  ; DI = left edge
.row:
        mov     ax, di
        push    cx                      ; save the width for the next row
.pixel:
        mov     dl, [bp]
        inc     bp
        cmp     dl, '.'
        je      .next
        push    cx
        xor     dh, dh
        mov     si, dx                  ; color = the character
        mov     cx, 1
        mov     dx, 1
        call    fill_rect
        pop     cx
.next:
        inc     ax
        dec     cl
        jnz     .pixel
        pop     cx
        inc     bx                      ; next row down
        dec     ch
        jnz     .row
        popa
        ret

; clear_buffer: fill the back buffer with sky
clear_buffer:
        mov     es, [backbuf]
        xor     di, di
        mov     cx, SCREEN_W * SCREEN_H / 2
        mov     ax, SKY * 257           ; two sky pixels per word
        rep     stosw
        push    cs
        pop     es
        ret

; fill_rect: AX = x, BX = y, CX = width, DX = height, SI = color
; Cut to fit the screen, so things can be partly (or fully) off screen.
; Keeps all registers.
fill_rect:
        pusha
        push    es
        add     cx, ax                  ; CX = right edge
        add     dx, bx                  ; DX = bottom edge
        cmp     ax, 0
        jge     .left_ok
        xor     ax, ax
.left_ok:
        cmp     bx, 0
        jge     .top_ok
        xor     bx, bx
.top_ok:
        cmp     cx, SCREEN_W
        jle     .right_ok
        mov     cx, SCREEN_W
.right_ok:
        cmp     dx, SCREEN_H
        jle     .bottom_ok
        mov     dx, SCREEN_H
.bottom_ok:
        sub     cx, ax                  ; CX = width that is on screen
        jle     .done
        sub     dx, bx                  ; DX = height that is on screen
        jle     .done

        mov     es, [backbuf]
        imul    di, bx, SCREEN_W
        add     di, ax                  ; DI = y * 320 + x
        mov     ax, si                  ; AL = color
.row:
        push    cx
        push    di
        rep     stosb                   ; one line
        pop     di
        pop     cx
        add     di, SCREEN_W            ; next line down
        dec     dx
        jnz     .row
.done:
        pop     es
        popa
        ret

; draw_text: AX = x, BX = y, SI = text ending in 0, DI = size of one font pixel
; Draws white letters using the BIOS 8x8 font. Keeps all registers.
draw_text:
        pusha
        push    es
        mov     [text_x], ax
        mov     [text_y], bx
        mov     [text_size], di
.char:
        lodsb
        test    al, al
        jz      .done
        xor     ah, ah
        shl     ax, 3                   ; 8 bytes per character
        mov     di, ax
        add     di, [font_off]          ; DI -> the character's 8 rows
        mov     es, [font_seg]
        mov     bx, [text_y]
        mov     bp, 8                   ; 8 rows
.row:
        mov     dl, [es:di]             ; one row, bit 7 = leftmost pixel
        mov     ax, [text_x]
        mov     cx, 8                   ; 8 pixels per row
.pixel:
        shl     dl, 1                   ; next pixel into the carry flag
        jnc     .next_pixel
        push    cx
        push    dx
        push    si
        mov     cx, [text_size]
        mov     dx, cx
        mov     si, WHITE
        call    fill_rect
        pop     si
        pop     dx
        pop     cx
.next_pixel:
        add     ax, [text_size]
        loop    .pixel
        add     bx, [text_size]
        inc     di
        dec     bp
        jnz     .row
        mov     ax, [text_size]
        shl     ax, 3
        add     [text_x], ax            ; move right one character
        jmp     .char
.done:
        pop     es
        popa
        ret

; show_buffer: wait for the screen refresh, then copy the back buffer to it
show_buffer:
        mov     dx, 3DAh                ; VGA status port, bit 3 = refreshing
.wait_end:
        in      al, dx
        test    al, 8
        jnz     .wait_end
.wait_start:
        in      al, dx
        test    al, 8
        jz      .wait_start

        push    ds
        mov     ax, 0A000h              ; video memory
        mov     es, ax
        mov     ds, [backbuf]
        xor     si, si
        xor     di, di
        mov     cx, SCREEN_W * SCREEN_H / 2
        rep     movsw
        pop     ds
        push    cs
        pop     es
        ret

; ---------- data ----------
; Colors used by the pictures (hero, goblins). Each picture letter is
; drawn with the palette slot of the same number, so we load:
;   palette slot (the letter), red, green, blue   (from 0 to 63)
picture_colors:
        db 'K',  0,  0,  0              ; black outline
        db 's', 50, 38, 26              ; hero: skin shadow
        db 'S', 62, 50, 39              ;       skin
        db 'L', 63, 60, 51              ;       light skin
        db 'r', 30,  4,  6              ;       dark red clothes
        db 'R', 52, 10, 10              ;       red clothes
        db 'W', 60, 60, 56              ; goblins: horns and teeth
        db 'H', 40, 48, 38              ;          helmet
        db 'h', 24, 34, 21              ;          helmet rim
        db 'E', 62, 16, 32              ;          eye
        db 'P', 58, 32, 28              ; red goblin: skin
        db 'p', 41, 24, 16              ;             skin shadow
        db 'T', 33, 39, 18              ;             green shirt
        db 't', 19, 26, 12              ;             shirt shadow
        db 'C', 36, 36, 36              ;             stone club
        db 'c', 22, 22, 22              ;             club handle
        db 'G', 39, 56, 24              ; green goblin: skin
        db 'g', 19, 37, 10              ;               skin shadow
        db 'U', 32, 20,  8              ;               brown shirt
        db 'u', 20, 11,  4              ;               shirt shadow
        db 'B', 46, 30, 12              ;               wooden club
        db 'b', 30, 18,  6              ;               club handle
        db GRASS_LIGHT, 24, 58, 16      ; ground details
        db GRASS_DARK,   0, 30,  0
        db DIRT_LIGHT,  52, 32, 12
        db LEAF,         8, 32, 12      ; floating islands
        db LEAF_LIGHT,  20, 46, 18
        db LEAF_DARK,    3, 19,  8
        db ROCK,        36, 22, 14
        db ROCK_LIGHT,  46, 30, 20
        db ROCK_DARK,   20, 11,  6
        db 0                            ; end of the list

backbuf     dw 0
font_seg    dw 0
font_off    dw 0
text_x      dw 0
text_y      dw 0
text_size   dw 0
