# Tetris for DOS

A classic Tetris game written in 16-bit x86 Assembly, designed to run in DOSBox.

![Tetris Screenshot](screenshot.png)

## Requirements

- **NASM** (Netwide Assembler) - to build the game
- **DOSBox** - to run the game

## Building

### Windows

1. Install NASM from https://www.nasm.us/
2. Add NASM to your system PATH
3. Run the build script:

```batch
build.bat
```

### Manual Build

```batch
nasm -f bin tetris.asm -o TETRIS.COM
```

## Running

1. Install DOSBox from https://www.dosbox.com/
2. Open DOSBox
3. Mount the game directory:

```
mount c: d:\Project1tetris
c:
TETRIS.COM
```

Or run directly from command line (if DOSBox is in PATH):

```batch
build.bat run
```

## Controls

| Key | Action |
|-----|--------|
| ← | Move left |
| → | Move right |
| ↑ | Rotate clockwise |
| ↓ | Soft drop (faster fall) |
| Space | Hard drop (instant drop) |
| P | Pause / Unpause |
| Esc | Quit game |

## Gameplay

- **Objective**: Clear lines by filling horizontal rows with blocks
- **Scoring**:
  - 1 line: 100 points
  - 2 lines: 300 points
  - 3 lines: 500 points
  - 4 lines (Tetris!): 800 points
- **Leveling**: Level increases every 10 lines cleared
- **Speed**: Pieces fall faster as levels increase
- **Game Over**: When a new piece cannot spawn (blocks at top)

## Technical Details

- **Platform**: DOS (16-bit real mode)
- **Display**: VGA Mode 13h (320×200, 256 colors)
- **Output**: .COM executable (tiny model)
- **Board**: 10 columns × 20 rows
- **Input**: BIOS INT 16h (keyboard)
- **Timing**: BIOS tick counter + V-retrace sync

## Piece Colors

| Piece | Shape | Color |
|-------|-------|-------|
| I | ████ | Cyan |
| O | ██ | Yellow |
| T | ██▄ | Purple |
| S | ░██ | Green |
| Z | ██░ | Red |
| L | █▄▄ | Orange |
| J | ▄▄█ | Blue |

## File Structure

```
Project1tetris/
├── tetris.asm          # Main source code
├── build.bat           # Windows build script
├── TETRIS.COM          # Compiled game (after build)
├── README.md           # This file
└── implementation_plan.md  # Design document
```

## License

This is a learning project. Feel free to use, modify, and distribute.

## Troubleshooting

### "NASM not found"
- Download NASM from https://www.nasm.us/pub/nasm/releasebuilds/
- Extract and add the folder containing `nasm.exe` to your PATH

### "DOSBox not found"  
- Download DOSBox from https://www.dosbox.com/download.php
- Install and optionally add to PATH

### Game runs too fast/slow
- In DOSBox, press Ctrl+F11 to slow down or Ctrl+F12 to speed up
- Or set `cycles=auto` in dosbox.conf

### Display issues
- Ensure DOSBox is using default settings
- Try running in fullscreen: Alt+Enter
