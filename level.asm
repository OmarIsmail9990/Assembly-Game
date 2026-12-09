; ============================================================
; level.asm -- the map, drawing it, asking about tiles, the camera
;
; The level is text, one character per 16x16 tile:
;     .  air         #  ground (solid)     B  floating island (solid)
;     T  flag top    F  flag pole          (touch either to win)
;
; Positions are WORLD pixels (0 .. 959). The camera decides which
; part of the world is on screen:   screen x = world x - camera_x
; ============================================================

level_map:
        db "............................................................"
        db "............................................................"
        db "..........................................................T."
        db "..........................................................F."
        db "..........................................................F."
        db "..........................BBBB............................F."
        db "..........................................................F."
        db ".......................................................#####"
        db "..................BBBBB.................##...BBB......######"
        db "..................................##....##...........#######"
        db "............##....................##....##..........########"
        db "############################################################"

%if $ - level_map != LEVEL_W * LEVEL_H
%error "every row of level_map must have LEVEL_W characters"
%endif

; tile_at: AL = the tile at world pixel (AX, BX). Keeps everything but AX.
; Outside the map: walls on the left, right and bottom, air above.
tile_at:
        push    bx
        push    si
        mov     si, ax
        mov     al, '#'
        cmp     si, WORLD_W             ; unsigned, so negative x fails too
        jae     .done
        cmp     bx, 0
        jl      .air
        cmp     bx, LEVEL_H * TILE
        jge     .done
        shr     si, 4                   ; SI = column
        shr     bx, 4                   ; BX = row
        imul    bx, bx, LEVEL_W
        mov     al, [level_map + bx + si]
        jmp     .done
.air:
        mov     al, '.'
.done:
        pop     si
        pop     bx
        ret

; is_solid: carry set if world pixel (AX, BX) is ground or brick.
; Keeps all registers.
is_solid:
        push    ax
        call    tile_at
        cmp     al, '#'
        je      .yes
        cmp     al, 'B'
        je      .yes
        pop     ax
        clc
        ret
.yes:
        pop     ax
        stc
        ret

; box_solid: carry set if a 16x16 box at (AX, BX) overlaps a solid tile.
; The box is one tile big, so checking its four corners is enough.
; Keeps all registers.
box_solid:
        push    ax
        push    bx
        call    is_solid                ; top left
        jc      .done
        add     ax, TILE - 1
        call    is_solid                ; top right
        jc      .done
        add     bx, TILE - 1
        call    is_solid                ; bottom right
        jc      .done
        sub     ax, TILE - 1
        call    is_solid                ; bottom left
.done:
        pop     bx
        pop     ax
        ret

; update_camera: keep the player in the middle, but don't go past the ends
update_camera:
        mov     ax, [player_x]
        sub     ax, (SCREEN_W - TILE) / 2
        jge     .left_ok
        xor     ax, ax
.left_ok:
        cmp     ax, WORLD_W - SCREEN_W
        jle     .right_ok
        mov     ax, WORLD_W - SCREEN_W
.right_ok:
        mov     [camera_x], ax
        ret

; set_draw_pos: aim the `part` macro at world position (AX, BX)
set_draw_pos:
        sub     ax, [camera_x]
        mov     [draw_x], ax
        mov     [draw_y], bx
        ret

; draw_level: draw the tiles that are on screen (about 21 columns of 60)
draw_level:
        mov     word [row], 0
.next_row:
        mov     ax, [camera_x]
        shr     ax, 4
        mov     [col], ax               ; first column on screen
.next_col:
        imul    di, [row], LEVEL_W
        add     di, [col]
        mov     ax, [col]
        shl     ax, 4
        mov     bx, [row]
        shl     bx, 4
        call    set_draw_pos
        mov     al, '.'                 ; remember the tile above this one
        cmp     word [row], 0
        je      .top_row
        mov     al, [level_map + di - LEVEL_W]
.top_row:
        mov     [above], al
        mov     al, [level_map + di - 1] ; and the tiles to its left and right
        mov     [left], al
        mov     al, [level_map + di + 1]
        mov     [right], al
        mov     al, [level_map + di]
        call    draw_tile

        inc     word [col]
        mov     ax, [col]
        cmp     ax, LEVEL_W             ; end of the map?
        jae     .row_done
        shl     ax, 4
        sub     ax, [camera_x]
        cmp     ax, SCREEN_W            ; past the right edge of the screen?
        jl      .next_col
