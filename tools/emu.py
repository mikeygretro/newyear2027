"""Drive a running Amiberry: read/write demo variables by symbol name."""
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import socket

ROOT = Path(__file__).resolve().parent.parent
LINKBASE = 0x100000


def cmd(*args):
    sock = socket.socket(socket.AF_UNIX)
    sock.settimeout(15)
    sock.connect("/tmp/amiberry.sock")
    sock.sendall(("\t".join(str(a) for a in args) + "\n").encode())
    return sock.recv(65536).decode(errors="replace").strip()


def symbols():
    out = subprocess.run(["m68k-elf-nm", ROOT / "build/main.elf"], capture_output=True,
                         text=True, check=True).stdout
    return {s: int(v, 16) - LINKBASE for v, _, s in (l.split() for l in out.splitlines())}


def read(addr, width):
    return int(cmd("READ_MEM", hex(addr), width).split()[-1], 0)
