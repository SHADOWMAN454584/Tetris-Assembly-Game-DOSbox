# Tetris in x86 Assembly for DOSBox

A classic Tetris game written in 16-bit x86 NASM assembly, targeting DOS (runs in DOSBox).

## Architecture Overview

```mermaid
graph TD
    A[main.asm - Entry Point] --> B[Game Init]
    B --> C[VGA Mode 13h - 320x200x256]
    C --> D[Main Game Loop]
    D --> E[Handle Input - INT 16h]
    D --> F[Update Game State]
    D --> G[Render Frame]
    G --> H[Draw Board]
    G --> I[Draw Current Piece]
    G --> J[Draw Score / Next Piece]
    F --> K[Collision Detection]
    F --> L[Line Clearing]
    F --> M[Piece Spawning / Gravity]
    D -->|Loop| D
    D --> N[Game Over → Text Mode → Exit]
```

## Technical Details

### Platform & Tooling

| Item | Choice | Rationale |
|------|--------|-----------|
| **Assembler** | NASM | Free, widely available, clean syntax |
| **Output format** | `.COM` file (tiny model) | Simplest DOS executable — single segment, `org 100h` |
| **Graphics** | VGA Mode 13h (320×200, 256 colors) | Linear framebuffer at `0xA000`, 1 byte/pixel |
| **Input** | BIOS `INT 16h` (non-blocking check) | Simple, no TSR needed |
| **Timing** | BIOS tick counter at `0040:006C` + v-retrace sync | Smooth, consistent drop speed |
| **Emulator** | DOSBox | Standard DOS emulator |

### Game Board

- **Grid**: 10 columns × 20 rows
- **Cell size**: 12×10 pixels (board = 120×200 pixels, fits nicely on 320×200 screen)
- **Board position**: Centered-left, with right panel for score & next piece
- **Data**: A flat byte array `board[200]` — 0 = empty, 1–7 = color index of locked piece

### Tetromino Representation

Each of the 7 tetrominoes (I, O, T, S, Z, L, J) stored as 4×4 bitmasks. Four rotation states each, stored as 16-bit words (or 4×4 byte arrays for simplicity).

```
Piece data: 7 pieces × 4 rotations × 4 rows × 4 cols
Stored as a lookup table in the data section
```

### Color Palette

Using VGA DAC to set custom colors for the 7 piece types + background + grid lines:

| Index | Color | Use |
|-------|-------|-----|
| 0 | Black | Background |
| 1 | Cyan | I-piece |
| 2 | Yellow | O-piece |
| 3 | Purple | T-piece |
| 4 | Green | S-piece |
| 5 | Red | Z-piece |
| 6 | Orange | L-piece |
| 7 | Blue | J-piece |
| 8 | Dark gray | Grid lines |
| 9 | White | Text / UI |

### Key Controls

| Key | Action |
|-----|--------|
| ← / → | Move left / right |
| ↑ | Rotate clockwise |
| ↓ | Soft drop (faster fall) |
| Space | Hard drop (instant) |
| P | Pause |
| Esc | Quit |

### Core Game Logic

1. **Spawn piece** at top-center of board
2. **Gravity timer**: piece drops one row every N ticks (N decreases with level)
3. **Input**: move/rotate only if collision check passes
4. **Lock**: when piece can't move down, lock cells into board array
5. **Line clear**: scan all 20 rows; if a row is full, remove it, shift rows above down, increment score
6. **Game over**: if a new piece overlaps occupied cells on spawn
7. **Scoring**: 100 × lines cleared (with bonus for multi-line clears: 100/300/500/800)
8. **Levels**: every 10 lines cleared, increase level → faster gravity

### Rendering Pipeline

1. Clear the back buffer (or directly write to `0xA000`)
2. Draw the board grid + locked pieces
3. Draw the current falling piece
4. Draw the sidebar (score, level, next piece preview)
5. Wait for vertical retrace to avoid tearing

> [!NOTE]
> For simplicity, we'll render directly to VGA memory (`0xA000`) and use v-retrace sync to minimize flicker. A full double-buffer requires 64 KB of RAM which is doable but adds complexity.

## Proposed Changes

### Game Source

#### [NEW] [tetris.asm](file:///d:/projecttetris/tetris.asm)
The complete game in a single assembly file, organized into clear sections:
- **Header**: `org 100h`, constants, entry point
- **Data section**: piece definitions, color table, board array, game state variables
- **Init**: set video mode, load palette, init game state
- **Main loop**: input → update → render → timing
- **Input handler**: non-blocking keyboard check via `INT 16h`
- **Game logic**: movement, rotation, collision, locking, line clearing, scoring
- **Rendering**: draw board, pieces, UI text, score display
- **Cleanup**: restore text mode, exit to DOS

#### [NEW] [build.bat](file:///d:/projecttetris/build.bat)
Batch script to assemble with NASM and optionally launch in DOSBox:
```batch
nasm -f bin tetris.asm -o TETRIS.COM
```

#### [NEW] [README.md](file:///d:/projecttetris/README.md)
Instructions on building and running the game.

## User Review Required

> [!IMPORTANT]
> **NASM must be installed** on your system to assemble the code. If you don't have it, I can provide instructions to install it.

> [!IMPORTANT]
> **DOSBox must be installed** to run the resulting `.COM` file. Please confirm you have DOSBox available.

## Open Questions

1. **Do you have NASM and DOSBox installed?** If not, I can guide you through installation.
2. **Any feature preferences?** For example:
   - Ghost piece (shadow showing where piece will land)?
   - Hold piece feature?
   - Wall kicks for rotation?
   - Sound effects (PC speaker beeps)?
3. **Color theme preference?** Classic Tetris colors, or a custom palette?

## Verification Plan

### Automated Tests
- Assemble with NASM (should produce a valid `.COM` file with no errors)
- File size check (`.COM` should be well under 64 KB)

### Manual Verification
- Launch `TETRIS.COM` in DOSBox
- Verify all 7 piece types spawn and render correctly
- Test all controls (move, rotate, drop, pause, quit)
- Verify line clearing and score incrementing
- Test game over condition
- Verify clean exit back to DOS text mode
