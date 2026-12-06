; ============================================================
; level.asm -- the tile map, drawing it, and asking about tiles
;
; The level is a grid of 16x16 tiles (60 columns x 12 rows = three
; screens wide). It is stored as readable text, one character per tile:
;
;     .   empty air
;     #   ground block   (solid)
;     B   brick block    (solid)
;     T   top of the goal flag pole, with the flag  (not solid)
;     F   body of the goal flag pole                (not solid)
;
; Touching a T or F tile wins the level (see check_goal in items.asm).
; Edit the rows in level_map below to build your own level.
; All positions in here are WORLD pixels (0 .. WORLD_W-1). Only
; draw_level converts them to screen positions, using camera_x.
; ============================================================

; ---------- draw_level: paint the tiles that are on screen ----------
; Only the ~21 columns the camera can see are drawn, not all 60.
; All registers are preserved.
draw_level:
        pusha

        ; first visible column = camera_x / 16
        mov     ax, [camera_x]
        shr     ax, 4
        mov     [dl_first], ax
        ; last column (exclusive) = first + 21, but never past the map
        add     ax, SCREEN_W / TILE_SIZE + 1
        cmp     ax, LEVEL_W
        jbe     .last_ok
        mov     ax, LEVEL_W
.last_ok:
        mov     [dl_last], ax

        mov     word [dl_row], 0
.row_loop:
        mov     ax, [dl_first]
        mov     [dl_col], ax
.col_loop:
        ; read the tile character: index = row * LEVEL_W + col
        mov     ax, [dl_row]
        mov     bx, LEVEL_W
        mul     bx
        add     ax, [dl_col]
        mov     di, ax
        mov     al, [level_map + di]

        ; screen position of this tile's top-left corner
        mov     bx, [dl_row]
        shl     bx, 4                   ; y = row * 16
        mov     di, [dl_col]
        shl     di, 4                   ; world x = col * 16
        sub     di, [camera_x]          ; screen x (may be partly off-screen;
                                        ; fill_rect clips it). Kept in DI.

        cmp     al, '#'
        je      .ground
        cmp     al, 'B'
        je      .brick
        cmp     al, 'F'
        je      .pole
        cmp     al, 'T'
        je      .flag_top
        jmp     .next                   ; '.' (or anything else): draw nothing

.ground:                                ; brown block with a grass top
        mov     ax, di
        mov     cx, TILE_SIZE
        mov     dx, TILE_SIZE
        mov     si, COL_DIRT
        call    fill_rect
        mov     dx, 4
        mov     si, COL_GRASS
        call    fill_rect               ; AX, BX, CX are still x, y, 16
        jmp     .next

.brick:                                 ; black outline, red fill inside
        mov     ax, di
        mov     cx, TILE_SIZE
        mov     dx, TILE_SIZE
        mov     si, COL_EDGE
        call    fill_rect
        inc     ax
        inc     bx
        mov     cx, TILE_SIZE - 2
        mov     dx, TILE_SIZE - 2
        mov     si, COL_BRICK
        call    fill_rect
        jmp     .next

.pole:                                  ; just a piece of the pole
        mov     ax, di
        call    draw_pole_tile
        jmp     .next

.flag_top:                              ; pole piece plus the flag
        mov     ax, di
        call    draw_pole_tile
        add     ax, 9                   ; flag hangs to the right of the pole
        add     bx, 2
        mov     cx, 7
        mov     dx, 6
        mov     si, COL_FLAG
        call    fill_rect

.next:
        inc     word [dl_col]
        mov     ax, [dl_col]
        cmp     ax, [dl_last]
        jb      .col_loop
        inc     word [dl_row]
        cmp     word [dl_row], LEVEL_H
        jb      .row_loop

        ; The map is 192 pixels tall, the screen is 200: fill the leftover strip
        xor     ax, ax
        mov     bx, LEVEL_H * TILE_SIZE
        mov     cx, SCREEN_W
        mov     dx, SCREEN_H - LEVEL_H * TILE_SIZE
        mov     si, COL_DIRT
        call    fill_rect
        popa
        ret

; draw_pole_tile: a 2-pixel-wide gray pole through the middle of a tile
; In: AX = tile screen x, BX = tile y.  AX and BX are preserved.
draw_pole_tile:
        push    ax
        push    cx
        push    dx
        push    si
        add     ax, 7
        mov     cx, 2
        mov     dx, TILE_SIZE
        mov     si, COL_POLE
        call    fill_rect
        pop     si
        pop     dx
        pop     cx
        pop     ax
        ret

; ---------- get_tile: which tile character is at world pixel (AX, BX)? ----------
; In:  AX = world x, BX = world y (signed: they may be outside the map)
; Out: AL = the tile character.  AX is destroyed; everything else preserved.
;
; Rules for points outside the map:
;   left of / right of the world -> '#'  (invisible walls)
;   below the map                -> '#'
;   above the top of the screen  -> '.'  (you may jump out of the top)
get_tile:
        push    bx
        push    dx
        push    si

        cmp     ax, 0
        jl      .wall
        cmp     ax, WORLD_W
        jge     .wall
        cmp     bx, 0
        jl      .sky
        cmp     bx, LEVEL_H * TILE_SIZE
        jge     .wall

        shr     ax, 4                   ; AX = column
        shr     bx, 4                   ; BX = row
        mov     si, ax                  ; SI = column
        mov     ax, bx
        mov     bx, LEVEL_W
        mul     bx                      ; AX = row * LEVEL_W
        add     si, ax                  ; SI = row * LEVEL_W + column
        mov     al, [level_map + si]
        jmp     .out
.wall:
        mov     al, '#'
        jmp     .out
.sky:
        mov     al, '.'
.out:
        pop     si
        pop     dx
        pop     bx
        ret

; ---------- is_solid: is the WORLD pixel (AX, BX) inside a solid tile? ----------
; Out: carry flag SET = solid, CLEAR = air.  All registers preserved.
; Only '#' and 'B' are solid, so you can walk through the flag pole.
is_solid:
        push    ax
        call    get_tile
        cmp     al, '#'
        je      .solid
        cmp     al, 'B'
        je      .solid
        clc
        jmp     .out
.solid:
        stc
.out:
        pop     ax                      ; POP does not change the carry flag
        ret

; ---------- data ----------
dl_row          dw 0
dl_col          dw 0
dl_first        dw 0
dl_last         dw 0

level_map:
        db "............................................................"      ; row 0   (top of the screen)
        db "............................................................"      ; row 1
        db "..........................................................T."      ; row 2
        db "..........................................................F."      ; row 3
        db "..........................................................F."      ; row 4
        db "..........................BBBB............................F."      ; row 5
        db "..........................................................F."      ; row 6
        db ".......................................................#####"      ; row 7
        db "..................BBBBB.................##...BBB......######"      ; row 8
        db "..................................##....##...........#######"      ; row 9
        db "............##....................##....##..........########"      ; row 10
        db "############################################################"      ; row 11  (the floor)

; Catch typos at build time: the map must be exactly LEVEL_W * LEVEL_H bytes.
%if ($ - level_map) != (LEVEL_W * LEVEL_H)
%error "level_map is not LEVEL_W x LEVEL_H characters - check every row has LEVEL_W"
%endif
