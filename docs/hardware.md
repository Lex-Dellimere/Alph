# running alph on a pico 2

alph has run in QEMU and on rvsim's model of the Pico 2's chip, with the computer's side played by a script over the chip's UART. it has not run on a physical board. this page gives the order to try a physical Pico 2 in, what each step proves and where to look when one fails. each step relies only on what the steps before it proved.

## what you need

- a Raspberry Pi Pico 2 and a USB cable.
- a 3.3 V USB serial adapter or a Raspberry Pi Debug Probe. the Pico's pins take 3.3 V, so a 5 V adapter will damage them.
- three wires: ground to ground, the Pico's GP0 (TX) to the adapter's RX, and the Pico's GP1 (RX) to the adapter's TX.

the board's line is UART0 on GP0 and GP1 at 115200 baud. the USB cable only powers the board and loads the program. on the computer the adapter is `/dev/ttyUSB0` for most adapters and `/dev/ttyACM0` for the Debug Probe, and your user must be allowed to open it (the `dialout` group on most linux systems).

the Pico 2's board file and chip library come from the hal package. with hal checked out beside alph, add the line `hal=../hal/src` to alph's `mettle.deps` so the board file finds its imports.

to load a program, hold BOOTSEL while you plug the board in and copy the `.uf2` file onto the `RP2350` drive.

## watching the line

```bash
mettle --build -s --release examples/mcu/line_watch.mettle -I ports/host -o line_watch
./line_watch /dev/ttyUSB0 8 10
```

`line_watch` opens the line as the computer's side and prints every message the board sends, part by part. once a second it asks the board who does kinds 0 to 2, which any board running `AlphBoard` answers. the two numbers after the device are the board's place (8 in the arm example, 1 in the tether example) and how many seconds to watch.

- nothing comes: the board is not running or the wires are wrong.
- bytes come that are not whole messages: it prints them, and a wrong baud rate looks like this.
- answers come: the line works and the fault is higher up.

## alph runs on the board

```bash
mettle --release examples/mcu/blink.mettle --target riscv32-none --board ../hal/src/board/pico2.mettle --emit-flat blink.uf2 -I ports/pico2 -I ports/mcu
```

a timer sends an actor a message every millisecond, and a second actor prints the count from 1 to 5. open the serial device in a terminal program at 115200 baud to see it. this proves the image starts, the clocks and timer come up, a timer interrupt arrives, and alph's core and timers run.

if nothing prints, look at the board start (`pico2_init`) and the trap setup. those are hal's, and no alph code runs before the first print.

## the line carries messages

```bash
mettle --release examples/mcu/tether.mettle --target riscv32-none --board ../hal/src/board/pico2.mettle --emit-flat tether.uf2 -I ports/pico2 -I ports/mcu
mettle --build -s --release examples/mcu/tether_host.mettle -I ports/host -o tether_host
./tether_host /dev/ttyUSB0
```

the computer sends 200 requests and the board answers each. this proves bytes cross the line both ways unchanged, and an actor on each side reaches one on the other by pid.

if it stops short, count what arrived. no answers at all means wiring (TX and RX swapped, no common ground) or the wrong device. some answers lost means the line drops bytes, which a plain line does not repair: make the line sure with `tether.sure` on both ends and see `tests/mcu/sure_board.mettle`.

## the board takes work

```bash
mettle --release examples/mcu/arm.mettle --target riscv32-none --board ../hal/src/board/pico2.mettle --emit-flat arm.uf2 -I ports/pico2 -I ports/mcu
mettle --build -s --release examples/mcu/arm_host.mettle -I ports/host -o arm_host
./arm_host /dev/ttyUSB0
```

the computer asks for six joint angles, five moves and 200 chunks of primes, and never says where to do any of them. only the board can do the angles and the moves. this proves the board is found, takes work, and does a move at most once.

the computer prints how many of each the board did. in QEMU the board counts about 7 of the 200 chunks of primes and the computer does the rest. a physical board at 115200 baud should get fewer or none, since alph times both places and the line is slow.

## two boards

```bash
mettle --release examples/mcu/two_a.mettle --target riscv32-none --board ../hal/src/board/pico2.mettle --emit-flat two_a.uf2 -I ports/pico2 -I ports/mcu
mettle --release examples/mcu/two_b.mettle --target riscv32-none --board ../hal/src/board/pico2.mettle --emit-flat two_b.uf2 -I ports/pico2 -I ports/mcu
```

wire the boards ground to ground and each board's GP0 to the other's GP1. load `two_a.uf2` on one and `two_b.uf2` on the other. each does one kind of work for the other and asks for the kind it cannot do. no computer sits between them, so to watch, put the adapter's RX on one board's GP0 too and read the bytes that pass.

## where a physical board differs from the emulators

- timing: QEMU's serial line is instant and loses nothing. a physical UART at 115200 baud carries about 11 bytes a millisecond and a message is 12 to 15 bytes, so a round trip takes at least 2.5 ms. the examples' timers allow for this, but check it first when answers come late.
- lost bytes: the board takes each byte in an interrupt as it arrives, even while a job runs. a plain line repairs nothing: it drops a damaged frame, and a message for a full mailbox (a board's mailbox holds 8). a sure line sends again what was lost.
- randomness: the bits a board uses to number work done at most once (`alph_board_fresh`) come from the chip's ring oscillator, which the model does not have.

when something fails, keep the smallest program that shows it.
