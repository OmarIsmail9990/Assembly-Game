; ============================================================
; items.asm -- coins, the score, and the goal flag
;
; Every coin is a 6-byte record in the `coins` table:
;     +0  x      world pixel x of its top-left corner  (coins are 8x8)
;     +2  y      pixel y of its top-left corner
;     +4  alive  1 = still there, 0 = collected
;
; Coin positions are written as TILE coordinates with the `coin`
; macro (column, row) and centered inside their tile automatically.
; ============================================================

COIN_COUNT      equ 15
COIN_REC        equ 6
COIN_SIZE       equ 8
COIN_X          equ 0
COIN_Y          equ 2
COIN_ALIVE      equ 4
COIN_SCORE      equ 100

; coin <column>, <row>: one coin record centered in that tile
%macro coin 2
        dw %1 * TILE_SIZE + (TILE_SIZE - COIN_SIZE) / 2
        dw %2 * TILE_SIZE + (TILE_SIZE - COIN_SIZE) / 2
        dw 1
%endmacro

; init_coins: copy the starting table into the live table
init_coins:
        push    si
        push    di
        push    cx
        mov     si, coin_init
        mov     di, coins
        mov     cx, COIN_COUNT * COIN_REC / 2
        rep     movsw
        pop     cx
        pop     di
        pop     si
        ret

; ------------------------------------------------------------
; check_coins: collect any coin the player touches (+COIN_SCORE each)
; The player box is 16x16 and a coin is 8x8, so they overlap when
;     -COIN_SIZE < coin - player < PLAYER size     on BOTH axes.
; ------------------------------------------------------------
check_coins:
        cmp     word [death_timer], 0
        jne     .nothing
        pusha
        mov     si, coins
        mov     cx, COIN_COUNT
.next:
        cmp     word [si + COIN_ALIVE], 0
        je      .skip

        mov     ax, [si + COIN_X]
        sub     ax, [player_x]          ; coin x relative to the player
        cmp     ax, -COIN_SIZE
        jle     .skip
        cmp     ax, PLAYER_W
        jge     .skip

        mov     ax, [si + COIN_Y]
        mov     bx, [player_y]
        sar     bx, FRAC_BITS
        sub     ax, bx                  ; coin y relative to the player
        cmp     ax, -COIN_SIZE
        jle     .skip
        cmp     ax, PLAYER_H
        jge     .skip

        mov     word [si + COIN_ALIVE], 0       ; got it
        add     word [score], COIN_SCORE
.skip:
        add     si, COIN_REC
        loop    .next
        popa
.nothing:
        ret

; draw_coins: brown rim with a yellow middle
; DI = current record, BP = coins left (fill_rect preserves both)
draw_coins:
        pusha
        mov     di, coins
        mov     bp, COIN_COUNT
.next:
        cmp     word [di + COIN_ALIVE], 0
        je      .skip
        mov     ax, [di + COIN_X]
        sub     ax, [camera_x]
        mov     bx, [di + COIN_Y]
        mov     cx, COIN_SIZE
        mov     dx, COIN_SIZE
        mov     si, COL_DIRT
        call    fill_rect
        inc     ax
        inc     bx
        mov     cx, COIN_SIZE - 2
        mov     dx, COIN_SIZE - 2
        mov     si, COL_COIN
        call    fill_rect
.skip:
        add     di, COIN_REC
        dec     bp
        jnz     .next
        popa
        ret

; ------------------------------------------------------------
; check_goal: is the middle of the player inside a flag pole tile?
; ------------------------------------------------------------
check_goal:
        cmp     word [death_timer], 0
        jne     .done
        mov     ax, [player_x]
        add     ax, PLAYER_W / 2
        mov     bx, [player_y]
        sar     bx, FRAC_BITS
        add     bx, PLAYER_H / 2
        call    get_tile                ; AL = tile under the player's middle
        cmp     al, 'F'
        je      .win
        cmp     al, 'T'
        jne     .done
.win:
        mov     byte [game_won], 1
.done:
        ret

; ---------- data ----------
score           dw 0
game_won        db 0

; Starting table: tile column, tile row
coin_init:
        coin  8, 10                     ; on the ground
        coin 12,  9                     ; above the two little blocks
        coin 13,  9
        coin 19,  7                     ; above the first brick platform
        coin 20,  7
        coin 21,  7
        coin 27,  4                     ; above the high bricks
        coin 28,  4
        coin 34,  8                     ; on top of the short pillar
        coin 35,  8
        coin 40,  7                     ; on top of the tall pillar
        coin 41,  7
        coin 46,  7                     ; above the last bricks
        coin 56,  6                     ; on the staircase top
        coin 57,  6
coin_init_end:

%if (coin_init_end - coin_init) != (COIN_COUNT * COIN_REC)
%error "COIN_COUNT does not match the number of coin lines in coin_init"
%endif

coins:
        times COIN_COUNT * COIN_REC db 0
