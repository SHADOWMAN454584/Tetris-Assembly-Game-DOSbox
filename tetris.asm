; =============================================================================
; TETRIS.ASM - Classic Tetris for DOS (DOSBox)
; 16-bit x86 NASM Assembly - Outputs .COM file
; =============================================================================

org 100h

; =============================================================================
; CONSTANTS
; =============================================================================
BOARD_WIDTH     equ 10
BOARD_HEIGHT    equ 20
CELL_WIDTH      equ 12
CELL_HEIGHT     equ 10
BOARD_X         equ 20
BOARD_Y         equ 0
SCREEN_WIDTH    equ 320
SCREEN_HEIGHT   equ 200
VGA_SEGMENT     equ 0A000h

; Timing
INITIAL_DELAY   equ 12          ; Initial ticks between drops (faster start)
MIN_DELAY       equ 1           ; Fastest drop speed
SOFT_DROP_DELAY equ 1           ; Fast drop when holding down

; Key codes
KEY_LEFT        equ 4Bh
KEY_RIGHT       equ 4Dh
KEY_UP          equ 48h
KEY_DOWN        equ 50h
KEY_SPACE       equ 39h
KEY_P           equ 19h
KEY_ESC         equ 01h

; Colors
COL_BLACK       equ 0
COL_CYAN        equ 1
COL_YELLOW      equ 2
COL_PURPLE      equ 3
COL_GREEN       equ 4
COL_RED         equ 5
COL_ORANGE      equ 6
COL_BLUE        equ 7
COL_GRAY        equ 8
COL_WHITE       equ 9
COL_DARKGRAY    equ 10

; =============================================================================
; ENTRY POINT
; =============================================================================
start:
    call init_game
    call game_loop
    call cleanup
    
    ; Exit to DOS
    mov ax, 4C00h
    int 21h

; =============================================================================
; INITIALIZATION
; =============================================================================
init_game:
    ; Set VGA mode 13h (320x200, 256 colors)
    mov ax, 0013h
    int 10h
    
    ; Clear screen once at startup
    push es
    mov ax, VGA_SEGMENT
    mov es, ax
    xor di, di
    mov cx, SCREEN_WIDTH * SCREEN_HEIGHT
    xor al, al
    rep stosb
    pop es
    
    ; Set custom palette
    call set_palette
    
    ; Clear board
    call clear_board
    
    ; Initialize game state
    mov word [score], 0
    mov word [score+2], 0
    mov byte [level], 1
    mov word [lines], 0
    mov byte [game_over], 0
    mov byte [paused], 0
    mov word [drop_delay], INITIAL_DELAY
    
    ; Get initial tick count
    call get_tick_count
    mov [last_tick], ax
    
    ; Initialize random seed with tick count
    mov [rand_seed], ax
    
    ; Generate first next piece
    call random_piece
    mov al, [random_result]
    mov [next_piece], al
    
    ; Spawn first piece
    call spawn_piece
    
    ret

; Set VGA palette
set_palette:
    mov dx, 3C8h
    
    ; Color 0 - Black (background)
    xor al, al
    out dx, al
    inc dx
    xor al, al
    out dx, al
    out dx, al
    out dx, al
    dec dx
    
    ; Color 1 - Cyan (I-piece)
    mov al, 1
    out dx, al
    inc dx
    mov al, 0
    out dx, al
    mov al, 50
    out dx, al
    mov al, 50
    out dx, al
    dec dx
    
    ; Color 2 - Yellow (O-piece)
    mov al, 2
    out dx, al
    inc dx
    mov al, 63
    out dx, al
    mov al, 63
    out dx, al
    mov al, 0
    out dx, al
    dec dx
    
    ; Color 3 - Purple (T-piece)
    mov al, 3
    out dx, al
    inc dx
    mov al, 40
    out dx, al
    mov al, 0
    out dx, al
    mov al, 40
    out dx, al
    dec dx
    
    ; Color 4 - Green (S-piece)
    mov al, 4
    out dx, al
    inc dx
    mov al, 0
    out dx, al
    mov al, 50
    out dx, al
    mov al, 0
    out dx, al
    dec dx
    
    ; Color 5 - Red (Z-piece)
    mov al, 5
    out dx, al
    inc dx
    mov al, 63
    out dx, al
    mov al, 0
    out dx, al
    mov al, 0
    out dx, al
    dec dx
    
    ; Color 6 - Orange (L-piece)
    mov al, 6
    out dx, al
    inc dx
    mov al, 63
    out dx, al
    mov al, 32
    out dx, al
    mov al, 0
    out dx, al
    dec dx
    
    ; Color 7 - Blue (J-piece)
    mov al, 7
    out dx, al
    inc dx
    mov al, 0
    out dx, al
    mov al, 0
    out dx, al
    mov al, 63
    out dx, al
    dec dx
    
    ; Color 8 - Gray (grid)
    mov al, 8
    out dx, al
    inc dx
    mov al, 20
    out dx, al
    mov al, 20
    out dx, al
    mov al, 20
    out dx, al
    dec dx
    
    ; Color 9 - White (text)
    mov al, 9
    out dx, al
    inc dx
    mov al, 63
    out dx, al
    mov al, 63
    out dx, al
    mov al, 63
    out dx, al
    dec dx
    
    ; Color 10 - Dark gray (cell background)
    mov al, 10
    out dx, al
    inc dx
    mov al, 8
    out dx, al
    mov al, 8
    out dx, al
    mov al, 8
    out dx, al
    
    ret

; Clear the game board
clear_board:
    mov di, board
    mov cx, BOARD_WIDTH * BOARD_HEIGHT
    xor al, al
    rep stosb
    ret

; =============================================================================
; MAIN GAME LOOP
; =============================================================================
game_loop:
.loop:
    ; Check for game over
    cmp byte [game_over], 1
    je .exit_loop
    
    ; Handle input
    call handle_input
    
    ; Check if ESC was pressed
    cmp byte [quit_flag], 1
    je .exit_loop
    
    ; Skip update if paused
    cmp byte [paused], 1
    je .do_render
    
    ; Check timing for gravity
    call check_gravity
    
.do_render:
    ; Render frame
    call render_frame
    
    jmp .loop
    
.exit_loop:
    ret

