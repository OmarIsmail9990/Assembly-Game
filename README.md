# Assembly Game

A Mario-style 2D platformer written from scratch in **16-bit x86 assembly** for DOS.
Run, jump and scroll through a three-screen-wide tile level: collect coins, stomp
the walking enemies and reach the flag at the far end to win.

No game engine, no libraries, no C — just hand-written NASM that talks straight to
VGA memory and the keyboard interrupt. The whole game is about **860 lines** in a
single 16-bit DOS `.COM` file.

## Screenshots

*Native 320×200 VGA, Mode 13h — captured from DOSBox.*

| Start of the level | Platforming over bricks | Mid-jump |
| :---: | :---: | :---: |
| ![](screenshots/01-start.png) | ![](screenshots/02-platforming.png) | ![](screenshots/03-jump.png) |

| Reaching the goal flag | "YOU WIN" |
| :---: | :---: |
| ![](screenshots/04-goal-flag.png) | ![](screenshots/05-win.png) |

## Gameplay

- **Coins** — +100 points each, the HUD counts up in the top-left corner.
- **Enemies** — stomp them from above for +200. Touch one any other way and the
  player does a death animation and the level restarts.
- **Goal** — touch the flag pole at the far right to win. Press **ENTER** to play again.
- The level is three screens wide (960 px) and the camera follows the player.

## Controls

| Key | Action |
| --- | --- |
| **← / →** | Move left / right |
| **SPACE** | Jump (only when standing on something) |
| **ENTER** | Play again after winning |
| **ESC** | Quit back to DOS |

## Build & Run

You need [NASM](https://www.nasm.us/) to build and [DOSBox](https://www.dosbox.com/)
to run the 16-bit output.

```sh
nasm -f bin main.asm -o game.com
```

Then mount this folder in DOSBox and start the game:

```
mount c .
c:
game.com
```

A pre-built `game.com` is already checked in if you just want to play.

## How it works

Because it is a `.COM` program, everything lives in **one 64 KB segment** where
`CS = DS = ES = SS`. Video RAM is the only thing outside it — plus a hidden
64 KB **back buffer** right after our segment.

- **Double buffering** — the game never draws to the screen directly. It draws
  into the back buffer, waits for the screen refresh, then copies the whole frame
  to video memory in one `rep movsw` (`show_buffer`).
- **Everything is rectangles** — every tile, sprite and letter is a call to
  `fill_rect`, which cuts rectangles to fit the screen. The `part` macro draws a
  rectangle relative to the thing being drawn, e.g. an enemy is three lines:
  `part 0,0,16,16,MAGENTA` plus two eyes.
- **Fixed-point physics** — the player's y position and speed are in 1/64 pixels,
  so gravity can add a fraction of a pixel each frame and jumps feel smooth.
- **Pixel-by-pixel movement** — the player moves one pixel at a time and stops
  as soon as the next pixel would be inside a wall. That one rule handles walls,
  landing and bumping your head.
- **Restart by copying** — all the game state (player, score, enemies, coins) sits
  in one block of memory. At startup it is copied aside; restarting copies it back.
- **Scrolling camera** — keeps the player centered but stops at both ends of the
  level.
- **Interrupt-driven keyboard** — the BIOS only reports one key at a time, which
  can't handle holding → and tapping SPACE. The game hooks `INT 9` and keeps a
  `keys[scancode]` table, so any combination of held keys works.
- **Text-art hero** — the main character is an 11×15 picture written as text
  in `player.asm`, one letter per pixel. Each letter doubles as its palette slot,
  and the game loads the hero's six colors into those slots at startup.
- **BIOS font** — text ("YOU WIN" and the score) is drawn from the 8×8 font built
  into the VGA BIOS, scaled up as needed.

## Project layout

| File | Responsibility |
| --- | --- |
| `main.asm` | Constants, the game loop, restarting, the score/win text, and all game state (including the enemy and coin tables) |
| `screen.asm` | Back buffer, `fill_rect`, text drawing, showing the frame |
| `keyboard.asm` | Custom `INT 9` handler and the `keys[]` table |
| `level.asm` | The tile map, tile queries, drawing the level, the camera |
| `player.asm` | Walking, jumping, gravity and dying |
| `objects.asm` | Enemies, coins and the goal flag |

## Editing the level

The level is stored as **plain text**, one character per 16×16 tile, in
`level.asm`:

```
.   empty air
#   ground block   (solid)
B   brick block    (solid)
T   top of the goal flag pole, with the flag
F   body of the goal flag pole
```

An assembly-time assertion checks the map is exactly 60×12 characters, so a typo
fails the build instead of producing a broken level. Coins (`coin col, row`) and
enemies (`dw x, y, dir, alive`) are listed at the bottom of `main.asm`; add or
remove lines freely, no counts to update.

## Palette

Colors come from the default VGA palette (Mode 13h): sky `9`, grass `2`,
dirt `6`, bricks `12`, player `4`, enemies `5`, flag `10`, coins `14`,
pole `7`, text `15`.
