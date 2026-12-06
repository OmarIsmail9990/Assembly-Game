; ============================================================
; hud.asm -- a tiny bitmap font, the score display, the win banner
;
; Every glyph is a 3x5 grid of pixels. Each row is stored as one byte
; whose low 3 bits are the pixels (bit 2 = left, bit 0 = right), e.g.
; the digit 7 is:    111  = 7
;                    001  = 1
;                    001  = 1
;                    010  = 2
;                    010  = 2
; Each font pixel is drawn as a square of [glyph_scale] screen pixels,
; so the same font works for the small score and the big banner.
; ============================================================

HUD_X           equ 8                   ; where the score digits start
HUD_Y           equ 8
HUD_SCALE       equ 2
SCORE_DIGITS    equ 5

; Glyph numbers: 0-9 are the digits. Letters for "YOU WIN" follow.
G_Y             equ 10
G_O             equ 11
G_U             equ 12
G_W             equ 13
G_I             equ 14
G_N             equ 15
G_SPACE         equ 16

; ------------------------------------------------------------
; draw_glyph: draw one character into the back buffer
; In:  AX = x, BX = y, SI = glyph number, [glyph_scale] = pixel size
; All registers are preserved.
; ------------------------------------------------------------
draw_glyph:
        pusha
        mov     [dg_x], ax
        mov     [dg_y], bx
        mov     ax, si
        mov     bx, 5                   ; 5 bytes per glyph
        mul     bx
        mov     di, ax
        add     di, font                ; DI -> this glyph's five row bytes
        mov     bp, 5                   ; five rows to draw
.row:
        mov     bx, [dg_y]
        mov     ax, [dg_x]
        test    byte [di], 4            ; left pixel
        jz      .c1
        call    dg_pixel
.c1:
        add     ax, [glyph_scale]
        test    byte [di], 2            ; middle pixel
        jz      .c2
        call    dg_pixel
.c2:
        add     ax, [glyph_scale]
        test    byte [di], 1            ; right pixel
        jz      .c3
        call    dg_pixel
.c3:
        mov     ax, [glyph_scale]
        add     [dg_y], ax              ; next row down
        inc     di
        dec     bp
        jnz     .row
        popa
        ret

; dg_pixel: one font pixel (a white square) at AX, BX.  AX, BX preserved.
dg_pixel:
        push    cx
        push    dx
        push    si
        mov     cx, [glyph_scale]
        mov     dx, cx
        mov     si, COL_WHITE
        call    fill_rect
        pop     si
        pop     dx
        pop     cx
        ret

; ------------------------------------------------------------
; draw_score: black plate with the score as SCORE_DIGITS digits
; ------------------------------------------------------------
draw_score:
        pusha
        mov     word [glyph_scale], HUD_SCALE

        mov     ax, HUD_X - 2           ; background plate
        mov     bx, HUD_Y - 2
        mov     cx, SCORE_DIGITS * 4 * HUD_SCALE + 2
        mov     dx, 5 * HUD_SCALE + 4
        mov     si, COL_EDGE
        call    fill_rect

        ; Peel digits off the number from the right: score / 10 gives the
        ; rest, score mod 10 is the digit to draw.
        mov     ax, [score]
        mov     di, HUD_X + (SCORE_DIGITS - 1) * 4 * HUD_SCALE
        mov     cx, SCORE_DIGITS
.next:
        xor     dx, dx
        mov     bx, 10
        div     bx                      ; AX = quotient, DX = remainder
        push    ax
        mov     si, dx                  ; glyph number = the digit
        mov     ax, di
        mov     bx, HUD_Y
        call    draw_glyph              ; preserves CX and DI
        pop     ax
        sub     di, 4 * HUD_SCALE       ; move one digit to the left
        loop    .next
        popa
        ret

; ------------------------------------------------------------
; draw_win_banner: "YOU WIN" in big letters in the middle of the screen
; ------------------------------------------------------------
draw_win_banner:
        pusha
        mov     ax, 96                  ; black plate behind the text
        mov     bx, 72
        mov     cx, 128
        mov     dx, 36
        mov     si, COL_EDGE
        call    fill_rect

        mov     word [glyph_scale], 4
        mov     bp, banner_text         ; BP -> current letter
        mov     cx, 7                   ; seven characters
        mov     dx, 106                 ; x of the current letter
.next:
        mov     al, [bp]
        xor     ah, ah
        mov     si, ax                  ; glyph number
        mov     ax, dx
        mov     bx, 80
        call    draw_glyph              ; preserves everything
        add     dx, 16                  ; 3 pixels * 4 + 4 gap
        inc     bp
        loop    .next
        popa
        ret

; ---------- data ----------
glyph_scale     dw 2
dg_x            dw 0
dg_y            dw 0

banner_text     db G_Y, G_O, G_U, G_SPACE, G_W, G_I, G_N

font:
        db 7,5,5,5,7                    ; 0
        db 2,6,2,2,7                    ; 1
        db 7,1,7,4,7                    ; 2
        db 7,1,7,1,7                    ; 3
        db 5,5,7,1,1                    ; 4
        db 7,4,7,1,7                    ; 5
        db 7,4,7,5,7                    ; 6
        db 7,1,1,2,2                    ; 7
        db 7,5,7,5,7                    ; 8
        db 7,5,7,1,7                    ; 9
        db 5,5,2,2,2                    ; Y
        db 7,5,5,5,7                    ; O
        db 5,5,5,5,7                    ; U
        db 5,5,7,7,5                    ; W
        db 7,2,2,2,7                    ; I
        db 7,5,5,5,5                    ; N
        db 0,0,0,0,0                    ; (space)