; =============================================================================
; INPUT HANDLING
; =============================================================================
handle_input:
    ; Non-blocking keyboard check
    mov ah, 01h
    int 16h
    jz .no_key
    
    ; Get the key
    mov ah, 00h
    int 16h
    
    ; AH = scan code, AL = ASCII
    
    ; Check ESC
    cmp ah, KEY_ESC
    je .quit
    
    ; Check P (pause)
    cmp ah, KEY_P
    je .toggle_pause
    
    ; If paused, ignore other keys
    cmp byte [paused], 1
    je .no_key
    
    ; Check arrow keys and space
    cmp ah, KEY_LEFT
    je .move_left
    cmp ah, KEY_RIGHT
    je .move_right
    cmp ah, KEY_UP
    je .rotate
    cmp ah, KEY_DOWN
    je .soft_drop
    cmp ah, KEY_SPACE
    je .hard_drop
    
    jmp .no_key
    
.move_left:
    mov byte [move_dir], -1
    call try_move
    jmp .no_key
    
.move_right:
    mov byte [move_dir], 1
    call try_move
    jmp .no_key
    
.rotate:
    call try_rotate
    jmp .no_key
    
.soft_drop:
    call do_soft_drop
    jmp .no_key
    
.hard_drop:
    call do_hard_drop
    jmp .no_key
    
.toggle_pause:
    xor byte [paused], 1
    jmp .no_key
    
.quit:
    mov byte [quit_flag], 1
    
.no_key:
    ret

; =============================================================================
; MOVEMENT & COLLISION
; =============================================================================

; Try to move piece horizontally
; move_dir should be set to -1 or +1
try_move:
    ; Calculate new X position
    mov al, [piece_x]
    add al, [move_dir]
    mov [temp_x], al
    mov al, [piece_y]
    mov [temp_y], al
    mov al, [piece_rot]
    mov [temp_rot], al
    
    ; Check collision at new position
    call check_collision
    cmp al, 0
    jne .cant_move
    
    ; Apply movement
    mov al, [temp_x]
    mov [piece_x], al
    
.cant_move:
    ret

; Try to rotate piece
try_rotate:
    mov al, [piece_x]
    mov [temp_x], al
    mov al, [piece_y]
    mov [temp_y], al
    
    ; Calculate new rotation
    mov al, [piece_rot]
    inc al
    and al, 3               ; rotation = (rotation + 1) % 4
    mov [temp_rot], al
    
    ; Check collision
    call check_collision
    cmp al, 0
    jne .cant_rotate
    
    ; Apply rotation
    mov al, [temp_rot]
    mov [piece_rot], al
    
.cant_rotate:
    ret

; Soft drop - move down faster
do_soft_drop:
    call move_down
    ret

; Hard drop - instant drop
do_hard_drop:
.drop_loop:
    mov al, [piece_x]
    mov [temp_x], al
    mov al, [piece_y]
    inc al
    mov [temp_y], al
    mov al, [piece_rot]
    mov [temp_rot], al
    
    call check_collision
    cmp al, 0
    jne .lock
    
    ; Move down
    inc byte [piece_y]
    jmp .drop_loop
    
.lock:
    call lock_piece
    call check_lines
    call spawn_piece
    ret

; Move piece down one row
move_down:
    mov al, [piece_x]
    mov [temp_x], al
    mov al, [piece_y]
    inc al
    mov [temp_y], al
    mov al, [piece_rot]
    mov [temp_rot], al
    
    call check_collision
    cmp al, 0
    jne .lock
    
    ; Move down
    inc byte [piece_y]
    ret
    
.lock:
    call lock_piece
    call check_lines
    call spawn_piece
    ret

; Check collision at temp_x, temp_y with temp_rot
; Returns AL=0 if no collision, AL=1 if collision
check_collision:
    push bx
    push cx
    push dx
    push si
    push di
    
    ; Get piece data pointer
    call get_piece_data
    mov si, ax
    
    ; Check each cell of 4x4 grid
    xor cx, cx              ; row counter
.row_loop:
    cmp cx, 4
    jge .no_collision
    
    xor dx, dx              ; col counter
.col_loop:
    cmp dx, 4
    jge .next_row
    
    ; Get cell value from piece data
    mov bx, cx
    shl bx, 2               ; bx = row * 4
    add bx, dx              ; bx = row * 4 + col
    mov al, [si + bx]
    cmp al, 0
    je .next_col            ; Empty cell, skip
    
    ; Calculate board position
    mov al, [temp_x]
    add al, dl              ; board_x = temp_x + col
    mov ah, [temp_y]
    add ah, cl              ; board_y = temp_y + row
    
    ; Check bounds
    cmp al, 0
    jl .collision           ; Left boundary
    cmp al, BOARD_WIDTH
    jge .collision          ; Right boundary
    cmp ah, BOARD_HEIGHT
    jge .collision          ; Bottom boundary
    
    ; Negative Y is ok (piece above board)
    cmp ah, 0
    jl .next_col
    
    ; Check board cell
    push cx
    push dx
    movzx bx, ah
    imul bx, BOARD_WIDTH
    movzx cx, al
    add bx, cx
    mov al, [board + bx]
    pop dx
    pop cx
    cmp al, 0
    jne .collision          ; Cell occupied
    
.next_col:
    inc dx
    jmp .col_loop
    
.next_row:
    inc cx
    jmp .row_loop
    
.no_collision:
    xor al, al
    jmp .done
    
.collision:
    mov al, 1
    
.done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    ret

; Get pointer to piece data for current piece type and temp_rot
; Returns pointer in AX
get_piece_data:
    push bx
    push cx
    
    movzx ax, byte [current_piece]
    shl ax, 6               ; piece * 64 (4 rotations * 16 bytes)
    
    movzx bx, byte [temp_rot]
    shl bx, 4               ; rotation * 16
    add ax, bx
    
    add ax, piece_data
    
    pop cx
    pop bx
    ret

; =============================================================================
; PIECE LOCKING & LINE CLEARING
; =============================================================================

; Lock current piece into board
lock_piece:
    push bx
    push cx
    push dx
    push si
    
    ; Get piece data
    mov al, [piece_x]
    mov [temp_x], al
    mov al, [piece_y]
    mov [temp_y], al
    mov al, [piece_rot]
    mov [temp_rot], al
    call get_piece_data
    mov si, ax
    
    ; Get piece color
    movzx dx, byte [current_piece]
    inc dl                  ; Color = piece_type + 1
    
    ; Copy cells to board
    xor cx, cx              ; row
