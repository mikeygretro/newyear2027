#!/bin/sh
cd "$(dirname "$0")/.."
python3 tools/amiberry_ipc.py QUIT >/dev/null 2>&1; sleep 2
nohup /Applications/Amiberry.app/Contents/MacOS/Amiberry --model A1200 -r "$HOME/Amiberry/Roms/Kickstart_v3.1_r40.68_(1993)(Commodore)(A1200)[!].rom" -0 "$PWD/NewYear.adf" -s cycle_exact=true -s cpu_compatible=true -s chipmem_size=4 -s fastmem_size=0 -s bogomem_size=0 -s sound_output=exact -s gfx_fullscreen_amiga=false -s amiberry.inactive_pause=false --log -G > build/amiberry.log 2>&1 &
sleep 5
python3 tools/amiberry_ipc.py RESUME >/dev/null
