; ============================================================
; MARIO-STYLE PLATFORMER IN x86 ASSEMBLY  --  STAGE 5
; A red square that runs and jumps through a three-screen-wide,
; scrolling tile level. Collect coins, stomp the walking enemies
; (touching them any other way restarts the level) and reach the
; flag at the far end to win.   ENTER = play again after winning.
;
; Build:  nasm -f bin main.asm -o game.com
; Run:    DOSBox ->  game.com
; Keys:   LEFT / RIGHT arrows = move, SPACE = jump, ESC = quit
;
; Format: 16-bit DOS .COM program (everything lives in one 64 KB
; segment, CS = DS = ES = SS). The only extra memory is the back
; buffer, placed in the 64 KB block right after our segment.
; ============================================================

        org 100h

; ---------- constants (no magic numbers in the code below) ----------
SCREEN_W        equ 320
SCREEN_H        equ 200
VGA_SEG         equ 0A000h

PLAYER_W        equ 16
PLAYER_H        equ 16
TILE_SIZE       equ 16              ; every tile is 16x16 pixels
LEVEL_W         equ 60              ; tiles across  (60 * 16 = 960 pixels)
LEVEL_H         equ 12              ; tiles down    (12 * 16 = 192 pixels)
WORLD_W         equ LEVEL_W * TILE_SIZE
MAX_CAM         equ WORLD_W - SCREEN_W      ; furthest right the camera can go

; Colors from the default VGA palette
COL_EDGE        equ 0               ; black
COL_SKY         equ 9               ; light blue
COL_GRASS       equ 2               ; green
COL_DIRT        equ 6               ; brown
COL_BRICK       equ 12              ; light red
COL_PLAYER      equ 4               ; red
COL_ENEMY       equ 5               ; magenta
COL_POLE        equ 7               ; light gray
COL_FLAG        equ 10              ; light green
COL_COIN        equ 14              ; yellow
COL_WHITE       equ 15

; Scan codes (set 1) for the keys we use
KEY_ESC         equ 01h
KEY_ENTER       equ 1Ch
KEY_SPACE       equ 39h
KEY_LEFT        equ 4Bh
KEY_RIGHT       equ 4Dh

; ============================================================
start:
        ; Back buffer = the 64 KB block just after our own segment.
        mov     ax, cs
        add     ax, 1000h
        mov     [backbuf_seg], ax

        mov     ax, 0013h           ; BIOS: video mode 13h, 320x200x256
        int     10h

        call    install_keyboard
        call    reset_game          ; player + enemies to their start positions

; ---------------- the game loop: one pass = one frame ----------------
game_loop:
        cmp     byte [game_won], 0
        jne     .level_won

        call    update_player       ; input -> physics (or the death animation)
        call    update_enemies      ; walk, turn around at walls and ledges
        call    check_enemy_hits    ; stomp them, or get hurt
        call    check_coins         ; collect coins
        call    check_goal          ; reached the flag?
        call    update_camera       ; follow the player
        jmp     .render

.level_won:                         ; everything is frozen; ENTER plays again
        cmp     byte [keys + KEY_ENTER], 0
        je      .render
        call    reset_game

.render:
        call    draw_scene          ; draw everything into the back buffer
        call    wait_vsync          ; sync with the monitor (~70 fps)
        call    flip_buffer         ; copy back buffer to the screen

        cmp     byte [keys + KEY_ESC], 0
        je      game_loop

; ---------------- clean exit ----------------
        call    remove_keyboard
        mov     ax, 0003h           ; back to 80x25 text mode
        int     10h
        mov     ax, 4C00h           ; DOS: exit with code 0
        int     21h

; ---------- draw_scene: sky, level, player (back to front) ----------
draw_scene:
        call    clear_buffer        ; paint the whole sky color
        call    draw_level          ; ground, bricks and the flag
        call    draw_coins
        call    draw_enemies
        call    draw_player         ; player on top of the world...
        call    draw_score          ; ...and the HUD on top of everything
        cmp     byte [game_won], 0
        je      .done
        call    draw_win_banner
.done:
        ret

%include "video.asm"
%include "input.asm"
%include "camera.asm"
%include "level.asm"
%include "enemy.asm"
%include "items.asm"
%include "hud.asm"
%include "player.asm"

; ---------- data ----------
backbuf_seg     dw 0
