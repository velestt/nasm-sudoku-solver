 # nasm-sudoku

Sudoku solver written in x86-64 assembly (NASM) for Linux. No libc, only raw syscalls.
University project for an assembly course.

It reads a puzzle, checks that it's valid, solves it with recursive backtracking and prints the solution together with the number of recursive calls.

## Build

You need `nasm`, `ld` (binutils) and `make`:

## Run

From a file:

```bash
./main puzzles/easy.txt
```

Or without arguments, then type the puzzle in the terminal:

```bash
./main
```

A puzzle is 81 digits, `0` means an empty cell. Anything that isn't a digit is treated as a separator, so spaces, commas, `|`, `-` and line breaks all work.

Exit codes: `0` solved, `1` bad input (can't open file, not 81 digits, duplicate digit), `2` no solution.

## Example

```
$ ./main puzzles/easy.txt
Puzzle:
0 3 4 6 7 8 9 0 0
...
Solution:
5 3 4 6 7 8 9 1 2
...
Recursive calls: 53
```

## Puzzles

Recursive calls for each puzzle:

- `easy.txt`: 53
- `medium.txt`: 4 209
- `hard.txt`: 49 559
- `extreme.txt`: 69 175 317 

`bad_count.txt`, `bad_rules.txt` and `no_solution.txt` are there to test the error handling.

The easiest possible case is *empty cells + 1* calls: every digit placed is right on the first try, so the solver never backtracks.

## How it works

- `parse`: pulls the digits out of the input into an 81-byte grid
- `validate_grid`: makes sure the given digits don't break the rules
- `can_place`: checks the row, column and 3×3 box for a digit
- `solve`: finds the first empty cell, tries 1–9, recurses, and erases the digit on a dead end

The call counter lives on the stack, in `_start`'s frame. `r12` points to it so every level of the recursion can update it.
