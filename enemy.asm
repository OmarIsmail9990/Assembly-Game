; ============================================================
; enemy.asm -- walking enemies: moving, drawing, and stomp/hurt checks
;
; Every enemy is one 8-byte record in the `enemies` table:
;
;     +0  x      world pixel x of the left edge
;     +2  y      pixel y of the top edge (enemies don't fall: they are
;                placed on a surface and turn around at ledges)
;     +4  dir    +1 = walking right, -1 = walking left   (a whole word)
;     +6  alive  1 = alive, 0 = squashed
;
; SI points at the current record while we loop over the table.
; The starting positions are in enemy_init at the bottom; add more
; by raising ENEMY_COUNT and adding rows there.
; ============================================================

ENEMY_COUNT     equ 6
ENEMY_SIZE      equ 8
ENEMY_X         equ 0
ENEMY_Y         equ 2
ENEMY_DIR       equ 4
ENEMY_ALIVE     equ 6
ENEMY_W         equ PLAYER_W            ; same size as the player, so we can
ENEMY_H         equ PLAYER_H            ; reuse box_hits_solid for them

STOMP_MARGIN    equ 12                  ; feet must be within this many pixels
                                        ; of the enemy's top to count as a stomp
STOMP_BOUNCE    equ -200                ; upward speed after a stomp (fixed point)
STOMP_SCORE     equ 200                 ; points for squashing an enemy

; init_enemies: copy the starting table into the live table
init_enemies:
        push    si
        push    di
        push    cx
        mov     si, enemy_init          ; ES = DS = CS in a .COM file
        mov     di, enemies
        mov     cx, ENEMY_COUNT * ENEMY_SIZE / 2
        rep     movsw
        pop     cx
        pop     di
        pop     si
        ret

; ------------------------------------------------------------
; update_enemies: walk each living enemy one pixel per frame
; Turn around when there is a wall ahead or no ground ahead.
; ------------------------------------------------------------
update_enemies:
        pusha
        mov     si, enemies
        mov     cx, ENEMY_COUNT
.next:
        cmp     word [si + ENEMY_ALIVE], 0
        je      .skip

        mov     ax, [si + ENEMY_X]
        add     ax, [si + ENEMY_DIR]    ; AX = where we want to step
        mov     bx, [si + ENEMY_Y]

        call    box_hits_solid          ; wall in the way?
        jc      .turn

        ; Is there floor under the leading foot? Probe the pixel row just
        ; below the enemy, at its front edge.
        push    ax                      ; remember the new x
        cmp     word [si + ENEMY_DIR], 0
        jl      .front_ok               ; walking left: front edge is x itself
        add     ax, ENEMY_W - 1         ; walking right: front edge is x + 15
.front_ok:
        add     bx, ENEMY_H
        call    is_solid
        pop     ax                      ; POP keeps the carry flag
        jnc     .turn                   ; air ahead -> don't walk off the edge

        mov     [si + ENEMY_X], ax      ; all clear: take the step
        jmp     .skip
.turn:
        neg     word [si + ENEMY_DIR]   ; face the other way (no step this frame)
.skip:
        add     si, ENEMY_SIZE
        loop    .next
        popa
        ret

; ------------------------------------------------------------
; check_enemy_hits: player vs enemies
;   * boxes overlap AND the player is falling onto the top -> stomp
;   * boxes overlap any other way                          -> player dies
; Skipped entirely while the death animation is playing.
; ------------------------------------------------------------
check_enemy_hits:
        cmp     word [death_timer], 0
        jne     .nothing
        pusha
        mov     si, enemies
        mov     cx, ENEMY_COUNT
.next:
        cmp     word [si + ENEMY_ALIVE], 0
        je      .skip

        ; |enemy_x - player_x| must be < 16 ...
        mov     ax, [si + ENEMY_X]
        sub     ax, [player_x]
        jns     .x_abs
        neg     ax
.x_abs:
        cmp     ax, PLAYER_W
        jge     .skip

        ; ... and |enemy_y - player_y| must be < 16 for the boxes to overlap
        mov     bx, [player_y]
        sar     bx, FRAC_BITS           ; player top in pixels
        sub     bx, [si + ENEMY_Y]      ; BX = player_top - enemy_top
        mov     ax, bx
        jns     .y_abs
        neg     ax
.y_abs:
        cmp     ax, PLAYER_H
        jge     .skip

        ; They overlap. Stomp only if we are moving down and our feet
        ; (BX + 16 relative to the enemy's top) are near the enemy's top.
        cmp     word [player_vy], 0
        jle     .hurt
        add     bx, PLAYER_H
        cmp     bx, STOMP_MARGIN
        jg      .hurt

        mov     word [si + ENEMY_ALIVE], 0      ; squash it
        mov     word [player_vy], STOMP_BOUNCE  ; and bounce off
        add     word [score], STOMP_SCORE
        jmp     .skip

.hurt:
        call    kill_player
        jmp     .exit
.skip:
        add     si, ENEMY_SIZE
        loop    .next
.exit:
        popa
.nothing:
        ret

; ------------------------------------------------------------
; draw_enemies: magenta body with two white eyes
; DI = current record, BP = enemies left (fill_rect preserves both)
; ------------------------------------------------------------
draw_enemies:
        pusha
        mov     di, enemies
        mov     bp, ENEMY_COUNT
.next:
        cmp     word [di + ENEMY_ALIVE], 0
        je      .skip

        mov     ax, [di + ENEMY_X]
        sub     ax, [camera_x]          ; world x -> screen x
        mov     bx, [di + ENEMY_Y]
        mov     cx, ENEMY_W
        mov     dx, ENEMY_H
        mov     si, COL_ENEMY
        call    fill_rect

        add     ax, 3                   ; left eye
        add     bx, 4
        mov     cx, 4
        mov     dx, 4
        mov     si, COL_WHITE
        call    fill_rect
        add     ax, 6                   ; right eye
        call    fill_rect
.skip:
        add     di, ENEMY_SIZE
        dec     bp
        jnz     .next
        popa
        ret

; ---------- data ----------
; Starting table: x, y, dir, alive      (y = 160 is the ground, 112 is the
; top of the brick platform at tiles 18-22)
enemy_init:
        dw 176, 160, -1, 1
        dw 304, 112,  1, 1
        dw 450, 160, -1, 1
        dw 600, 160,  1, 1
        dw 720, 160, -1, 1
        dw 780, 160, -1, 1

enemies:
        times ENEMY_COUNT * ENEMY_SIZE db 0
