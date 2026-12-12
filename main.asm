; Sudoku solver: NASM, x86-64 Linux, no libc
; Build: make
; Run:   ./main puzzles/easy.txt   (read the puzzle from a file)
;        ./main                    (type the puzzle in the terminal)
; Exit code: 0 = solved, 1 = bad input, 2 = no solution

SYS_READ    equ     0
SYS_WRITE   equ     1
SYS_OPEN    equ     2
SYS_CLOSE   equ     3
SYS_EXIT    equ     60

STDIN       equ     0
STDOUT      equ     1

GRID_SIZE   equ     81
INBUF_SIZE  equ     4096

section .data
prompt:         db "Enter 81 digits (0 = empty cell), any separators allowed:", 10
prompt_len:     equ $ - prompt
msg_puzzle:     db "Puzzle:", 10
msg_puzzle_len: equ $ - msg_puzzle
msg_solution:   db "Solution:", 10
msg_solution_len: equ $ - msg_solution
msg_calls:      db "Recursive calls: "
msg_calls_len:  equ $ - msg_calls
msg_nl:         db 10
err_open:       db "Error: cannot open the file", 10
err_open_len:   equ $ - err_open
err_count:      db "Error: expected exactly 81 digits", 10
err_count_len:  equ $ - err_count
err_rules:      db "Error: the puzzle breaks sudoku rules (duplicate digit)", 10
err_rules_len:  equ $ - err_rules
err_nosol:      db "No solution", 10
err_nosol_len:  equ $ - err_nosol

section .bss
inbuf:      resb    INBUF_SIZE
grid:       resb    GRID_SIZE
numbuf:     resb    24
outbuf:     resb    162

section .text
    global _start

    _start:
    ; argc and argv[1] from the stack
    mov r14, [rsp]
    mov r15, [rsp+16]

    ; stack frame with one local variable: the call counter
    push rbp
    mov rbp, rsp
    sub rsp, 8
    xor rax, rax
    mov [rbp-8], rax
    mov r12, rbp
    sub r12, 8

    ; file or terminal?
    cmp r14, 2
    jl .from_terminal

    ; file mode
    mov rax, SYS_OPEN
    mov rdi, r15
    mov rsi, 0
    mov rdx, 0
    syscall
    cmp rax, 0
    jl .error_open
    mov rbx, rax

    mov rax, SYS_READ
    mov rdi, rbx
    mov rsi, inbuf
    mov rdx, INBUF_SIZE
    syscall
    mov r13, rax

    mov rax, SYS_CLOSE
    mov rdi, rbx
    syscall
    jmp .have_input

.from_terminal:
    ; terminal mode
    mov rsi, prompt
    mov rdx, prompt_len
    call print_str

    mov rax, SYS_READ
    mov rdi, STDIN
    mov rsi, inbuf
    mov rdx, INBUF_SIZE
    syscall
    mov r13, rax

.have_input:
    ; parse and check the input
    cmp r13, 0
    jle .error_count
    mov rdi, r13
    call parse
    cmp rax, GRID_SIZE
    jne .error_count

    call validate_grid
    cmp rax, 1
    jne .error_rules

    ; print the puzzle
    mov rsi, msg_puzzle
    mov rdx, msg_puzzle_len
    call print_str
    call print_grid

    ; solve, starting from cell 0
    mov rdi, 0
    call solve
    cmp rax, 1
    jne .error_nosol

    ; print the solution and the counter
    mov rsi, msg_solution
    mov rdx, msg_solution_len
    call print_str
    call print_grid

    mov rsi, msg_calls
    mov rdx, msg_calls_len
    call print_str
    mov rdi, [r12]
    call print_num
    mov rsi, msg_nl
    mov rdx, 1
    call print_str

    mov rdi, 0
    jmp .exit

.error_open:
    mov rsi, err_open
    mov rdx, err_open_len
    call print_str
    mov rdi, 1
    jmp .exit

.error_count:
    mov rsi, err_count
    mov rdx, err_count_len
    call print_str
    mov rdi, 1
    jmp .exit

.error_rules:
    mov rsi, err_rules
    mov rdx, err_rules_len
    call print_str
    mov rdi, 1
    jmp .exit

.error_nosol:
    mov rsi, err_nosol
    mov rdx, err_nosol_len
    call print_str
    mov rdi, 2
    jmp .exit

.exit:
    mov rsp, rbp
    pop rbp
    mov rax, SYS_EXIT
    syscall


; print_str: rsi = text, rdx = length
print_str:
    mov rax, SYS_WRITE
    mov rdi, STDOUT
    syscall
    ret

; print_num: rdi = number, printed in decimal
print_num:
    mov rax, rdi
    mov r8, 10
    mov rsi, numbuf + 24
    xor rcx, rcx
.next_digit:
    xor rdx, rdx
    div r8
    add rdx, '0'
    dec rsi
    mov [rsi], dl
    inc rcx
    cmp rax, 0
    jne .next_digit
    mov rdx, rcx
    call print_str
    ret

; print_grid: print grid as 9 lines of 9 digits
print_grid:
    mov rsi, grid
    mov rdi, outbuf
    mov rcx, 9
.line:
    mov r8, 9
