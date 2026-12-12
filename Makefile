# Build: nasm turns main.asm into main.o, ld turns main.o into the program.
# NOTE: command lines below must start with a TAB, not spaces.

main: main.o
	ld main.o -o main

main.o: main.asm
	nasm -f elf64 -g -F dwarf main.asm -o main.o

run: main
	./main

clean:
	rm -f main.o main

.PHONY: run clean
