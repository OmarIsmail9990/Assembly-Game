; ============================================================
; camera.asm -- the scrolling camera
;
; The world is 960 pixels wide but the screen only shows 320.
; camera_x is the world x that sits at the LEFT edge of the screen.
;
;     screen_x = world_x - camera_x
;
; The camera keeps the player centered, but stops at both ends of
; the level so we never show anything outside the map.
; ============================================================

; update_camera: aim the camera at the player. Registers preserved except AX.
update_camera:
        mov     ax, [player_x]
        sub     ax, (SCREEN_W - PLAYER_W) / 2   ; put the player mid-screen
        jge     .left_ok
        xor     ax, ax                          ; don't scroll past the left end
.left_ok:
        cmp     ax, MAX_CAM
        jle     .right_ok
        mov     ax, MAX_CAM                     ; ...or the right end
.right_ok:
        mov     [camera_x], ax
        ret

; ---------- data ----------
camera_x        dw 0