.row_loop:
    cmp cx, 4
    jge .done
    
    push cx
    xor bx, bx              ; col
.col_loop:
    cmp bx, 4
    jge .next_row
    
    ; Get cell value
    push bx
    mov ax, cx
    shl ax, 2
    add ax, bx
    add ax, si
    push si
    mov si, ax
    mov al, [si]
    pop si
    pop bx
    cmp al, 0
    je .next_col
    
    ; Calculate board position
    mov al, [temp_x]
    add al, bl
    mov ah, [temp_y]
    add ah, cl
    
    ; Skip if above board
    cmp ah, 0
    jl .next_col
    
    ; Write to board
    push bx
    push cx
    movzx bx, ah
    imul bx, BOARD_WIDTH
    movzx cx, al
    add bx, cx
    mov [board + bx], dl
    pop cx
    pop bx
    
.next_col:
    inc bx
    jmp .col_loop
    
.next_row:
    pop cx
    inc cx
    jmp .row_loop
    
.done:
    pop si
    pop dx
    pop cx
    pop bx
    ret

; Check and clear completed lines
check_lines:
    push bx
    push cx
    push dx
    push si
    push di
    
    xor dx, dx              ; lines cleared counter
    mov cx, BOARD_HEIGHT - 1    ; Start from bottom row
    
.check_row:
    cmp cx, 0
    jl .done_checking
    
    ; Check if row is complete
    push cx
    mov si, cx
    imul si, BOARD_WIDTH
    add si, board
    
    mov bx, BOARD_WIDTH
.check_cell:
    dec bx
    jl .row_complete
    cmp byte [si + bx], 0
    je .row_not_complete
    jmp .check_cell
    
.row_complete:
    pop cx
    
    ; Clear this row by shifting all rows above down
    call shift_rows_down
    
    inc dx                  ; Increment lines cleared
    ; Don't decrement cx - check same row again (in case multiple lines)
    jmp .check_row
    
.row_not_complete:
    pop cx
    dec cx
    jmp .check_row
    
.done_checking:
    ; Update score based on lines cleared
    cmp dx, 0
    je .no_lines
    
    ; Add to total lines
    add [lines], dx
    
    ; Calculate score: 100, 300, 500, 800 for 1,2,3,4 lines
    push dx
    cmp dl, 1
    je .add_100
    cmp dl, 2
    je .add_300
    cmp dl, 3
    je .add_500
    jmp .add_800
    
.add_100:
    add word [score], 100
    adc word [score+2], 0
    jmp .update_level
    
.add_300:
    add word [score], 300
    adc word [score+2], 0
    jmp .update_level
    
.add_500:
    add word [score], 500
    adc word [score+2], 0
    jmp .update_level
    
.add_800:
    add word [score], 800
    adc word [score+2], 0
    
.update_level:
    pop dx
    
    ; Check for level up (every 10 lines)
    mov ax, [lines]
    mov bl, 10
    div bl                  ; AL = lines / 10
    cmp al, [level]
    jbe .no_level_up
    
    mov [level], al
    
    ; Decrease drop delay
    mov ax, [drop_delay]
    cmp ax, MIN_DELAY
    jbe .no_level_up
    sub ax, 2
    cmp ax, MIN_DELAY
    jge .set_delay
    mov ax, MIN_DELAY
.set_delay:
    mov [drop_delay], ax
    
.no_level_up:
.no_lines:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    ret

; Shift all rows down starting from row CX
shift_rows_down:
    push ax
    push bx
    push cx
    push si
    push di
    
    ; CX = row to remove
    ; Copy each row from (row-1) to (row)
    mov bx, cx
    
.shift_loop:
    cmp bx, 0
    jle .clear_top
    
    ; Source: row bx-1
    mov ax, bx
    dec ax
    imul ax, BOARD_WIDTH
    mov si, ax
    add si, board
    
    ; Dest: row bx
    mov ax, bx
    imul ax, BOARD_WIDTH
    mov di, ax
    add di, board
    
    ; Copy row
    push cx
    mov cx, BOARD_WIDTH
.copy_loop:
    dec cx
    push bx
    mov bx, cx
    mov al, [si + bx]
    mov [di + bx], al
    pop bx
    cmp cx, 0
    jg .copy_loop
    pop cx
    
    dec bx
    jmp .shift_loop
    
.clear_top:
    ; Clear top row
    mov di, board
    mov cx, BOARD_WIDTH
    xor al, al
    rep stosb
    
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret

; =============================================================================
; PIECE SPAWNING
; =============================================================================

; Spawn a new piece at the top
spawn_piece:
    ; Current piece = next piece
    mov al, [next_piece]
    mov [current_piece], al
    
    ; Generate new next piece
    call random_piece
    mov al, [random_result]
    mov [next_piece], al
    
    ; Reset position
    mov byte [piece_x], 3   ; Center horizontally
    mov byte [piece_y], 0
    mov byte [piece_rot], 0
    
    ; Check if spawn position is blocked (game over)
    mov al, [piece_x]
    mov [temp_x], al
    mov al, [piece_y]
    mov [temp_y], al
    mov al, [piece_rot]
    mov [temp_rot], al
    call check_collision
    cmp al, 0
    je .spawn_ok
    
    mov byte [game_over], 1
    
.spawn_ok:
    ; Reset drop timer
    call get_tick_count
    mov [last_tick], ax
    ret

; Generate random piece (0-6)
random_piece:
    push bx
    push cx
    push dx
    
    ; Simple LCG random
    mov ax, [rand_seed]
    mov bx, 25173
    mul bx
    add ax, 13849
    mov [rand_seed], ax
    
    ; Get value 0-6 using modulo 7
    xor dx, dx
    mov bx, 7
    div bx              ; DX = remainder (0-6)
    mov al, dl
    mov [random_result], al
    
    pop dx
    pop cx
    pop bx
    ret

; =============================================================================
; TIMING
; =============================================================================

; Get BIOS tick count (low word)
get_tick_count:
    push es
    push bx
    
    mov ax, 0040h
    mov es, ax
    mov ax, [es:006Ch]
    
    pop bx
    pop es
    ret

