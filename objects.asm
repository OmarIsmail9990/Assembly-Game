; ============================================================
; objects.asm -- enemies, coins and the goal flag
;
; The enemy and coin tables are at the bottom of main.asm.
; Every object has an `alive` field: 0 = squashed / collected.
; Loops walk through a table with DI pointing at the current object.
; ============================================================

struc ENEMY
.x      resw 1                          ; world pixels
.y      resw 1
.dir    resw 1                          ; +1 = walking right, -1 = left
.alive  resw 1
.picture resw 1                         ; red_goblin or green_goblin
endstruc

struc COIN
.x      resw 1                          ; world pixels, top-left of the coin
.y      resw 1
.alive  resw 1
endstruc

ENEMY_SPEED  equ 2                      ; pixels per frame
COIN_SIZE    equ 8
COIN_SCORE   equ 100
STOMP_SCORE  equ 200
STOMP_DEPTH  equ 12                     ; feet this close to an enemy's top = stomp
STOMP_BOUNCE equ -200

; coin column, row  -- a coin in the middle of that tile
%macro coin 2
        dw %1 * TILE + (TILE - COIN_SIZE) / 2
        dw %2 * TILE + (TILE - COIN_SIZE) / 2
        dw 1
%endmacro

; touches_player: does the square at (AX, BX), CX pixels wide, overlap the
; player? Carry set = yes. Keeps all registers.
touches_player:
        pusha
        mov     si, ax
        mov     di, bx
        call    player_box
        sub     si, ax                  ; SI, DI = square's position relative
        sub     di, bx                  ;          to the player
        cmp     si, TILE                ; they overlap when, on both axes,
        jge     .no                     ;   -size < position < TILE
        cmp     di, TILE
        jge     .no
        add     si, cx
        jle     .no
        add     di, cx
        jle     .no
        popa
        stc
        ret
.no:
        popa
        clc
        ret

; update_enemies: walk ENEMY_SPEED pixels; turn around at walls and ledges
update_enemies:
        mov     di, enemies
.next:
        cmp     word [di + ENEMY.alive], 0
        je      .skip
        imul    ax, [di + ENEMY.dir], ENEMY_SPEED
        add     ax, [di + ENEMY.x]      ; AX = x after the step
        mov     bx, [di + ENEMY.y]
        call    box_solid               ; wall in the way?
        jc      .turn

        push    ax                      ; floor under the front foot?
        cmp     word [di + ENEMY.dir], 0
        jl      .front
        add     ax, TILE - 1
.front:
        add     bx, TILE
        call    is_solid
        pop     ax
        jnc     .turn

        mov     [di + ENEMY.x], ax      ; all clear: step
        jmp     .skip
.turn:
        neg     word [di + ENEMY.dir]
.skip:
        add     di, ENEMY_size
        cmp     di, enemies_end
        jb      .next
        ret

; check_enemies: landing on an enemy squashes it, any other touch kills you
check_enemies:
        mov     di, enemies
.next:
        cmp     word [di + ENEMY.alive], 0
        je      .skip
        mov     ax, [di + ENEMY.x]
        mov     bx, [di + ENEMY.y]
        mov     cx, TILE
        call    touches_player
        jnc     .skip

        cmp     word [player_vy], 0     ; stomp = falling ...
        jle     .hurt
        call    player_box
        add     bx, TILE
        sub     bx, [di + ENEMY.y]      ; ... with feet near the enemy's top
        cmp     bx, STOMP_DEPTH
        jg      .hurt
        mov     word [di + ENEMY.alive], 0
        mov     word [player_vy], STOMP_BOUNCE
        add     word [score], STOMP_SCORE
.skip:
        add     di, ENEMY_size
        cmp     di, enemies_end
        jb      .next
        ret
.hurt:
        mov     word [death_timer], DEATH_FRAMES
        mov     word [player_vy], DEATH_VEL
        mov     si, lose_sound
        jmp     play_sound

