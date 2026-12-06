# Assembly Game

A Mario-style 2D platformer written from scratch in **16-bit x86 assembly** for DOS.
Run, jump and scroll through a three-screen-wide tile level: collect coins, stomp
the walking enemies and reach the flag at the far end to win.

No game engine, no libraries, no C — just hand-written NASM that talks straight to
VGA memory and the keyboard interrupt. The whole game is about **1,200 lines** in a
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

- **Double buffering** — the game never draws to the screen directly. It renders
  into the back buffer, waits for the VGA vertical retrace (`wait_vsync`), then
  copies the whole frame to video memory in one `rep movsw`.
- **Clipped rectangles** — every sprite, tile and HUD glyph is a call to
  `fill_rect`, which clips on all four screen edges so tiles can scroll in/out
  and objects can fall off the bottom safely.
- **Fixed-point physics** — the player's vertical position and velocity use
  6 fractional bits (`pixels * 64`) so gravity and jumps feel smooth rather than
  snapping to whole pixels.
- **Per-axis collision** — horizontal and vertical movement are resolved
  separately, which is what lets the player slide along walls and land cleanly on
  platforms. The 16×16 box is one tile wide, so testing its four corners is enough.
- **Scrolling camera** — keeps the player centered but clamps at both ends of the
  level so nothing outside the map is ever shown.
- **Interrupt-driven keyboard** — the BIOS only reports one key at a time, which
  can't handle holding → and tapping SPACE. The game hooks `INT 9` and keeps a
  `keys[scancode]` table, so any combination of held keys works.
- **Bitmap font** — every glyph is a tiny 3×5 pixel grid, scaled on the fly, used
  for both the small score readout and the big "YOU WIN" banner.

## Project layout

| File | Responsibility |
| --- | --- |
| `main.asm` | Entry point, constants, and the main game loop (includes the rest) |
| `video.asm` | Back buffer, `fill_rect`, vsync wait, buffer flip |
| `input.asm` | Custom `INT 9` handler and the `keys[]` table |
| `camera.asm` | Scrolling camera that follows the player |
| `level.asm` | The tile map, tile drawing and tile collision queries |
| `player.asm` | Input, gravity, jumping and fixed-point tile collision |
| `enemy.asm` | Walking enemies, stomp/hurt detection and their rendering |
| `items.asm` | Coins, scoring and the goal flag |
| `hud.asm` | Bitmap font, score display and the win banner |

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
enemies (`dw x, y, dir, alive`) have their own readable tables in `items.asm` and
`enemy.asm`.

## Palette

Colors come from the default VGA palette (Mode 13h): sky `9`, grass `2`,
dirt `6`, bricks `12`, player `4`, enemies `5`, flag `10`, coins `14`,
pole `7`, text `15`.
