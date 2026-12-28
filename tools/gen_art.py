"""Paints the 320x256 London night scene and writes bitplanes + palette tables."""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "build"

W, H = 320, 256
WATER = 190          # first water line
SCROLL = 241         # first scroller-strip line
EYE_X, EYE_Y, EYE_R = 160, 108, 74

SKY, FAR_NEAR, DARK, STONE, GOLD, WINDOW, WHITE, STEEL = range(8)
RIM_A, RIM_B, RIM_C, FAR, RIPPLE, RED, CLOCK, GREEN = range(8, 16)

PALETTE = [
    (10, 8, 40), (22, 20, 52), (9, 9, 28), (74, 52, 56),
    (168, 112, 54), (255, 208, 96), (255, 255, 255), (112, 126, 176),
    (60, 140, 255), (190, 80, 255), (255, 70, 150), (36, 28, 74),
    (58, 74, 134), (220, 44, 44), (255, 240, 190), (40, 128, 108),
]

# Firework layer colours: 3 brightness steps of gold, pink, green, blue; then
# white, violet and the solid London Eye capsule colour.
SPARKS = [
    (110, 56, 0), (215, 135, 20), (255, 226, 120),
    (110, 0, 40), (222, 34, 90), (255, 140, 185),
    (0, 92, 36), (24, 208, 84), (165, 255, 180),
    (16, 36, 128), (34, 118, 240), (150, 225, 255),
    (255, 255, 255), (196, 100, 255), (182, 226, 255),
]


def lerp(stops, t):
    for (p0, c0), (p1, c1) in zip(stops, stops[1:]):
        if t <= p1:
            f = 0 if p1 == p0 else (t - p0) / (p1 - p0)
            return tuple(round(a + (b - a) * f) for a, b in zip(c0, c1))
    return stops[-1][1]


def sky_colour(y):
    return lerp([(0, (3, 2, 18)), (70, (9, 10, 44)), (135, (28, 22, 76)),
                 (172, (74, 36, 96)), (189, (132, 62, 92))], y)


def water_colour(y):
    base = lerp([(WATER, (50, 30, 72)), (202, (20, 24, 68)),
                 (222, (8, 16, 50)), (242, (2, 5, 24))], y)
    band = 1.0 + 0.22 * math.sin(y * 1.9) * math.sin(y * 0.53)
    return tuple(min(255, round(c * band)) for c in base)


