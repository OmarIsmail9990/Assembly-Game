; ============================================================
; sound.asm -- short tunes on the PC speaker
;
; A sound is a list of notes: pitch (Hz) and length (frames, about 70
; per second), ending with 0. update_sound runs once per frame and
; moves on to the next note, so the game never waits for a sound.
; ============================================================

; note pitch, frames
%macro note 2
        dw 1193182 / %1                 ; the speaker timer counts at 1193182 Hz
        dw %2
%endmacro

coin_sound:                             ; quick "bling"
        note  988, 2
        note 1319, 6
        dw 0

win_sound:                              ; happy rising notes
        note  523, 4
        note  659, 4
        note  784, 4
        note 1047, 16
        dw 0

lose_sound:                             ; sad falling notes
        note  392, 6
        note  311, 6
        note  262, 6
        note  131, 18
        dw 0

; play_sound: start the sound at SI
play_sound:
        mov     [sound_ptr], si
        mov     word [sound_timer], 1   ; next frame plays the first note
        ret

; update_sound: once per frame, play the next note when it's time
update_sound:
        cmp     word [sound_ptr], 0     ; nothing playing?
        je      .done
        dec     word [sound_timer]
        jnz     .done                   ; current note not finished yet
        mov     si, [sound_ptr]
        lodsw                           ; AX = next note's pitch
        test    ax, ax
        jz      .stop                   ; 0 = end of the sound
        push    ax
        mov     al, 0B6h                ; timer 2: send it a new value
        out     43h, al
        pop     ax
        out     42h, al                 ; low byte, then high byte
        mov     al, ah
        out     42h, al
        in      al, 61h
        or      al, 3                   ; connect the speaker to timer 2
        out     61h, al
        lodsw
        mov     [sound_timer], ax       ; how long this note lasts
        mov     [sound_ptr], si
.done:
        ret
.stop:
        mov     word [sound_ptr], 0

; sound_off: silence the speaker
sound_off:
        in      al, 61h
        and     al, 0FCh
        out     61h, al
        ret

; ---------- data ----------
sound_ptr   dw 0                        ; next note, 0 = silent
sound_timer dw 0                        ; frames left of the current note
