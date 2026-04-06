@echo off
REM Build script for Tetris DOS game
REM Requires NASM assembler

echo ========================================
echo    Tetris for DOS - Build Script
echo ========================================
echo.

REM Check if NASM is available
where nasm >nul 2>nul
if %ERRORLEVEL% neq 0 (
    echo ERROR: NASM assembler not found in PATH!
    echo.
    echo Please install NASM from: https://www.nasm.us/
    echo Or add NASM to your system PATH.
    pause
    exit /b 1
)

REM Assemble the game
echo Assembling tetris.asm...
nasm -f bin tetris.asm -o TETRIS.COM

if %ERRORLEVEL% neq 0 (
    echo.
    echo ERROR: Assembly failed!
    pause
    exit /b 1
)

echo.
echo SUCCESS: TETRIS.COM created!
echo.

REM Show file size
for %%A in (TETRIS.COM) do echo File size: %%~zA bytes

echo.
echo ========================================
echo    To run the game:
echo    1. Open DOSBox
echo    2. Mount this directory:
echo       mount c: %~dp0
echo    3. Run the game:
echo       c:
echo       TETRIS.COM
echo ========================================
echo.

REM Optional: Launch DOSBox if requested
if "%1"=="run" (
    echo Launching DOSBox...
    where dosbox >nul 2>nul
    if %ERRORLEVEL% equ 0 (
        start dosbox -c "mount c: %~dp0" -c "c:" -c "TETRIS.COM"
    ) else (
        echo DOSBox not found in PATH. Please launch manually.
    )
)

pause
