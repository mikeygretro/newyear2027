# New Year on the Thames

A New Year demo for a stock Amiga 1200 (68020, AGA, 2 MB chip RAM, PAL). Big Ben chimes, the countdown runs, and fireworks go up over the London Eye to Auld Lang Syne. It boots from a single floppy.

`NewYear.adf` is the ready-to-run disk. In an emulator, choose the A1200 model and put the disk in DF0. You need your own Kickstart 3.x ROM, which isn't included here.

## Building

On a Mac with Homebrew and Python 3:

    brew install m68k-elf-binutils
    python3 -m pip install pillow
    python3 tools/build.py

This generates the art, tables and music, assembles the code and writes `NewYear.adf`.

`build/run.sh` starts the disk in Amiberry. It expects an A1200 Kickstart 3.1 ROM in `~/Amiberry/Roms`.

## What's where

- `src/`: 68020 assembly source
- `tools/`: Python scripts that make the art, sound and disk image