; Check if it's time for gravity
check_gravity:
    call get_tick_count
    mov bx, ax
    sub bx, [last_tick]
    
    ; Handle potential wrap-around (use unsigned comparison)
    cmp bx, [drop_delay]
    jb .no_drop
    
    ; Time to drop
    call get_tick_count
    mov [last_tick], ax
    call move_down
    
.no_drop:
    ret

; Wait for vertical retrace to eliminate flicker
wait_vretrace:
    push ax
    push dx
    
    mov dx, 3DAh            ; VGA status register
    
.wait_retrace_start:
    in al, dx
    test al, 08h            ; Wait for retrace to start
    jz .wait_retrace_start
    
    pop dx
    pop ax
    ret

; =============================================================================
; RENDERING
; =============================================================================

render_frame:
    push es
    
    ; Wait for vertical retrace to prevent flicker
    call wait_vretrace
    
    mov ax, VGA_SEGMENT
    mov es, ax
    
    ; Don't clear entire screen - just draw over it
    ; This prevents flicker
    
    ; Draw board background and grid
    call draw_board
    
    ; Draw locked pieces
    call draw_locked_pieces
    
    ; Draw current piece (if not game over)
    cmp byte [game_over], 1
    je .skip_current
    call draw_current_piece
.skip_current:
    
    ; Draw sidebar
    call draw_sidebar
    
    ; Draw pause overlay if paused
    cmp byte [paused], 1
    jne .not_paused
    call draw_pause_text
.not_paused:
    
    ; Draw game over if needed
    cmp byte [game_over], 1
    jne .not_game_over
    call draw_game_over
.not_game_over:
    
    pop es
    ret

; Draw the board background with grid
draw_board:
    push es
    mov ax, VGA_SEGMENT
    mov es, ax
    
    ; Draw each cell background
    mov byte [draw_row], 0
.row_loop:
    cmp byte [draw_row], BOARD_HEIGHT
    jge .done
    
    mov byte [draw_col], 0
.col_loop:
    cmp byte [draw_col], BOARD_WIDTH
    jge .next_row
    
    ; Calculate screen position
    movzx ax, byte [draw_col]
    imul ax, CELL_WIDTH
    add ax, BOARD_X
    mov [cell_x], ax
    
    movzx ax, byte [draw_row]
    imul ax, CELL_HEIGHT
    add ax, BOARD_Y
    mov [cell_y], ax
    
    ; Draw cell background (dark gray)
    mov al, COL_DARKGRAY
    call draw_cell_filled
    
    inc byte [draw_col]
    jmp .col_loop
    
.next_row:
    inc byte [draw_row]
    jmp .row_loop
    
.done:
    pop es
    ret

; Draw locked pieces on the board
draw_locked_pieces:
    push es
    mov ax, VGA_SEGMENT
    mov es, ax
    
    mov byte [draw_row], 0
.row_loop:
    cmp byte [draw_row], BOARD_HEIGHT
    jge .done
    
    mov byte [draw_col], 0
.col_loop:
    cmp byte [draw_col], BOARD_WIDTH
    jge .next_row
    
    ; Get board cell
    movzx bx, byte [draw_row]
    imul bx, BOARD_WIDTH
    movzx ax, byte [draw_col]
    add bx, ax
    mov al, [board + bx]
    
    cmp al, 0
    je .next_col
    
    ; Draw colored cell
    push ax
    movzx ax, byte [draw_col]
    imul ax, CELL_WIDTH
    add ax, BOARD_X
    mov [cell_x], ax
    
    movzx ax, byte [draw_row]
    imul ax, CELL_HEIGHT
    add ax, BOARD_Y
    mov [cell_y], ax
    pop ax
    
    call draw_cell_filled
    
.next_col:
    inc byte [draw_col]
    jmp .col_loop
    
.next_row:
    inc byte [draw_row]
    jmp .row_loop
    
.done:
    pop es
    ret

; Draw the current falling piece
draw_current_piece:
    push es
    mov ax, VGA_SEGMENT
    mov es, ax
    
    ; Get piece data
    mov al, [piece_x]
    mov [temp_x], al
    mov al, [piece_y]
    mov [temp_y], al
    mov al, [piece_rot]
    mov [temp_rot], al
    call get_piece_data
    mov si, ax
    
    ; Get piece color
    mov al, [current_piece]
    inc al
    mov [piece_color], al
    
    ; Draw each cell
    mov byte [draw_row], 0
.row_loop:
    cmp byte [draw_row], 4
    jge .done
    
    mov byte [draw_col], 0
.col_loop:
    cmp byte [draw_col], 4
    jge .next_row
    
    ; Get cell value
    movzx bx, byte [draw_row]
    shl bx, 2
    movzx ax, byte [draw_col]
    add bx, ax
    mov al, [si + bx]
    cmp al, 0
    je .next_col
    
    ; Calculate screen position
    movzx ax, byte [piece_x]
    add al, [draw_col]
    imul ax, CELL_WIDTH
    add ax, BOARD_X
    mov [cell_x], ax
    
    movzx ax, byte [piece_y]
    add al, [draw_row]
    imul ax, CELL_HEIGHT
    add ax, BOARD_Y
    mov [cell_y], ax
    
    ; Skip if above screen
    cmp word [cell_y], 0
    jl .next_col
    
    ; Draw cell
    mov al, [piece_color]
    call draw_cell_filled
    
.next_col:
    inc byte [draw_col]
    jmp .col_loop
    
.next_row:
    inc byte [draw_row]
    jmp .row_loop
    
.done:
    pop es
    ret

; Draw a filled cell at cell_x, cell_y with color AL
; ES should be set to VGA segment
draw_cell_filled:
    push ax
    push bx
    push cx
    push dx
    push di
    
    mov [temp_color], al
    
    ; Draw filled rectangle (with 1px border)
    mov cx, CELL_HEIGHT - 1
    
.row_loop:
    dec cx
    jl .done
    
    ; Calculate row start: (cell_y + row) * 320 + cell_x
    mov ax, [cell_y]
    add ax, cx
    
    ; Bounds check Y
    cmp ax, 0
    jl .row_loop
    cmp ax, SCREEN_HEIGHT
    jge .row_loop
    
    imul ax, SCREEN_WIDTH
    add ax, [cell_x]
    mov di, ax
    
    ; Draw row pixels
    mov dx, CELL_WIDTH - 1
