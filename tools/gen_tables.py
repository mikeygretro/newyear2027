"""Sine, burst velocity, font and spark-text shape tables."""
import math
import random
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "build"
rnd = random.Random(2027)

# 5x7 font, one 5-bit value per row, MSB = left pixel.
FONT = {
    " ": "00 00 00 00 00 00 00", "!": "04 04 04 04 04 00 04", "'": "04 04 08 00 00 00 00",
    ",": "00 00 00 00 00 04 08", "-": "00 00 00 1F 00 00 00", ".": "00 00 00 00 00 00 04",
    ":": "00 04 00 00 00 04 00", "?": "0E 11 01 02 04 00 04", "*": "00 15 0E 1F 0E 15 00",
    "0": "0E 11 13 15 19 11 0E", "1": "04 0C 04 04 04 04 0E", "2": "0E 11 01 02 04 08 1F",
    "3": "1F 02 04 02 01 11 0E", "4": "02 06 0A 12 1F 02 02", "5": "1F 10 1E 01 01 11 0E",
    "6": "06 08 10 1E 11 11 0E", "7": "1F 01 02 04 08 08 08", "8": "0E 11 11 0E 11 11 0E",
    "9": "0E 11 11 0F 01 02 0C",
    "A": "0E 11 11 1F 11 11 11", "B": "1E 11 11 1E 11 11 1E", "C": "0E 11 10 10 10 11 0E",
    "D": "1C 12 11 11 11 12 1C", "E": "1F 10 10 1E 10 10 1F", "F": "1F 10 10 1E 10 10 10",
    "G": "0E 11 10 17 11 11 0F", "H": "11 11 11 1F 11 11 11", "I": "0E 04 04 04 04 04 0E",
    "J": "07 02 02 02 02 12 0C", "K": "11 12 14 18 14 12 11", "L": "10 10 10 10 10 10 1F",
    "M": "11 1B 15 15 11 11 11", "N": "11 11 19 15 13 11 11", "O": "0E 11 11 11 11 11 0E",
    "P": "1E 11 11 1E 10 10 10", "Q": "0E 11 11 11 15 12 0D", "R": "1E 11 11 1E 14 12 11",
    "S": "0F 10 10 0E 01 01 1E", "T": "1F 04 04 04 04 04 04", "U": "11 11 11 11 11 11 0E",
    "V": "11 11 11 11 11 0A 04", "W": "11 11 11 15 15 15 0A", "X": "11 11 0A 04 0A 11 11",
    "Y": "11 11 11 0A 04 04 04", "Z": "1F 01 02 04 08 10 1F",
}


def rows(ch):
    return [int(v, 16) for v in FONT.get(ch, FONT[" "]).split()]


def text_points(text, scale, cy, sub=1):
    """Points for a centred line of text; sub = points per font pixel edge."""
    width = len(text) * 6 * scale - scale
    x0 = 160 - width // 2
    step = scale // sub
    pts = []
    for i, ch in enumerate(text):
        for r, bits in enumerate(rows(ch)):
            for c in range(5):
                if bits & (16 >> c):
                    for sy in range(sub):
                        for sx in range(sub):
                            pts.append((x0 + i * 6 * scale + c * scale + sx * step,
                                        cy + r * scale + sy * step))
    return pts


def words(name, values, per=8):
    lines = [f"{name}:"]
    for i in range(0, len(values), per):
        lines.append("\t.word " + ",".join(str(v) for v in values[i:i + per]))
    return "\n".join(lines) + "\n"


def sphere(n, speed):
    """Evenly spread directions on a sphere, projected flat (3D-looking burst)."""
    pts = []
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        r = math.sqrt(1 - z * z)
        a = i * 2.39996
        k = speed * rnd.uniform(0.88, 1.08)
        pts.append((r * math.cos(a) * k, r * math.sin(a) * k))
    return pts


def ring(n, speed, squash, tilt):
    pts = []
    for i in range(n):
        a = i * math.tau / n
        x, y = math.cos(a) * speed, math.sin(a) * speed * squash
        pts.append((x * math.cos(tilt) - y * math.sin(tilt),
                    x * math.sin(tilt) + y * math.cos(tilt)))
    return pts


def heart(n, speed):
    pts = []
    for i in range(n):
        t = i * math.tau / n
        x = 16 * math.sin(t) ** 3
        y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        pts.append((x * speed / 16, y * speed / 16 - speed * 0.1))
    return pts


def main():
    OUT.mkdir(exist_ok=True)
    out = words("sine", [round(16384 * math.sin(i * math.tau / 256)) for i in range(256)])

    bursts = [
        sphere(36, 112),                                    # 0 peony
        ring(26, 108, 0.45, 0.4),                           # 1 tilted ring
        sphere(28, 84),                                     # 2 willow
        [(x * k, y * k) for x, y in ring(9, 110, 1.0, 0.2)  # 3 palm
         for k in (1.0, 0.82, 0.64)],
        heart(30, 100),                                     # 4 heart
        sphere(26, 112) + ring(12, 50, 1.0, 0),             # 5 peony with core
        ring(20, 100, 0.35, -0.6) + ring(20, 100, 0.35, 0.6),  # 6 atom
    ]
    for i, b in enumerate(bursts):
        vals = [len(b)]
        for x, y in b:
            vals += [round(x), round(y)]
        out += words(f"burst{i}", vals)
    out += "burst_tab:\n\t.long " + ",".join(f"burst{i}" for i in range(len(bursts))) + "\n"

    shapes = [[]]
    for n in range(10, 0, -1):                              # 1..10 = countdown
        shapes.append(text_points(str(n), 8, 36, sub=2) if n == 10
                      else text_points(str(n), 9, 32, sub=3))
    shapes.append(text_points("HAPPY NEW YEAR", 3, 34) + [(x + dx, y) for x, y in text_points("2027", 5, 68) for dx in (0, 2)])  # 11
    shapes.append(text_points("LONDON", 4, 34) + text_points("2027", 5, 68))   # 12
    shapes.append(text_points("AMIGA", 4, 34) + text_points("1200", 5, 68))           # 13
    shapes.append(text_points("CHEERS!", 4, 46))                                      # 14
    shapes.append(text_points("2027", 6, 40, sub=2))                                         # 15
    for i, s in enumerate(shapes):
        rnd.shuffle(s)
        vals = [len(s)]
        for x, y in s:
            vals += [x, y]
        out += words(f"shape{i}", vals)
    out += "shape_tab:\n\t.long " + ",".join(f"shape{i}" for i in range(len(shapes))) + "\n"
    print("largest shape:", max(len(s) for s in shapes), "points")

    # Scroller font: 6 columns per glyph for ASCII 32..95, bit 0 = top row.
    cols = []
    for code in range(32, 96):
        r = rows(chr(code))
        for c in range(6):
            v = 0
            for y in range(7):
                if c < 5 and r[y] & (16 >> c):
                    v |= 1 << y
            cols.append(v)
    out += "scroll_font:\n"
    for i in range(0, len(cols), 12):
        out += "\t.byte " + ",".join(str(v) for v in cols[i:i + 12]) + "\n"
    out += "\t.even\n"
    (OUT / "tables.i").write_text(out)


if __name__ == "__main__":
    main()
