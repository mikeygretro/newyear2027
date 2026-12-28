"""Builds NewYear.adf: assets -> assemble -> relocation table -> bootable disk."""
import shutil
import struct
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC, BUILD, TOOLS = ROOT / "src", ROOT / "build", ROOT / "tools"
ADF = ROOT / "NewYear.adf"
ADF_SIZE = 901120
BASES = (0x100000, 0x210000)

LINK_SCRIPT = """
SECTIONS {
  . = BASE;
  .text : { *(.text) }
  .data : ALIGN(8) { *(.data) . = ALIGN(8); _load_end = .; }
  .bss  : ALIGN(8) { *(.bss) . = ALIGN(8); _bss_end = .; }
}
"""


def run(*args):
    return subprocess.run([str(a) for a in args], check=True, capture_output=True, text=True).stdout


def tool(name):
    path = shutil.which("m68k-elf-" + name)
    if not path:
        sys.exit("m68k-elf binutils not found: brew install m68k-elf-binutils")
    return path


def assemble(name):
    obj = BUILD / f"{name}.o"
    run(tool("as"), "-m68020", "--register-prefix-optional", "-I", SRC, "-I", BUILD,
        SRC / f"{name}.s", "-o", obj)
    return obj


def link(obj, name, base):
    elf, binary = BUILD / f"{name}.elf", BUILD / f"{name}.bin"
    run(tool("ld"), "-T", BUILD / "link.ld", f"--defsym=BASE={base:#x}", "-e", f"{base:#x}",
        obj, "-o", elf)
    run(tool("objcopy"), "-O", "binary", "-j", ".text", "-j", ".data", elf, binary)
    symbols = {}
    for line in run(tool("nm"), elf).splitlines():
        value, _, symbol = line.split()
        symbols[symbol] = int(value, 16)
    return binary.read_bytes(), symbols


def relocations(a, b):
    """Offsets of the longwords that move with the load address."""
    assert len(a) == len(b)
    delta = BASES[1] - BASES[0]
    out, i = [], 0
    while i + 1 < len(a):
        if a[i:i + 2] != b[i:i + 2]:
            x, y = struct.unpack_from(">I", a, i)[0], struct.unpack_from(">I", b, i)[0]
            assert y - x == delta, f"unrelocatable reference at {i:#x}"
            out.append(i)
            i += 4
        else:
            i += 2
    return out


def main():
    BUILD.mkdir(exist_ok=True)
    for gen in ("gen_art", "gen_tables", "gen_audio"):
        print(run(sys.executable, TOOLS / f"{gen}.py"), end="")
    (BUILD / "link.ld").write_text(LINK_SCRIPT)

    obj = assemble("main")
    image, symbols = link(obj, "main", BASES[0])
    other, _ = link(obj, "main_hi", BASES[0 + 1])
    image = image.ljust(symbols["_load_end"] - BASES[0], b"\0")
    other = other.ljust(len(image), b"\0")

    table = relocations(image, other)
    payload = image + struct.pack(f">{len(table) + 1}I", len(table), *table)
    payload = payload.ljust((len(payload) + 511) & ~511, b"\0")
    memsize = max(symbols["_bss_end"] - BASES[0], len(payload))

    assemble("boot")
    run(tool("objcopy"), "-O", "binary", "-j", ".text", BUILD / "boot.o", BUILD / "boot.bin")
    boot = bytearray((BUILD / "boot.bin").read_bytes())
    assert len(boot) <= 1024
    boot = boot.ljust(1024, b"\0")
    struct.pack_into(">III", boot, 16, len(payload), memsize, len(image))
    total = 0
    for (word,) in struct.iter_unpack(">I", boot):
        total += word
        total = (total & 0xFFFFFFFF) + (total >> 32)
    struct.pack_into(">I", boot, 4, ~total & 0xFFFFFFFF)

    disk = bytes(boot) + payload
    assert len(disk) <= ADF_SIZE, "demo does not fit on one disk"
    ADF.write_bytes(disk.ljust(ADF_SIZE, b"\0"))
    print(f"{ADF.name}: {len(payload)} bytes loaded, {memsize} bytes chip RAM, "
          f"{len(table)} relocations")


if __name__ == "__main__":
    main()