.col_loop:
    dec dx
    jl .row_loop
    
    ; Calculate column
    mov bx, [cell_x]
    add bx, dx
    
    ; Bounds check X
    cmp bx, 0
    jl .col_loop
    cmp bx, SCREEN_WIDTH
    jge .col_loop
    
    ; Draw pixel
    push bx
    mov bx, dx
    mov al, [temp_color]
    mov [es:di + bx], al
    pop bx
    jmp .col_loop
    
.done:
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Draw sidebar with score, level, next piece
draw_sidebar:
    push es
    mov ax, VGA_SEGMENT
    mov es, ax
    
    ; Draw "SCORE" text
    mov word [text_x], 160
    mov word [text_y], 10
    mov si, str_score
    call draw_string
    
    ; Clear score area before drawing
    mov word [text_x], 160
    mov word [text_y], 22
    call clear_number_area
    
    ; Draw score value
    mov word [text_x], 160
    mov word [text_y], 22
    mov ax, [score]
    call draw_number
    
    ; Draw "LEVEL" text
    mov word [text_x], 160
    mov word [text_y], 45
    mov si, str_level
    call draw_string
    
    ; Clear level area before drawing
    mov word [text_x], 160
    mov word [text_y], 57
    call clear_number_area
    
    ; Draw level value
    mov word [text_x], 160
    mov word [text_y], 57
    movzx ax, byte [level]
    call draw_number
    
    ; Draw "LINES" text
    mov word [text_x], 160
    mov word [text_y], 80
    mov si, str_lines
    call draw_string
    
    ; Clear lines area before drawing
    mov word [text_x], 160
    mov word [text_y], 92
    call clear_number_area
    
    ; Draw lines value
    mov word [text_x], 160
    mov word [text_y], 92
    mov ax, [lines]
    call draw_number
    
    ; Draw "NEXT" text
    mov word [text_x], 160
    mov word [text_y], 115
    mov si, str_next
    call draw_string
    
    ; Draw next piece preview
    call draw_next_piece
    
    pop es
    ret

; Draw next piece preview
draw_next_piece:
    push es
    mov ax, VGA_SEGMENT
    mov es, ax
    
    ; Get piece data for next piece
    movzx ax, byte [next_piece]
    shl ax, 6
    add ax, piece_data
    mov si, ax
    
    ; Get piece color
    mov al, [next_piece]
    inc al
    mov [piece_color], al
    
    ; Draw at fixed position
    mov byte [draw_row], 0
.row_loop:
    cmp byte [draw_row], 4
    jge .done
    
    mov byte [draw_col], 0
.col_loop:
    cmp byte [draw_col], 4
    jge .next_row
    
    ; Get cell value
    movzx bx, byte [draw_row]
    shl bx, 2
    movzx ax, byte [draw_col]
    add bx, ax
    mov al, [si + bx]
    cmp al, 0
    je .next_col
    
    ; Calculate screen position
    movzx ax, byte [draw_col]
    imul ax, 8              ; Smaller cells for preview
    add ax, 170
    mov [cell_x], ax
    
    movzx ax, byte [draw_row]
    imul ax, 8
    add ax, 130
    mov [cell_y], ax
    
    ; Draw small cell
    mov al, [piece_color]
    call draw_small_cell
    
.next_col:
    inc byte [draw_col]
    jmp .col_loop
    
.next_row:
    inc byte [draw_row]
    jmp .row_loop
    
.done:
    pop es
    ret

; Draw a small 7x7 cell for preview
draw_small_cell:
    push ax
    push bx
    push cx
    push dx
    push di
    
    mov [temp_color], al
    
    mov cx, 7
.row_loop:
    dec cx
    jl .done
    
    mov ax, [cell_y]
    add ax, cx
    imul ax, SCREEN_WIDTH
    add ax, [cell_x]
    mov di, ax
    
    mov dx, 7
.col_loop:
    dec dx
    jl .row_loop
    
    push bx
    mov bx, dx
    mov al, [temp_color]
    mov [es:di + bx], al
    pop bx
    jmp .col_loop
    
.done:
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Draw string at text_x, text_y
; SI = pointer to null-terminated string
draw_string:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    
.char_loop:
    lodsb
    cmp al, 0
    je .done
    
    call draw_char
    add word [text_x], 8
    jmp .char_loop
    
.done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Draw character AL at text_x, text_y
draw_char:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    
    ; Get character index
    sub al, 32
    jl .done
    cmp al, 95
    jge .done
    
    ; Get font data pointer
    movzx bx, al
    shl bx, 3               ; 8 bytes per char
    add bx, font_data
    
    ; Draw 8x8 character
    mov cx, 8
.row_loop:
    dec cx
    jl .done
    
    ; Get font row
    push si
    mov si, bx
    add si, cx
    mov al, [si]
    pop si
    
    ; Calculate screen position
    push ax
    mov ax, [text_y]
    add ax, cx
    imul ax, SCREEN_WIDTH
    add ax, [text_x]
    mov di, ax
    pop ax
    
    ; Draw pixels
    mov dx, 8
.col_loop:
    dec dx
    jl .row_loop
    
    push bx
    mov bx, dx
    test al, 1
    jz .clear_pixel
    ; Draw white pixel
    mov byte [es:di + bx], COL_WHITE
    jmp .next_pixel
.clear_pixel:
    ; Clear pixel (draw black background)
    mov byte [es:di + bx], 0
.next_pixel:
    pop bx
    shr al, 1
    jmp .col_loop
    
.done:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Clear area for number display (48 pixels wide, 8 pixels tall)
clear_number_area:
    push es
    push ax
    push bx
    push cx
    push dx
    push di
    
    mov ax, VGA_SEGMENT
    mov es, ax
    
    ; Calculate starting position
    mov ax, [text_y]
    mov bx, 320
    mul bx
    add ax, [text_x]
    mov di, ax
    
    ; Clear 8 rows, 48 pixels wide for number display
    mov dx, 8              ; 8 rows
.row_loop:
    mov cx, 48             ; 48 pixels wide
    push di
.col_loop:
    mov byte [es:di], 0    ; Black background
    inc di
    loop .col_loop
    pop di
    add di, 320            ; Next row
    dec dx
    jnz .row_loop
    
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    pop es
    ret