; draw_enemies: each enemy's goblin picture
draw_enemies:
        mov     di, enemies
.next:
        cmp     word [di + ENEMY.alive], 0
        je      .skip
        mov     ax, [di + ENEMY.x]
        sub     ax, [camera_x]
        mov     bx, [di + ENEMY.y]
        mov     si, [di + ENEMY.picture]
        mov     cl, TILE
        mov     ch, TILE
        call    draw_picture
.skip:
        add     di, ENEMY_size
        cmp     di, enemies_end
        jb      .next
        ret

; check_coins: collect every coin the player touches
check_coins:
        mov     di, coins
.next:
        cmp     word [di + COIN.alive], 0
        je      .skip
        mov     ax, [di + COIN.x]
        mov     bx, [di + COIN.y]
        mov     cx, COIN_SIZE
        call    touches_player
        jnc     .skip
        mov     word [di + COIN.alive], 0
        add     word [score], COIN_SCORE
        mov     si, coin_sound
        call    play_sound
.skip:
        add     di, COIN_size
        cmp     di, coins_end
        jb      .next
        ret

; draw_coins: brown rim, yellow middle
draw_coins:
        mov     di, coins
.next:
        cmp     word [di + COIN.alive], 0
        je      .skip
        mov     ax, [di + COIN.x]
        mov     bx, [di + COIN.y]
        call    set_draw_pos
        part    0, 0, COIN_SIZE, COIN_SIZE, BROWN
        part    1, 1, COIN_SIZE - 2, COIN_SIZE - 2, YELLOW
.skip:
        add     di, COIN_size
        cmp     di, coins_end
        jb      .next
        ret

; ---------- the goblins, 16x16, one character per pixel ----------
; K black   W horns/teeth   H h helmet   E eye
; red goblin:   P p skin   T t shirt   C c club
; green goblin: G g skin   U u shirt   B b club
red_goblin:
        db ".K.........K...."
        db "KWK.......KWK..."
        db "KWKKKKKKKKKWK..."
        db ".KKHHHHHHHKK...."
        db ".KHHHHHHHHHK..K."
        db "KhhhhhhhhhhhKKCK"
        db "KKpPPPPPEEPKKCCK"
        db "KPpPPPPPEKPPKCCK"
        db "KKpPPPPPPPPPPKCK"
        db ".KppPKWKKWPKKcK."
        db "..KKpPPPPPKKKcK."
        db ".KTTKKKKKKTKPcK."
        db "KPKTTTTTTKPPPKK."
        db "KPKTTTTTTTKKK..."
        db ".KKKtKKKtKK....."
        db "..KKKK.KKKK....."

green_goblin:
        db ".K.........K...."
        db "KWK.......KWK..."
        db "KWKKKKKKKKKWK..."
        db ".KKHHHHHHHKK...."
        db ".KHHHHHHHHHK..K."
        db "KhhhhhhhhhhhKKBK"
        db "KKgGGGGGEEGKKBBK"
        db "KGgGGGGGEKGGKBBK"
        db "KKgGGGGGGGGGGKBK"
        db ".KggGKWKKWGKKbK."
        db "..KKgGGGGGKKKbK."
        db ".KUUKKKKKKUKGbK."
        db "KGKUUUUUUKGGGKK."
        db "KGKUUUUUUUKKK..."
        db ".KKKuKKKuKK....."
        db "..KKKK.KKKK....."

%if $ - green_goblin != TILE * TILE
%error "every goblin row must have TILE (16) characters"
%endif

; check_goal: win when the middle of the player is on the flag pole
check_goal:
        call    player_box
        add     ax, TILE / 2
        add     bx, TILE / 2
        call    tile_at
        cmp     al, 'T'
        je      .win
        cmp     al, 'F'
        jne     .done
.win:
        mov     byte [won], 1
        mov     si, win_sound
        call    play_sound
.done:
        ret
