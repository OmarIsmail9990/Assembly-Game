; ============================================================
; player.asm -- movement, gravity, jumping, tile collision
;
; Position and speed:
;   player_x   = whole pixels
;   player_y   = FIXED POINT, 6 fractional bits (pixels * 64)
;   player_vy  = fixed point too (pixels per frame * 64)
;   y_in_pixels = player_y >> 6
;
; COLLISION STRATEGY: move on ONE axis at a time.
;   1. Try the horizontal move. If the new box overlaps a solid tile,
;      push the player back flush against that tile.
;   2. Then try the vertical move and do the same.
; Handling the axes separately is what lets you slide along a wall
; or land on a platform without sticking to it.
;
; The player box is exactly one tile (16x16), so testing its four
; corners is enough to detect any overlap.
; ============================================================

FRAC_BITS       equ 6
MOVE_SPEED      equ 6                       ; pixels per frame (was 4, originally 2)
GRAVITY         equ 24                      ; added to vy every frame (~0.38 px)
JUMP_VEL        equ -544                    ; initial upward speed (~8.5 px)
MAX_FALL        equ 640                     ; terminal velocity (10 px/frame)
START_X         equ 40
START_Y         equ 160                     ; pixels: standing on the floor

DEATH_FRAMES    equ 100                     ; length of the death animation
DEATH_VEL       equ -380                    ; how hard he is thrown upward