; Draw number AX at text_x, text_y
draw_number:
    push ax
    push bx
    push cx
    push dx
    push di
    
    ; Clear the number buffer with spaces
    mov di, num_buffer
    mov cx, 6
    mov al, ' '
.clear_buffer:
    mov [di], al
    inc di
    loop .clear_buffer
    
    ; Convert to string (right-aligned in 6-char buffer)
    mov di, num_buffer + 5
    mov byte [di], 0        ; Null terminator
    dec di
    
    mov bx, 10
    mov cx, 0
.convert_loop:
    xor dx, dx
    div bx
    add dl, '0'
    mov [di], dl
    dec di
    inc cx
    cmp ax, 0
    jne .convert_loop
    
    ; Fill remaining positions with spaces
    inc di
    mov si, num_buffer
    call draw_string
    
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; Draw "PAUSED" text
draw_pause_text:
    push es
    mov ax, VGA_SEGMENT
    mov es, ax
    
    mov word [text_x], 55
    mov word [text_y], 95
    mov si, str_paused
    call draw_string
    
    pop es
    ret

; Draw "GAME OVER" text
draw_game_over:
    push es
    mov ax, VGA_SEGMENT
    mov es, ax
    
    mov word [text_x], 40
    mov word [text_y], 95
    mov si, str_gameover
    call draw_string
    
    pop es
    ret

; =============================================================================
; CLEANUP
; =============================================================================
cleanup:
    ; Restore text mode
    mov ax, 0003h
    int 10h
    ret

; =============================================================================
; DATA SECTION
; =============================================================================

; Strings
str_score:      db 'SCORE', 0
str_level:      db 'LEVEL', 0
str_lines:      db 'LINES', 0
str_next:       db 'NEXT', 0
str_paused:     db 'PAUSED', 0
str_gameover:   db 'GAME OVER', 0

; Number conversion buffer
num_buffer:     db 0,0,0,0,0,0

; Game state
score:          dw 0, 0         ; 32-bit score
level:          db 1
lines:          dw 0
game_over:      db 0
paused:         db 0
quit_flag:      db 0

; Current piece state
current_piece:  db 0            ; 0-6
next_piece:     db 0
piece_x:        db 0
piece_y:        db 0
piece_rot:      db 0

; Timing
last_tick:      dw 0
drop_delay:     dw INITIAL_DELAY

; Temporary variables
temp_x:         db 0
temp_y:         db 0
temp_rot:       db 0
temp_color:     db 0
move_dir:       db 0
draw_row:       db 0
draw_col:       db 0
cell_x:         dw 0
cell_y:         dw 0
text_x:         dw 0
text_y:         dw 0
piece_color:    db 0

; Random seed
rand_seed:      dw 12345
random_result:  db 0

; Piece data - 7 pieces x 4 rotations x 16 bytes (4x4 grid)
; Piece 0: I (Cyan)
piece_data:
    ; Rotation 0
    db 0,0,0,0
    db 1,1,1,1
    db 0,0,0,0
    db 0,0,0,0
    ; Rotation 1
    db 0,0,1,0
    db 0,0,1,0
    db 0,0,1,0
    db 0,0,1,0
    ; Rotation 2
    db 0,0,0,0
    db 0,0,0,0
    db 1,1,1,1
    db 0,0,0,0
    ; Rotation 3
    db 0,1,0,0
    db 0,1,0,0
    db 0,1,0,0
    db 0,1,0,0

; Piece 1: O (Yellow)
    ; Rotation 0
    db 0,0,0,0
    db 0,1,1,0
    db 0,1,1,0
    db 0,0,0,0
    ; Rotation 1
    db 0,0,0,0
    db 0,1,1,0
    db 0,1,1,0
    db 0,0,0,0
    ; Rotation 2
    db 0,0,0,0
    db 0,1,1,0
    db 0,1,1,0
    db 0,0,0,0
    ; Rotation 3
    db 0,0,0,0
    db 0,1,1,0
    db 0,1,1,0
    db 0,0,0,0

; Piece 2: T (Purple)
    ; Rotation 0
    db 0,0,0,0
    db 1,1,1,0
    db 0,1,0,0
    db 0,0,0,0
    ; Rotation 1
    db 0,1,0,0
    db 1,1,0,0
    db 0,1,0,0
    db 0,0,0,0
    ; Rotation 2
    db 0,1,0,0
    db 1,1,1,0
    db 0,0,0,0
    db 0,0,0,0
    ; Rotation 3
    db 0,1,0,0
    db 0,1,1,0
    db 0,1,0,0
    db 0,0,0,0

; Piece 3: S (Green)
    ; Rotation 0
    db 0,0,0,0
    db 0,1,1,0
    db 1,1,0,0
    db 0,0,0,0
    ; Rotation 1
    db 0,1,0,0
    db 0,1,1,0
    db 0,0,1,0
    db 0,0,0,0
    ; Rotation 2
    db 0,0,0,0
    db 0,1,1,0
    db 1,1,0,0
    db 0,0,0,0
    ; Rotation 3
    db 1,0,0,0
    db 1,1,0,0
    db 0,1,0,0
    db 0,0,0,0

; Piece 4: Z (Red)
    ; Rotation 0
    db 0,0,0,0
    db 1,1,0,0
    db 0,1,1,0
    db 0,0,0,0
    ; Rotation 1
    db 0,0,1,0
    db 0,1,1,0
    db 0,1,0,0
    db 0,0,0,0
    ; Rotation 2
    db 0,0,0,0
    db 1,1,0,0
    db 0,1,1,0
    db 0,0,0,0
    ; Rotation 3
    db 0,1,0,0
    db 1,1,0,0
    db 1,0,0,0
    db 0,0,0,0

; Piece 5: L (Orange)
    ; Rotation 0
    db 0,0,0,0
    db 1,1,1,0
    db 1,0,0,0
    db 0,0,0,0
    ; Rotation 1
    db 1,1,0,0
    db 0,1,0,0
    db 0,1,0,0
    db 0,0,0,0
    ; Rotation 2
    db 0,0,1,0
    db 1,1,1,0
    db 0,0,0,0
    db 0,0,0,0
    ; Rotation 3
    db 0,1,0,0
    db 0,1,0,0
    db 0,1,1,0
    db 0,0,0,0

