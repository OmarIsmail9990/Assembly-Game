; ============================================================
; A Mario-style platformer in 16-bit x86 assembly (DOS .COM file)
;
; Build:  nasm -f bin main.asm -o game.com
; Keys:   LEFT / RIGHT = move, SPACE = jump, ENTER = play again, ESC = quit
;
; A .COM program lives in one 64 KB segment (CS = DS = ES = SS).
; The only memory outside it is the back buffer we draw into.
; ============================================================

        org 100h

SCREEN_W    equ 320
SCREEN_H    equ 200
TILE        equ 16              ; tiles, the player and enemies are all 16x16
LEVEL_W     equ 60              ; level size in tiles (three screens wide)
LEVEL_H     equ 12
WORLD_W     equ LEVEL_W * TILE  ; level width in pixels

; colors from the default VGA palette
BLACK       equ 0
GREEN       equ 2
BROWN       equ 6
GRAY        equ 7
SKY         equ 9
LIME        equ 10
YELLOW      equ 14
WHITE       equ 15
; extra colors we load ourselves (see picture_colors in screen.asm)
GRASS_LIGHT equ 200
GRASS_DARK  equ 201
DIRT_LIGHT  equ 202
LEAF        equ 203                     ; floating islands
LEAF_LIGHT  equ 204
LEAF_DARK   equ 205
ROCK        equ 206
ROCK_LIGHT  equ 207
ROCK_DARK   equ 208

; keyboard scan codes
KEY_ESC     equ 01h
KEY_ENTER   equ 1Ch
KEY_SPACE   equ 39h
KEY_LEFT    equ 4Bh
KEY_RIGHT   equ 4Dh

; rect x, y, width, height, color  -- a rectangle at a screen position
%macro rect 5
        mov     ax, %1
        mov     bx, %2
        mov     cx, %3
        mov     dx, %4
        mov     si, %5
        call    fill_rect
%endmacro

; part x, y, width, height, color  -- a rectangle relative to [draw_x], [draw_y]
; (used to draw tiles, the player, enemies and coins piece by piece)
%macro part 5
        mov     ax, [draw_x]
        add     ax, %1
        mov     bx, [draw_y]
        add     bx, %2
        mov     cx, %3
        mov     dx, %4
        mov     si, %5
        call    fill_rect
%endmacro

; ============================================================
start:
        cld
        call    init_screen
        call    keyboard_on

        ; Keep a copy of the starting state, so a restart can copy it back.
        mov     si, state
        mov     di, saved_state
        mov     cx, STATE_SIZE
        rep     movsb

game_loop:
        cmp     byte [won], 0
        jne     .won

        call    update_player
        call    update_enemies
        cmp     word [death_timer], 0   ; no touching anything while dying
        jne     .camera
        call    check_enemies
        call    check_coins
        call    check_goal
.camera:
        call    update_camera
        jmp     .draw

.won:                                   ; everything frozen until ENTER
        cmp     byte [keys + KEY_ENTER], 0
        je      .draw
        call    reset_game

.draw:
        call    update_sound
        call    draw_frame
        cmp     byte [keys + KEY_ESC], 0
        je      game_loop

        call    sound_off
        call    keyboard_off
        mov     ax, 0003h               ; back to text mode
        int     10h
        mov     ax, 4C00h               ; exit to DOS
        int     21h

; reset_game: put the player, enemies, coins and score back to the start
reset_game:
        mov     si, saved_state
        mov     di, state
        mov     cx, STATE_SIZE
        rep     movsb
        ret

; draw_frame: draw everything back to front, then show it
draw_frame:
        call    clear_buffer
        call    draw_clouds
        call    draw_level
        call    draw_coins
        call    draw_enemies
        call    draw_player
        call    draw_score
        cmp     byte [won], 0
        je      .show
        rect    96, 84, 128, 32, BLACK
        mov     ax, 104
        mov     bx, 92
        mov     si, win_text
        mov     di, 2                   ; double size letters
        call    draw_text
.show:
        jmp     show_buffer

; draw_score: the score as five digits in the top-left corner
draw_score:
        mov     ax, [score]
        mov     di, score_text + 4      ; fill in the digits right to left
        mov     bx, 10
.digit:
        xor     dx, dx
        div     bx                      ; AX = score / 10, DX = last digit
        add     dl, '0'
        mov     [di], dl
        dec     di
        cmp     di, score_text
        jae     .digit

        rect    6, 6, 44, 12, BLACK
        mov     ax, 8
        mov     bx, 8
        mov     si, score_text
        mov     di, 1
        jmp     draw_text

%include "screen.asm"
%include "keyboard.asm"
%include "level.asm"
%include "player.asm"
%include "objects.asm"
%include "sound.asm"

; ---------- data ----------
win_text    db "YOU WIN", 0
score_text  db "00000", 0
camera_x    dw 0
draw_x      dw 0
draw_y      dw 0

; ---------- game state: everything reset_game puts back ----------
state:
player_x    dw 40                       ; pixels
player_y    dw 160 << FRAC              ; 1/64 pixels (see player.asm)
player_vy   dw 0                        ; 1/64 pixels per frame
on_ground   db 1
death_timer dw 0                        ; 0 = alive, else frames of dying left
score       dw 0
won         db 0

; enemies: x, y, direction (+1 right, -1 left), alive, picture
enemies:
        dw 176, 160, -1, 1, red_goblin
        dw 304, 112,  1, 1, green_goblin    ; on the brick platform
        dw 450, 160, -1, 1, red_goblin
        dw 600, 160,  1, 1, green_goblin
        dw 720, 160, -1, 1, red_goblin
        dw 780, 160, -1, 1, green_goblin
enemies_end:

; coins: tile column, tile row
coins:
        coin  8, 10
        coin 12,  9
        coin 13,  9
        coin 19,  7
        coin 20,  7
        coin 21,  7
        coin 27,  4
        coin 28,  4
        coin 34,  8
        coin 35,  8
        coin 40,  7
        coin 41,  7
        coin 46,  7
        coin 56,  6
        coin 57,  6
coins_end:
state_end:

STATE_SIZE  equ state_end - state
saved_state:                            ; free memory after the program