def pack(rgb):
    """Split 24-bit colour into AGA high-nibble and low-nibble words."""
    r, g, b = rgb
    return (((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4),
            ((r & 15) << 8) | ((g & 15) << 4) | (b & 15))


def blended(fw, bg):
    spark = SPARKS[fw - 1]
    if fw == 15:
        return spark
    base = PALETTE[bg]
    return tuple(round(s + b * (1 - s / 255) * 0.8) for s, b in zip(spark, base))


def paint():
    rnd = random.Random(1200)
    img = Image.new("P", (W, H), SKY)
    d = ImageDraw.Draw(img)
    px = img.load()

    def put(x, y, c):
        if 0 <= x < W and 0 <= y < H:
            px[x, y] = c

    def rect(x0, y0, x1, y1, c):
        d.rectangle([x0, y0, x1, y1], fill=c)

    # stars
    for _ in range(150):
        x, y = rnd.randrange(W), rnd.randrange(0, 140)
        put(x, y, rnd.choice([RIPPLE, RIPPLE, RIPPLE, STEEL, WHITE]))
    for x, y in [(22, 18), (84, 34), (250, 14), (296, 46), (206, 24)]:
        put(x, y, WHITE)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            put(x + dx, y + dy, STEEL)

    # distant skyline
    x = 0
    while x < W:
        bw, top = rnd.randint(7, 17), rnd.randint(158, 176)
        rect(x, top, x + bw, WATER - 1, FAR)
        for wy in range(top + 3, WATER - 6, 4):
            for wx in range(x + 2, x + bw - 1, 3):
                if rnd.random() < 0.16:
                    put(wx, wy, rnd.choice([GOLD, GOLD, WINDOW, STEEL]))
        x += bw + rnd.randint(0, 3)

    def block(x0, top, x1, body, density, colours=(WINDOW, GOLD, GOLD, STEEL)):
        rect(x0, top, x1, WATER - 1, body)
        for wy in range(top + 3, WATER - 7, 4):
            for wx in range(x0 + 2, x1 - 1, 3):
                if rnd.random() < density:
                    put(wx, wy, c := rnd.choice(colours))
                    put(wx, wy + 1, c)

    # --- right bank: St Paul's, City towers, the Shard ---------------------
    block(224, 160, 268, DARK, 0.30)
    d.pieslice([232, 130, 260, 158], 180, 360, fill=STONE)
    d.arc([232, 130, 260, 158], 180, 270, fill=GOLD)
    for wx in range(235, 260, 4):
        rect(wx, 146, wx + 1, 159, GOLD)
    rect(231, 143, 261, 145, GOLD)
    rect(230, 158, 262, 161, STONE)
    rect(243, 123, 249, 131, STONE)
    rect(245, 116, 247, 123, GOLD)
    d.line([246, 110, 246, 116], fill=WINDOW)
    d.line([244, 112, 248, 112], fill=WINDOW)

    # the Gherkin
    d.ellipse([262, 122, 278, 196], fill=FAR_NEAR)
    for k in range(-3, 9):
        for t in range(0, 70):
            x, y = 262 + (t // 4 + k * 4) % 17, 124 + t
            if y < WATER and px[x, y] == FAR_NEAR and t % 2 == 0:
                put(x, y, GREEN)

    # the Shard
    d.polygon([(281, WATER), (292, 72), (296, 72), (309, WATER)], fill=FAR_NEAR)
    d.line([(292, 72), (281, WATER)], fill=STEEL)
    d.line([(296, 72), (309, WATER)], fill=RIPPLE)
    d.line([(294, 62), (294, 80)], fill=STEEL)
    put(294, 61, RED)
    for wy in range(84, 184, 4):
        half = 2 + (wy - 72) * 11 // 118
        for wx in range(294 - half + 2, 294 + half - 1, 3):
            if rnd.random() < 0.35:
                put(wx, wy, rnd.choice([WINDOW, STEEL, WHITE, GOLD]))

    block(308, 148, 319, DARK, 0.4)
    block(268, 168, 284, DARK, 0.45)

    # County Hall, floodlit, beside the Eye
    rect(196, 168, 228, WATER - 1, STONE)
    rect(196, 166, 228, 168, GOLD)
    d.polygon([(204, 166), (212, 158), (220, 166)], fill=STONE)
    for wx in range(199, 228, 4):
        rect(wx, 172, wx + 1, 179, GOLD)
        put(wx, 183, WINDOW)
        put(wx + 1, 183, WINDOW)

    # --- left bank: Houses of Parliament and Big Ben -----------------------
    rect(0, 156, 104, WATER - 1, STONE)
    rect(0, 156, 104, 157, GOLD)
    for wx in range(2, 104, 7):                       # pinnacles
        d.line([(wx, 148), (wx, 156)], fill=GOLD)
        put(wx, 147, WINDOW)
        d.line([(wx + 3, 153), (wx + 3, 156)], fill=STONE)
    for wx in range(3, 103, 4):                       # tall gothic windows
        d.line([(wx, 162), (wx, 169)], fill=GOLD)
        d.line([(wx, 174), (wx, 181)], fill=GOLD)
        if rnd.random() < 0.4:
            d.line([(wx, 175), (wx, 180)], fill=WINDOW)
    rect(0, 171, 104, 172, GOLD)

    for tx, top in ((8, 126), (78, 136), (96, 142)):  # lesser towers
        rect(tx - 5, top, tx + 5, 156, STONE)
        d.polygon([(tx - 5, top), (tx, top - 14), (tx + 5, top)], fill=DARK)
        d.line([(tx - 5, top), (tx, top - 14)], fill=GOLD)
        for dx in (-5, 5):
            d.line([(tx + dx, top - 5), (tx + dx, 156)], fill=GOLD)
        for dx in (-2, 2):
            d.line([(tx + dx, top + 5), (tx + dx, top + 14)], fill=WINDOW)

    bx = 44                                           # Elizabeth Tower
    rect(bx - 8, 102, bx + 8, WATER - 1, STONE)
    for dx in (-8, -4, 0, 4, 8):
        d.line([(bx + dx, 116), (bx + dx, WATER - 1)], fill=GOLD)
    for wy in range(124, 186, 12):
        rect(bx - 8, wy, bx + 8, wy, STONE)
    rect(bx - 10, 88, bx + 10, 112, STONE)            # clock stage
    rect(bx - 10, 88, bx + 10, 89, GOLD)
    rect(bx - 10, 111, bx + 10, 112, GOLD)
    d.ellipse([bx - 8, 92, bx + 8, 108], fill=CLOCK, outline=GOLD)
    for a in range(12):
        put(bx + round(6 * math.sin(a * math.pi / 6)),
            100 - round(6 * math.cos(a * math.pi / 6)), GOLD)
    d.line([(bx, 100), (bx, 94)], fill=DARK)          # hands at midnight
    d.line([(bx - 1, 100), (bx - 1, 96)], fill=DARK)
    rect(bx - 8, 78, bx + 8, 87, STONE)               # belfry
    for dx in range(-6, 7, 3):
        rect(bx + dx, 80, bx + dx, 86, WINDOW)
    d.polygon([(bx - 10, 78), (bx - 4, 66), (bx + 4, 66), (bx + 10, 78)], fill=DARK)
    d.line([(bx - 10, 78), (bx - 4, 66)], fill=GOLD)
    d.line([(bx + 10, 78), (bx + 4, 66)], fill=GOLD)
    rect(bx - 3, 60, bx + 3, 66, STONE)
    for dx in (-2, 0, 2):
        put(bx + dx, 63, WINDOW)
    d.polygon([(bx - 3, 60), (bx, 46), (bx + 3, 60)], fill=DARK)
    d.line([(bx, 40), (bx, 48)], fill=GOLD)
    put(bx, 39, WHITE)

    # --- the London Eye ------------------------------------------------------
    def on_circle(r, a):
        return (EYE_X + round(r * math.cos(a)), EYE_Y + round(r * math.sin(a)))

    # A-frame legs and backstay cables
    for foot in (132, 146):
        d.line([(EYE_X - 1, EYE_Y), (foot, WATER - 1)], fill=STEEL, width=2)
    d.line([(EYE_X, EYE_Y), (108, WATER - 1)], fill=RIPPLE)
    for i in range(32):                               # spokes
        a = i * math.tau / 32
        d.line([on_circle(5, a), on_circle(EYE_R - 5, a)], fill=RIPPLE)
    for i in range(8):
        a = i * math.tau / 8
        d.line([on_circle(5, a), on_circle(EYE_R - 5, a)], fill=STEEL)
    d.ellipse([EYE_X - EYE_R + 5, EYE_Y - EYE_R + 5,
               EYE_X + EYE_R - 5, EYE_Y + EYE_R - 5], outline=STEEL)
    for i in range(96):                               # truss zig-zag
        a, b = i * math.tau / 96, (i + 1) * math.tau / 96
        r0, r1 = (EYE_R - 5, EYE_R) if i & 1 else (EYE_R, EYE_R - 5)
        d.line([on_circle(r0, a), on_circle(r1, b)], fill=STEEL)
    steps = 2000                                      # chasing rim lights
    for i in range(steps):
        a = i * math.tau / steps
        c = (RIM_A, RIM_B, RIM_C)[(i * 48 // steps) % 3]
        for r in (EYE_R, EYE_R + 1):
            put(*on_circle(r, a), c)
    d.ellipse([EYE_X - 6, EYE_Y - 6, EYE_X + 6, EYE_Y + 6], fill=STEEL)
    d.ellipse([EYE_X - 3, EYE_Y - 3, EYE_X + 3, EYE_Y + 3], fill=RIM_A)
    put(EYE_X, EYE_Y, WHITE)

    # boarding pier under the wheel
    rect(120, 184, 196, WATER - 1, FAR_NEAR)
    rect(120, 184, 196, 184, STEEL)
    for wx in range(123, 196, 6):
        rect(wx, 186, wx + 2, 187, WINDOW)

    # embankment trees and lamps
    for tx in list(range(108, 120, 5)) + list(range(198, 232, 9)):
        d.ellipse([tx - 4, 180, tx + 4, 189], fill=DARK)
        put(tx, 182, RIM_C)
        put(tx + 2, 185, RIM_A)
    rect(0, WATER - 2, W - 1, WATER - 1, DARK)
    for wx in range(4, W, 12):
        put(wx, WATER - 4, WINDOW)
        put(wx, WATER - 3, STEEL)

    # --- reflections ---------------------------------------------------------
    lights = {GOLD, WINDOW, WHITE, RIM_A, RIM_B, RIM_C, CLOCK, RED, GREEN, STEEL}
    for y in range(WATER, SCROLL):
        depth = y - WATER
        sy = WATER - 3 - int(depth * 2.3)
        if sy < 0:
            continue
        wob = round(math.sin(y * 1.3) * (1 + depth / 20))
        for x in range(W):
            s = px[max(0, min(W - 1, x + wob)), sy]
            if s in lights:
                if rnd.random() < 0.80 - depth / 90:
                    put(x, y, s)
                    if rnd.random() < 0.5:
                        put(x + 1, y, s)
            elif s != SKY and depth < 40 and (y & 1 or rnd.random() < 0.5):
                if s != FAR or depth < 12:
                    put(x, y, DARK)
    # long vertical smears under the brightest things
    for cx, c, n in ((44, CLOCK, 28), (EYE_X - 72, RIM_A, 26), (EYE_X + 72, RIM_C, 26),
                     (EYE_X, RIM_B, 34), (246, GOLD, 22), (294, STEEL, 24)):
        for i in range(n):
            y = WATER + 2 + i * 49 // n
            half = rnd.randint(1, 6)
            sx = cx + rnd.randint(-3, 3)
            d.line([(sx - half, y), (sx + half, y)], fill=c)
    for _ in range(170):
        x, y = rnd.randrange(W), rnd.randrange(WATER + 6, SCROLL - 1)
        d.line([(x, y), (x + rnd.randint(2, 9), y)], fill=RIPPLE)

    # firework barges
    for cx, y in ((66, 218), (160, 232), (262, 214)):
        d.polygon([(cx - 22, y), (cx + 22, y), (cx + 17, y + 6), (cx - 17, y + 6)], fill=DARK)
        d.line([(cx - 22, y), (cx + 22, y)], fill=STEEL)
        for wx in range(cx - 16, cx + 18, 8):
            rect(wx, y - 3, wx + 2, y - 1, FAR_NEAR)
            put(wx + 1, y - 4, RED)
        put(cx - 20, y - 1, GREEN)
        put(cx + 20, y - 1, WINDOW)
        for i in range(4):
            d.line([(cx - 14 + i * 3, y + 8 + i), (cx + 14 - i * 3, y + 8 + i)], fill=DARK)

    rect(0, SCROLL, W - 1, H - 1, SKY)                # scroller strip
    return img


def preview(img):
    rgb = Image.new("RGB", (W, H))
    src, dst = img.load(), rgb.load()
    for y in range(H):
        for x in range(W):
            i = src[x, y]
            if i == SKY:
                dst[x, y] = sky_colour(y) if y < WATER else (
                    water_colour(y) if y < SCROLL else (0, 0, 0))
            else:
                dst[x, y] = PALETTE[i]
    rgb.resize((W * 3, H * 3), Image.NEAREST).save(OUT / "preview.png")


def planes(img, count=4):
    src = img.load()
    out = bytearray()
    for p in range(count):
        for y in range(H):
            for bx in range(W // 8):
                v = 0
                for bit in range(8):
                    v = (v << 1) | ((src[bx * 8 + bit, y] >> p) & 1)
                out.append(v)
    return bytes(out)


def words(name, values):
    lines = [f"{name}:"]
    for i in range(0, len(values), 8):
        lines.append("\t.word " + ",".join(f"0x{v:04x}" for v in values[i:i + 8]))
    return "\n".join(lines) + "\n"


def main():
    OUT.mkdir(exist_ok=True)
    img = paint()
    preview(img)
    (OUT / "scene.bin").write_bytes(planes(img))

    full = []
    for fw in range(16):
        for bg in range(16):
            full.append(PALETTE[bg] if fw == 0 else blended(fw, bg))
    inc = words("pal_hi", [pack(c)[0] for c in full])
    inc += words("pal_lo", [pack(c)[1] for c in full])

    # Sky colour per 2 lines, at 4 flash brightness levels (hi,lo pairs).
    sky = []
    for level in range(4):
        for y in range(0, WATER, 2):
            c = sky_colour(y)
            flash = (22 * level, 17 * level, 26 * level)
            sky += pack(tuple(min(255, a + b) for a, b in zip(c, flash)))
    inc += words("sky_tab", sky)

    water = []
    for y in range(WATER, SCROLL):
        water += pack(water_colour(y))
    inc += words("water_tab", water)

    # Rim light cycle: 48 steps through blue -> violet -> pink -> gold -> teal.
    ring = [(0, (40, 120, 255)), (0.2, (180, 70, 255)), (0.4, (255, 60, 140)),
            (0.6, (255, 190, 50)), (0.8, (40, 230, 190)), (1.0, (40, 120, 255))]
    rim = []
    for i in range(48):
        c = lerp(ring, i / 48)
        rim += pack(c)
    inc += words("rim_tab", rim)
    (OUT / "palette.i").write_text(inc)


if __name__ == "__main__":
    main()