; Piece 6: J (Blue)
    ; Rotation 0
    db 0,0,0,0
    db 1,1,1,0
    db 0,0,1,0
    db 0,0,0,0
    ; Rotation 1
    db 0,1,0,0
    db 0,1,0,0
    db 1,1,0,0
    db 0,0,0,0
    ; Rotation 2
    db 1,0,0,0
    db 1,1,1,0
    db 0,0,0,0
    db 0,0,0,0
    ; Rotation 3
    db 0,1,1,0
    db 0,1,0,0
    db 0,1,0,0
    db 0,0,0,0

; Simple 8x8 font (ASCII 32-127)
; Each character is 8 bytes, each byte is one row (LSB = leftmost pixel)
font_data:
    ; Space (32)
    db 00h, 00h, 00h, 00h, 00h, 00h, 00h, 00h
    ; ! (33)
    db 18h, 18h, 18h, 18h, 18h, 00h, 18h, 00h
    ; " (34)
    db 6Ch, 6Ch, 6Ch, 00h, 00h, 00h, 00h, 00h
    ; # (35)
    db 6Ch, 6Ch, 0FEh, 6Ch, 0FEh, 6Ch, 6Ch, 00h
    ; $ (36)
    db 18h, 7Eh, 0C0h, 7Ch, 06h, 0FCh, 18h, 00h
    ; % (37)
    db 00h, 0C6h, 0CCh, 18h, 30h, 66h, 0C6h, 00h
    ; & (38)
    db 38h, 6Ch, 38h, 76h, 0DCh, 0CCh, 76h, 00h
    ; ' (39)
    db 18h, 18h, 30h, 00h, 00h, 00h, 00h, 00h
    ; ( (40)
    db 0Ch, 18h, 30h, 30h, 30h, 18h, 0Ch, 00h
    ; ) (41)
    db 30h, 18h, 0Ch, 0Ch, 0Ch, 18h, 30h, 00h
    ; * (42)
    db 00h, 66h, 3Ch, 0FFh, 3Ch, 66h, 00h, 00h
    ; + (43)
    db 00h, 18h, 18h, 7Eh, 18h, 18h, 00h, 00h
    ; , (44)
    db 00h, 00h, 00h, 00h, 00h, 18h, 18h, 30h
    ; - (45)
    db 00h, 00h, 00h, 7Eh, 00h, 00h, 00h, 00h
    ; . (46)
    db 00h, 00h, 00h, 00h, 00h, 18h, 18h, 00h
    ; / (47)
    db 06h, 0Ch, 18h, 30h, 60h, 0C0h, 80h, 00h
    ; 0 (48)
    db 7Ch, 0C6h, 0CEh, 0D6h, 0E6h, 0C6h, 7Ch, 00h
    ; 1 (49)
    db 18h, 38h, 18h, 18h, 18h, 18h, 7Eh, 00h
    ; 2 (50)
    db 7Ch, 0C6h, 06h, 1Ch, 30h, 66h, 0FEh, 00h
    ; 3 (51)
    db 7Ch, 0C6h, 06h, 3Ch, 06h, 0C6h, 7Ch, 00h
    ; 4 (52)
    db 1Ch, 3Ch, 6Ch, 0CCh, 0FEh, 0Ch, 1Eh, 00h
    ; 5 (53)
    db 0FEh, 0C0h, 0C0h, 0FCh, 06h, 0C6h, 7Ch, 00h
    ; 6 (54)
    db 38h, 60h, 0C0h, 0FCh, 0C6h, 0C6h, 7Ch, 00h
    ; 7 (55)
    db 0FEh, 0C6h, 0Ch, 18h, 30h, 30h, 30h, 00h
    ; 8 (56)
    db 7Ch, 0C6h, 0C6h, 7Ch, 0C6h, 0C6h, 7Ch, 00h
    ; 9 (57)
    db 7Ch, 0C6h, 0C6h, 7Eh, 06h, 0Ch, 78h, 00h
    ; : (58)
    db 00h, 18h, 18h, 00h, 00h, 18h, 18h, 00h
    ; ; (59)
    db 00h, 18h, 18h, 00h, 00h, 18h, 18h, 30h
    ; < (60)
    db 06h, 0Ch, 18h, 30h, 18h, 0Ch, 06h, 00h
    ; = (61)
    db 00h, 00h, 7Eh, 00h, 00h, 7Eh, 00h, 00h
    ; > (62)
    db 60h, 30h, 18h, 0Ch, 18h, 30h, 60h, 00h
    ; ? (63)
    db 7Ch, 0C6h, 0Ch, 18h, 18h, 00h, 18h, 00h
    ; @ (64)
    db 7Ch, 0C6h, 0DEh, 0DEh, 0DEh, 0C0h, 78h, 00h
    ; A (65)
    db 38h, 6Ch, 0C6h, 0C6h, 0FEh, 0C6h, 0C6h, 00h
    ; B (66)
    db 0FCh, 66h, 66h, 7Ch, 66h, 66h, 0FCh, 00h
    ; C (67)
    db 3Ch, 66h, 0C0h, 0C0h, 0C0h, 66h, 3Ch, 00h
    ; D (68)
    db 0F8h, 6Ch, 66h, 66h, 66h, 6Ch, 0F8h, 00h
    ; E (69)
    db 0FEh, 62h, 68h, 78h, 68h, 62h, 0FEh, 00h
    ; F (70)
    db 0FEh, 62h, 68h, 78h, 68h, 60h, 0F0h, 00h
    ; G (71)
    db 3Ch, 66h, 0C0h, 0C0h, 0CEh, 66h, 3Ah, 00h
    ; H (72)
    db 0C6h, 0C6h, 0C6h, 0FEh, 0C6h, 0C6h, 0C6h, 00h
    ; I (73)
    db 3Ch, 18h, 18h, 18h, 18h, 18h, 3Ch, 00h
    ; J (74)
    db 1Eh, 0Ch, 0Ch, 0Ch, 0CCh, 0CCh, 78h, 00h
    ; K (75)
    db 0E6h, 66h, 6Ch, 78h, 6Ch, 66h, 0E6h, 00h
    ; L (76)
    db 0F0h, 60h, 60h, 60h, 62h, 66h, 0FEh, 00h
    ; M (77)
    db 0C6h, 0EEh, 0FEh, 0FEh, 0D6h, 0C6h, 0C6h, 00h
    ; N (78)
    db 0C6h, 0E6h, 0F6h, 0DEh, 0CEh, 0C6h, 0C6h, 00h
    ; O (79)
    db 7Ch, 0C6h, 0C6h, 0C6h, 0C6h, 0C6h, 7Ch, 00h
    ; P (80)
    db 0FCh, 66h, 66h, 7Ch, 60h, 60h, 0F0h, 00h
    ; Q (81)
    db 7Ch, 0C6h, 0C6h, 0C6h, 0C6h, 0CEh, 7Ch, 0Eh
    ; R (82)
    db 0FCh, 66h, 66h, 7Ch, 6Ch, 66h, 0E6h, 00h
    ; S (83)
    db 7Ch, 0C6h, 0E0h, 7Ch, 0Eh, 0C6h, 7Ch, 00h
    ; T (84)
    db 7Eh, 7Eh, 5Ah, 18h, 18h, 18h, 3Ch, 00h
    ; U (85)
    db 0C6h, 0C6h, 0C6h, 0C6h, 0C6h, 0C6h, 7Ch, 00h
    ; V (86)
    db 0C6h, 0C6h, 0C6h, 0C6h, 0C6h, 6Ch, 38h, 00h
    ; W (87)
    db 0C6h, 0C6h, 0C6h, 0D6h, 0FEh, 0EEh, 0C6h, 00h
    ; X (88)
    db 0C6h, 0C6h, 6Ch, 38h, 6Ch, 0C6h, 0C6h, 00h
    ; Y (89)
    db 66h, 66h, 66h, 3Ch, 18h, 18h, 3Ch, 00h
    ; Z (90)
    db 0FEh, 0C6h, 8Ch, 18h, 32h, 66h, 0FEh, 00h
    ; [ (91)
    db 3Ch, 30h, 30h, 30h, 30h, 30h, 3Ch, 00h
    ; \ (92)
    db 0C0h, 60h, 30h, 18h, 0Ch, 06h, 02h, 00h
    ; ] (93)
    db 3Ch, 0Ch, 0Ch, 0Ch, 0Ch, 0Ch, 3Ch, 00h
    ; ^ (94)
    db 10h, 38h, 6Ch, 0C6h, 00h, 00h, 00h, 00h
    ; _ (95)
    db 00h, 00h, 00h, 00h, 00h, 00h, 00h, 0FFh
    ; ` (96)
    db 30h, 18h, 0Ch, 00h, 00h, 00h, 00h, 00h
    ; a (97)
    db 00h, 00h, 78h, 0Ch, 7Ch, 0CCh, 76h, 00h
    ; b (98)
    db 0E0h, 60h, 7Ch, 66h, 66h, 66h, 0DCh, 00h
    ; c (99)
    db 00h, 00h, 7Ch, 0C6h, 0C0h, 0C6h, 7Ch, 00h
    ; d (100)
    db 1Ch, 0Ch, 7Ch, 0CCh, 0CCh, 0CCh, 76h, 00h
    ; e (101)
    db 00h, 00h, 7Ch, 0C6h, 0FEh, 0C0h, 7Ch, 00h
    ; f (102)
    db 38h, 6Ch, 64h, 0F0h, 60h, 60h, 0F0h, 00h
    ; g (103)
    db 00h, 00h, 76h, 0CCh, 0CCh, 7Ch, 0Ch, 0F8h
    ; h (104)
    db 0E0h, 60h, 6Ch, 76h, 66h, 66h, 0E6h, 00h
    ; i (105)
    db 18h, 00h, 38h, 18h, 18h, 18h, 3Ch, 00h
    ; j (106)
    db 06h, 00h, 0Eh, 06h, 06h, 66h, 66h, 3Ch
    ; k (107)
    db 0E0h, 60h, 66h, 6Ch, 78h, 6Ch, 0E6h, 00h
    ; l (108)
    db 38h, 18h, 18h, 18h, 18h, 18h, 3Ch, 00h
    ; m (109)
    db 00h, 00h, 0ECh, 0FEh, 0D6h, 0D6h, 0D6h, 00h
    ; n (110)
    db 00h, 00h, 0DCh, 66h, 66h, 66h, 66h, 00h
    ; o (111)
    db 00h, 00h, 7Ch, 0C6h, 0C6h, 0C6h, 7Ch, 00h
    ; p (112)
    db 00h, 00h, 0DCh, 66h, 66h, 7Ch, 60h, 0F0h
    ; q (113)
    db 00h, 00h, 76h, 0CCh, 0CCh, 7Ch, 0Ch, 1Eh
    ; r (114)
    db 00h, 00h, 0DCh, 76h, 60h, 60h, 0F0h, 00h
    ; s (115)
    db 00h, 00h, 7Eh, 0C0h, 7Ch, 06h, 0FCh, 00h
    ; t (116)
    db 30h, 30h, 0FCh, 30h, 30h, 36h, 1Ch, 00h
    ; u (117)
    db 00h, 00h, 0CCh, 0CCh, 0CCh, 0CCh, 76h, 00h
    ; v (118)
    db 00h, 00h, 0C6h, 0C6h, 0C6h, 6Ch, 38h, 00h
    ; w (119)
    db 00h, 00h, 0C6h, 0D6h, 0D6h, 0FEh, 6Ch, 00h
    ; x (120)
    db 00h, 00h, 0C6h, 6Ch, 38h, 6Ch, 0C6h, 00h
    ; y (121)
    db 00h, 00h, 0C6h, 0C6h, 0C6h, 7Eh, 06h, 0FCh
    ; z (122)
    db 00h, 00h, 0FEh, 0CCh, 18h, 32h, 0FEh, 00h
    ; { (123)
    db 0Eh, 18h, 18h, 70h, 18h, 18h, 0Eh, 00h
    ; | (124)
    db 18h, 18h, 18h, 18h, 18h, 18h, 18h, 00h
    ; } (125)
    db 70h, 18h, 18h, 0Eh, 18h, 18h, 70h, 00h
    ; ~ (126)
    db 76h, 0DCh, 00h, 00h, 00h, 00h, 00h, 00h

; Game board (10x20 = 200 bytes)
board:
    times 200 db 0