.cell:
    mov al, [rsi]
    add al, '0'
    mov [rdi], al
    mov al, ' '
    mov [rdi+1], al
    inc rsi
    add rdi, 2
    dec r8
    cmp r8, 0
    jne .cell
    mov al, 10
    mov [rdi-1], al
    loop .line
    mov rsi, outbuf
    mov rdx, 162
    call print_str
    ret

; parse: rdi = bytes in inbuf, rax = how many digits found
; every byte that is not 0..9 is a separator
parse:
    mov rsi, inbuf
    mov rcx, rdi
    xor r8, r8
.next_byte:
    mov al, [rsi]
    cmp al, '0'
    jb .skip
    cmp al, '9'
    ja .skip
    cmp r8, GRID_SIZE
    jae .only_count
    sub al, '0'
    mov [grid + r8], al
.only_count:
    inc r8
.skip:
    inc rsi
    loop .next_byte
    mov rax, r8
    ret

; can_place: rdi = cell (0..80), rsi = digit; rax = 1 if it fits, 0 if not
can_place:
    mov rax, rdi
    xor rdx, rdx
    mov rcx, 9
    div rcx
    mov r8, rax
    mov r9, rdx

    ; row check
    mov rax, r8
    mov r10, 9
    imul rax, r10
    mov rcx, 9
.check_row:
    mov dl, [grid + rax]
    cmp dl, sil
    je .no
    inc rax
    loop .check_row

    ; column check
    mov rax, r9
    mov rcx, 9
.check_col:
    mov dl, [grid + rax]
    cmp dl, sil
    je .no
    add rax, 9
    loop .check_col

    ; 3x3 block check: first cell = (row/3)*27 + (col/3)*3
    mov rax, r8
    xor rdx, rdx
    mov rcx, 3
    div rcx
    mov r10, 27
    imul rax, r10
    mov r11, rax

    mov rax, r9
    xor rdx, rdx
    mov rcx, 3
    div rcx
    mov r10, 3
    imul rax, r10
    add r11, rax

    mov r8, 3
.block_line:
    mov rax, r11
    mov rcx, 3
.block_cell:
    mov dl, [grid + rax]
    cmp dl, sil
    je .no
    inc rax
    loop .block_cell
    add r11, 9
    dec r8
    cmp r8, 0
    jne .block_line

    mov rax, 1
    ret
.no:
    xor rax, rax
    ret

; validate_grid: rax = 1 if the given digits break no rule
validate_grid:
    push rbx
    push r13
    xor rbx, rbx
.next_cell:
    cmp rbx, GRID_SIZE
    je .all_ok
    xor r13, r13
    mov r13b, [grid + rbx]
    cmp r13, 0
    je .step
    mov al, 0
    mov [grid + rbx], al
    mov rdi, rbx
    mov rsi, r13
    call can_place
    mov [grid + rbx], r13b
    cmp rax, 0
    je .bad
.step:
    inc rbx
    jmp .next_cell
.all_ok:
    mov rax, 1
    jmp .finish
.bad:
    xor rax, rax
.finish:
    pop r13
    pop rbx
    ret

; solve: recursive backtracking, rdi = start cell; rax = 1 if solved
;   def solve(start):
;       calls += 1
;       i = first empty cell at or after start
;       if there is none:  return 1
;       for d in 1..9:
;           if can_place(i, d):
;               grid[i] = d
;               if solve(i + 1): return 1
;               grid[i] = 0
;       return 0

solve:
;rbx = i
; r13 = d
; як в псевдокоді!!!!!!
; rax (on exit) = 1 succ., 0 - fail
; r12 = calls adress on stack memory (python code ab.)
    push rbx; caller's i to stack rsp-8
    push r13; caller's d to stack rsp-16

    mov rax, [r12]; rax = calls
    inc rax; calls +=1
    mov [r12], rax; save inc calls

    mov rbx, rdi
.find_empty:
    cmp rbx, GRID_SIZE; if i = 81 -> complete
    je .solved
    mov al, [grid + rbx]; last rax byte = grid byte on rbx index
    cmp al, 0; [grid + rbx] = 0, succ.
    je .try_digits
    inc rbx; i =+1 new index
    jmp .find_empty

.try_digits:
    mov r13, 1 ;num that were trying to place
.next_digit:
    cmp r13, 9; greater than 9 - fail (0)
    jg .no_solution
    mov rdi, rbx;
    mov rsi, r13;
    call can_place; returns 1 - yes or 0 - no
    cmp rax, 0
    je .skip_digit

    mov rax, r13 ; num = 1 byte
    mov [grid + rbx], al ;mov 1 byte from rax to rbx position in grid

    mov rdi, rbx ;arg = position in grid
    inc rdi ; i + 1, rbx is the same
    call solve ;rec
    cmp rax, 1; rax = 1 - succ. != 1 - fail
    je .finish

    mov al, 0; rax byte = 0
    mov [grid + rbx], al; backtracking, al = 0, deletes the number in grid on the rbx index (grid[i] = 0).
.skip_digit:
    inc r13 ; d += 1
    jmp .next_digit

.solved:
    mov rax, 1; ккдшний розв'язок
    jmp .finish
.no_solution:
    xor rax, rax; не ккдшний розв'язок rax = 0
.finish:
    pop r13; stack to r13, (rsp +8)
    pop rbx; stack to rbx, (rsp +16)
    ret ;return