; reset_game: put everything back to the start of the level
; (Score and coins reset too, so you can't farm points by dying.)
reset_game:
        call    init_player
        call    init_enemies
        call    init_coins
        mov     word [score], 0
        mov     byte [game_won], 0
        ret

; kill_player: start the death animation (called when an enemy hurts us)
kill_player:
        mov     word [death_timer], DEATH_FRAMES
        mov     word [player_vy], DEATH_VEL
        mov     byte [on_ground], 0
        ret

; init_player: starting position
init_player:
        mov     word [death_timer], 0
        mov     word [player_x], START_X
        mov     word [player_y], START_Y << FRAC_BITS
        mov     word [player_vy], 0
        mov     byte [on_ground], 1
        ret

; ------------------------------------------------------------
; box_hits_solid: does a player-sized box at (AX, BX) overlap a solid tile?
; In:  AX = left edge (pixels), BX = top edge (pixels)
; Out: carry SET = overlapping something solid.  Registers preserved.
; ------------------------------------------------------------
box_hits_solid:
        push    ax
        push    bx
        call    is_solid                ; top-left corner
        jc      .done
        add     ax, PLAYER_W - 1
        call    is_solid                ; top-right
        jc      .done
        add     bx, PLAYER_H - 1
        call    is_solid                ; bottom-right
        jc      .done
        sub     ax, PLAYER_W - 1
        call    is_solid                ; bottom-left
.done:
        pop     bx                      ; POP keeps the carry flag intact
        pop     ax
        ret

; ------------------------------------------------------------
; update_player: one frame of input + physics
; ------------------------------------------------------------
update_player:
        ; ===== 0. dying? =====
        ; While the death timer runs the player ignores input and ignores
        ; the level: he just flies up, then falls out of the bottom of the
        ; screen. When the timer hits zero the whole level restarts.
        cmp     word [death_timer], 0
        je      .alive
        mov     ax, [player_vy]
        add     ax, GRAVITY
        cmp     ax, MAX_FALL
        jle     .dead_fall_ok
        mov     ax, MAX_FALL
.dead_fall_ok:
        mov     [player_vy], ax
        add     [player_y], ax
        dec     word [death_timer]
        jnz     .still_dead
        call    reset_game
.still_dead:
        ret

.alive:
        ; ===== 1. horizontal movement =====
        xor     cx, cx                  ; CX = how far we want to move
        cmp     byte [keys + KEY_LEFT], 0
        je      .no_left
        sub     cx, MOVE_SPEED
.no_left:
        cmp     byte [keys + KEY_RIGHT], 0
        je      .no_right
        add     cx, MOVE_SPEED
.no_right:
        test    cx, cx
        jz      .vertical               ; not moving sideways

        mov     ax, [player_x]
        add     ax, cx                  ; AX = proposed new x
        mov     bx, [player_y]
        sar     bx, FRAC_BITS           ; BX = current y in pixels
        call    box_hits_solid
        jnc     .x_free

        ; We hit a wall. Snap flush against the tile we ran into.
        test    cx, cx
        js      .snap_left
        add     ax, PLAYER_W - 1        ; moving right: look at the right edge
        sar     ax, 4                   ; tile column we are inside
        shl     ax, 4                   ; its left edge in pixels
        sub     ax, PLAYER_W            ; stand just to the left of it
        jmp     .x_free
.snap_left:
        sar     ax, 4                   ; tile column of our left edge
        inc     ax                      ; the column to its right...
        shl     ax, 4                   ; ...starts here: stand just right of the wall
.x_free:
        mov     [player_x], ax

        ; ===== 2. jump (only when standing on something) =====
.vertical:
        cmp     byte [on_ground], 0
        je      .no_jump
        cmp     byte [keys + KEY_SPACE], 0
        je      .no_jump
        mov     word [player_vy], JUMP_VEL
.no_jump:

        ; ===== 3. gravity, capped at MAX_FALL =====
        mov     ax, [player_vy]
        add     ax, GRAVITY
        cmp     ax, MAX_FALL
        jle     .fall_ok
        mov     ax, MAX_FALL
.fall_ok:
        mov     [player_vy], ax

        ; ===== 4. vertical movement + collision =====
        add     ax, [player_y]
        mov     [player_y], ax          ; tentatively accept the move
        mov     bx, ax
        sar     bx, FRAC_BITS           ; BX = new y in pixels
        mov     ax, [player_x]
        call    box_hits_solid
        jnc     .check_ground

        cmp     word [player_vy], 0
        jl      .hit_ceiling

        ; --- falling: land on top of the tile below ---
        add     bx, PLAYER_H - 1        ; y of our feet
        sar     bx, 4                   ; tile row our feet are in
        shl     bx, 4                   ; top of that row in pixels
        sub     bx, PLAYER_H            ; our top edge so the feet touch it
        shl     bx, FRAC_BITS           ; back to fixed point
        mov     [player_y], bx
        mov     word [player_vy], 0
        jmp     .check_ground

.hit_ceiling:                           ; --- rising: bonk the head ---
        sar     bx, 4                   ; tile row of our head
        inc     bx                      ; the row below it...
        shl     bx, 4                   ; ...starts here
        shl     bx, FRAC_BITS
        mov     [player_y], bx
        mov     word [player_vy], 0

        ; ===== 5. are we standing on something? =====
        ; Probe 1 pixel below the feet. We can't rely on the landing code
        ; alone: gravity moves us a fraction of a pixel each frame, so on
        ; most frames we are "floating" a hair above the floor.
.check_ground:
        mov     byte [on_ground], 0
        cmp     word [player_vy], 0
        jl      .done                   ; moving up: certainly not grounded
        mov     bx, [player_y]
        sar     bx, FRAC_BITS
        inc     bx                      ; one pixel lower
        mov     ax, [player_x]
        call    box_hits_solid
        jnc     .done
        mov     byte [on_ground], 1
.done:
        ret

; draw_player: red square at the current position
draw_player:
        mov     ax, [player_x]
        sub     ax, [camera_x]          ; world x -> screen x
        mov     bx, [player_y]
        sar     bx, FRAC_BITS           ; fixed point -> whole pixels
        mov     cx, PLAYER_W
        mov     dx, PLAYER_H
        mov     si, COL_PLAYER
        call    fill_rect
        ret

; ---------- data ----------
player_x        dw 0
player_y        dw 0
player_vy       dw 0
on_ground       db 0
death_timer     dw 0                        ; 0 = alive, else frames of dying left