.row_done:
        inc     word [row]
        cmp     word [row], LEVEL_H
        jb      .next_row

        ; the map is 192 pixels tall, the screen 200: fill the strip below
        rect    0, LEVEL_H * TILE, SCREEN_W, SCREEN_H - LEVEL_H * TILE, BROWN
        ret

; draw_tile: draw tile character AL at [draw_x], [draw_y]
draw_tile:
        cmp     al, '#'
        je      .ground
        cmp     al, 'B'
        je      .island
        cmp     al, 'T'
        je      .flag
        cmp     al, 'F'
        je      .pole
        ret
.ground:
        part    0, 0, TILE, TILE, BROWN
        test    byte [col], 1           ; two dirt patterns, every other column
        jnz     .dirt_b
        part    12, 6, 2, 1, DIRT_LIGHT
        part    6, 14, 2, 1, DIRT_LIGHT
        jmp     .grass
.dirt_b:
        part    6, 6, 2, 1, DIRT_LIGHT
        part    13, 14, 2, 1, DIRT_LIGHT
.grass:
        cmp     byte [above], '#'       ; grass only where nothing is on top
        je      .done
        part    0, 0, TILE, 4, GREEN
        part    0, 0, TILE, 1, GRASS_LIGHT
        part    2, 4, 3, 2, GREEN       ; grass hanging over the dirt
        part    8, 4, 2, 1, GREEN
        part    12, 4, 2, 2, GREEN
        part    5, 1, 2, 1, GRASS_DARK  ; a few darker blades
        part    11, 2, 2, 1, GRASS_DARK
.done:
        ret
.island:                                ; a piece of a floating island
        part    0, 4, TILE, 8, ROCK
        part    4, 6, 3, 1, ROCK_LIGHT
        part    0, 9, TILE, 3, ROCK_DARK
        test    byte [col], 1           ; two jagged bottoms, every other column
        jnz     .rock_b
        part    2, 12, 11, 2, ROCK_DARK
        part    5, 14, 4, 2, ROCK_DARK
        jmp     .island_top
.rock_b:
        part    1, 12, 13, 2, ROCK_DARK
        part    9, 14, 3, 1, ROCK_DARK
.island_top:
        part    0, 0, TILE, 5, LEAF     ; grass on top
        part    0, 4, TILE, 1, LEAF_DARK
        part    2, 0, 5, 1, LEAF_LIGHT
        part    10, 1, 4, 1, LEAF_LIGHT
        part    3, 5, 2, 5, LEAF_DARK   ; vines hanging down
        part    11, 5, 1, 3, LEAF_DARK
        ; round off the rock at both ends of the island (paint sky over the corners)
        cmp     byte [left], 'B'
        je      .right_end
        part    0, 6, 2, 10, SKY
        part    2, 10, 2, 6, SKY
.right_end:
        cmp     byte [right], 'B'
        je      .done
        part    14, 6, 2, 10, SKY
        part    12, 10, 2, 6, SKY
        ret
.flag:
        part    9, 2, 7, 6, LIME        ; the flag, then the pole below
.pole:
        part    7, 0, 2, TILE, GRAY
        ret

; draw_clouds: white clouds that move at half speed, so they look far away
draw_clouds:
        mov     di, clouds
.next:
        mov     ax, [camera_x]
        shr     ax, 1                   ; half the camera's movement
        neg     ax
        add     ax, [di]
        mov     [draw_x], ax
        mov     ax, [di + 2]
        mov     [draw_y], ax
        part    0, 6, 32, 6, WHITE      ; flat bottom
        part    5, 2, 12, 6, WHITE      ; small puff
        part    15, 0, 12, 8, WHITE     ; bigger puff
        add     di, 4
        cmp     di, clouds_end
        jb      .next
        ret

; ---------- data ----------
; clouds: x, y
clouds:
        dw  30, 24
        dw 150, 44
        dw 260, 16
        dw 380, 36
        dw 500, 20
        dw 610, 42
clouds_end:

row         dw 0
col         dw 0
above       db 0                        ; the tiles around the one being drawn
left        db 0
right       db 0
