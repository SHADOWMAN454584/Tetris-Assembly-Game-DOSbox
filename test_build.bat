@echo off
echo Building Tetris...
nasm -f bin tetris.asm -o TETRIS.COM
if %ERRORLEVEL% neq 0 (
    echo Build FAILED!
    exit /b 1
)
echo Build SUCCESS!
dir TETRIS.COM
