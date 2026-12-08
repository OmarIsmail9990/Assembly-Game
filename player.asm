; ============================================================
; player.asm -- walking, jumping, gravity, dying
;
; player_x is in pixels. player_y and player_vy are in 1/64 pixels,
; so gravity can add a fraction of a pixel per frame and jumps look
; smooth.  Pixel y = player_y >> FRAC.
;
; Moving is done one pixel at a time: if the next pixel would put the
; player inside a wall, he stops there. That is all the collision
; handling there is.
; ============================================================

FRAC         equ 6                      ; 6 fraction bits = 1/64 pixels
SPEED        equ 6                      ; pixels per frame
GRAVITY      equ 24                     ; added to player_vy every frame
JUMP_VEL     equ -544
MAX_FALL     equ 640                    ; fastest fall: 10 pixels per frame
DEATH_FRAMES equ 100                    ; length of the death animation
DEATH_VEL    equ -380                   ; how hard he jumps when dying

; player_box: AX = player x, BX = player y, both in pixels
player_box:
        mov     ax, [player_x]
        mov     bx, [player_y]
        sar     bx, FRAC
        ret

; update_player: one frame of player movement
update_player:
        cmp     word [death_timer], 0
        jne     .dying

        xor     cx, cx                  ; CX = sideways move
        cmp     byte [keys + KEY_LEFT], 0
        je      .not_left
        sub     cx, SPEED
.not_left:
        cmp     byte [keys + KEY_RIGHT], 0
        je      .not_right
        add     cx, SPEED
.not_right:
        call    move_x

        cmp     byte [on_ground], 0     ; jump only when standing on something
        je      .no_jump
        cmp     byte [keys + KEY_SPACE], 0
        je      .no_jump
        mov     word [player_vy], JUMP_VEL
.no_jump:
        call    add_gravity
        call    move_y

        ; standing = not going up, and something solid one pixel below
        mov     byte [on_ground], 0
        cmp     word [player_vy], 0
        jl      .done
        call    player_box
        inc     bx
        call    box_solid
        jnc     .done
        mov     byte [on_ground], 1
.done:
        ret

.dying:                                 ; fly up and fall off the screen,
        call    add_gravity             ; going through everything
        mov     ax, [player_vy]
        add     [player_y], ax
        dec     word [death_timer]
        jnz     .done
        jmp     reset_game

; add_gravity: speed up the fall, up to MAX_FALL
add_gravity:
        mov     ax, [player_vy]
        add     ax, GRAVITY
        cmp     ax, MAX_FALL
        jle     .ok
        mov     ax, MAX_FALL
.ok:
        mov     [player_vy], ax
        ret

; move_x: move CX pixels sideways (negative = left), stopping at walls
move_x:
        call    player_box
.step:
        test    cx, cx
        jz      .done
        mov     dx, 1                   ; DX = one pixel in the right direction
        jg      .go
        neg     dx
.go:
        add     ax, dx
        call    box_solid
        jc      .blocked
        sub     cx, dx
        jmp     .step
.blocked:
        sub     ax, dx                  ; step back out of the wall
.done:
        mov     [player_x], ax
        ret

; move_y: move by player_vy, stopping at floors and ceilings
move_y:
        call    player_box
        mov     cx, [player_y]
        add     cx, [player_vy]
        sar     cx, FRAC
        sub     cx, bx                  ; CX = whole pixels to move
.step:
        test    cx, cx
        jz      .free
        mov     dx, 1
        jg      .go
        neg     dx
.go:
        add     bx, dx
        call    box_solid
        jc      .blocked
        sub     cx, dx
        jmp     .step
.free:                                  ; nothing in the way: keep the fraction
        mov     ax, [player_vy]
        add     [player_y], ax
        ret
.blocked:                               ; landed or bumped the head
        sub     bx, dx
        shl     bx, FRAC
        mov     [player_y], bx
        mov     word [player_vy], 0
        ret

; draw_player: the hero picture, centered in the player's 16x16 box
draw_player:
        call    player_box
        sub     ax, [camera_x]
        add     ax, (TILE - HERO_W) / 2
        add     bx, TILE - HERO_H       ; feet on the bottom of the box
        mov     si, hero
        mov     cl, HERO_W
        mov     ch, HERO_H
        jmp     draw_picture

; ---------- the hero, one character per pixel ----------
; .  see-through      K  black outline
; s  skin shadow      S  skin      L  light skin
; r  dark red         R  red
; (Each letter is also the palette slot its color goes in: see
;  picture_colors in screen.asm.)
HERO_W  equ 11
HERO_H  equ 15
hero:
        db "..KKKKKKK.."
        db ".KsSLLLLLK."
        db "KsSLKLLKLLK"
        db "KsSLKLLKLLK"
        db "KsSLKLLKLLK"
        db "KsSSLLLLLLK"
        db "KssSSSSSSSK"
        db "KKsssssssKK"
        db ".KKKKKKKKK."
        db ".KrRRRRRRK."
        db ".KrRRRRRRK."
        db ".KrRRRRRRK."
        db ".KrRrrrRRK."
        db ".KrrKKKrrK."
        db ".KKKK.KKKK."

%if $ - hero != HERO_W * HERO_H
%error "every row of hero must have HERO_W characters"
%endif
