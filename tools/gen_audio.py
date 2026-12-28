"""Synthesises the 8-bit Paula samples and compiles the score to event streams."""
import math
import random
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "build"
CLOCK = 3546895                  # PAL Paula clock
TAU = math.tau
rnd = random.Random(31)

NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
FLATS = {"Bb": "A#", "Eb": "D#", "Ab": "G#"}


def freq(note):
    name, octave = note[:-1], int(note[-1])
    name = FLATS.get(name, name)
    return 440.0 * 2 ** ((NAMES.index(name) + 12 * (octave + 1) - 69) / 12)


def pcm(values, peak=127):
    top = max(abs(v) for v in values) or 1
    data = bytes((round(v / top * peak)) & 255 for v in values)
    return data + b"\0" * (len(data) & 1)


# --- instruments --------------------------------------------------------------
def bell(base, seconds, rate, partials):
    out = []
    for i in range(int(seconds * rate)):
        t = i / rate
        v = sum(a * math.exp(-t * d) * math.sin(TAU * base * m * t) for m, a, d in partials)
        out.append(v * min(1.0, i / 40))
    for i in range(400):
        out[-1 - i] *= i / 400
    return pcm(out)


def cycle(n, harmonics):
    return pcm([sum(a * math.sin(TAU * h * i / n) for h, a in harmonics) for i in range(n)], 112)


def drum(seconds, rate, fn):
    n = int(seconds * rate)
    out = [fn(i / rate, i / n) for i in range(n)]
    for i in range(min(64, n)):
        out[-1 - i] *= i / 64
    return pcm(out)


def noise_lp(k):
    state = [0.0]

    def step():
        state[0] += (rnd.uniform(-1, 1) - state[0]) * k
        return state[0]
    return step


def boom():
    low, mid = noise_lp(0.09), noise_lp(0.4)
    return drum(1.3, 8287, lambda t, f: low() * 2.6 * math.exp(-t * 3.0)
                + mid() * math.exp(-t * 14)
                + 0.5 * math.sin(TAU * (58 * t - 14 * t * t)) * math.exp(-t * 4))


def crackle():
    n = 7000
    out = [0.0] * n
    for _ in range(130):
        at = int(rnd.betavariate(1.4, 2.6) * (n - 40))
        amp = rnd.uniform(0.3, 1.0) * (1 - at / n)
        for j in range(24):
            out[at + j] += rnd.uniform(-1, 1) * amp * math.exp(-j / 6)
    return pcm(out)


BELL = [(0.5, 0.35, 1.0), (1.0, 1.0, 1.6), (1.2, 0.5, 2.2), (1.5, 0.3, 2.6),
        (2.0, 0.45, 3.0), (2.5, 0.22, 4.0), (3.0, 0.15, 5.0), (4.07, 0.1, 7.0)]
BONG = [(1.0, 0.8, 0.8), (2.0, 1.0, 0.9), (2.4, 0.7, 1.2), (3.0, 0.45, 1.5),
        (4.0, 0.5, 1.8), (5.33, 0.25, 2.6), (6.7, 0.18, 3.5)]

snare_n = noise_lp(0.7)
boom_data = boom()

# name: (data, looped, decay per tick in 1/256 volume, sustain volume)
INSTR = {
    "chime": (bell(freq("E4"), 2.0, 8287, BELL), False, 0, 0),
    "bong": (bell(freq("E2"), 3.4, 8287, BONG), False, 0, 0),
    "lead": (cycle(16, [(1, 1), (2, .5), (3, .28), (4, .1), (5, .12)]), True, 190, 22),
    "bass": (cycle(64, [(1, 1), (2, .55), (3, .3), (4, .18), (5, .1)]), True, 300, 20),
    "arp": (cycle(16, [(1, .8), (2, .55), (3, .25), (5, -.15), (6, -.12)]), True, 420, 4),
    "kick": (drum(0.22, 8287, lambda t, f: math.sin(TAU * (130 * t - 190 * t * t))
                  * math.exp(-t * 14)), False, 0, 0),
    "snare": (drum(0.2, 8287, lambda t, f: (snare_n() * 1.3 + 0.4 * math.sin(TAU * 190 * t))
                   * math.exp(-t * 18)), False, 0, 0),
    "hat": (drum(0.06, 16574, lambda t, f: (rnd.uniform(-1, 1)) * math.exp(-t * 80)), False, 0, 0),
    "boom": (boom_data, False, 0, 0),
    "crackle": (crackle(), False, 0, 0),
}
IDS = {name: i for i, name in enumerate(INSTR)}

# Period that plays each one-shot at its natural pitch.
NATURAL = {"kick": 428, "snare": 428, "hat": 214, "boom": 428, "crackle": 428}
BASE = {"chime": "E4", "bong": "E2"}


def period(inst, note):
    if inst in BASE:
        return round(428 * freq(BASE[inst]) / freq(note))
    if inst in NATURAL:
        return NATURAL[inst]
    p = round(CLOCK / (len(INSTR[inst][0]) * freq(note)))
    assert p >= 123, (inst, note, p)
    return p


# --- score --------------------------------------------------------------------
class Track:
    def __init__(self):
        self.events = []
        self.time = 0

    def add(self, ticks, inst=None, note=None, vol=64):
        if ticks <= 0:
            return
        if inst is None:
            self.events.append((ticks, 0, 0, 0))
        else:
            self.events.append((ticks, period(inst, note or "C4"), IDS[inst], vol))
        self.time += ticks

    def until(self, t):
        assert t >= self.time, (t, self.time)
        self.add(t - self.time)


BEAT = 30

VERSE = """F4:1.5 F4:.5 F4:1 A4:1  G4:1.5 F4:.5 G4:1 A4:1  F4:1.5 F4:.5 A4:1 C5:1  D5:3 D5:1
           C5:1.5 A4:.5 A4:1 F4:1  G4:1.5 F4:.5 G4:1 A4:1  F4:1.5 D4:.5 D4:1 C4:1  F4:3 D5:1"""
CHORUS = """C5:1.5 A4:.5 A4:1 F4:1  G4:1.5 F4:.5 G4:1 D5:1  C5:1.5 A4:.5 A4:1 C5:1  D5:3 D5:1
            C5:1.5 A4:.5 A4:1 F4:1  G4:1.5 F4:.5 G4:1 A4:1  F4:1.5 D4:.5 D4:1 C4:1  F4:3 C4:1"""
BRIDGE = """D5:.5 A4:.5 D5:.5 F5:.5 E5:1 D5:1   F5:1.5 D5:.5 A#4:1 D5:1
            C5:.5 A4:.5 C5:.5 F5:.5 A5:1 F5:1   G5:1.5 E5:.5 C5:2
            D5:.5 A4:.5 D5:.5 F5:.5 A5:1 F5:1   A#5:1.5 A5:.5 F5:1 D5:1
            C5:1 F5:1 A5:1 G5:1                 G5:2 E5:1 C5:1
            D5:.5 E5:.5 F5:1 E5:.5 D5:.5 A4:1   A#4:.5 C5:.5 D5:1 F5:2
            A5:1.5 G5:.5 F5:1 C5:1              E5:.5 F5:.5 G5:1 E5:2
            F5:1 E5:1 D5:1 A4:1                 D5:1 F5:1 A#5:2
            A5:1 G5:1 F5:1 E5:1                 F5:3 C4:1"""

VERSE_CHORDS = "F F C C F F Bb Bb F F C C Bb C F F"
CHORUS_CHORDS = "F F C C F F Bb Bb F F C C Bb C F F"
BRIDGE_CHORDS = " ".join(c + " " + c for c in "Dm Bb F C Dm Bb F C Dm Bb F C Dm Bb C F".split())

CHORDS = {"F": ("F", "A", "C"), "C": ("C", "E", "G"), "Bb": ("Bb", "D", "F"),
          "Dm": ("D", "F", "A")}


def melody(track, text, octave=0, vol=56):
    for token in text.split():
        note, beats = token.split(":")
        note = note[:-1] + str(int(note[-1]) + octave)
        track.add(round(float(beats) * BEAT), "lead", note, vol)


def backing(bass, arp, drums, chords, style):
    for half, chord in enumerate(chords.split()):       # one chord per 2 beats
        root, third, fifth = CHORDS[chord]
        for i, (n, o) in enumerate([(root, 2), (root, 3), (fifth, 2), (root, 3)]):
            if style == 0 and i & 1:
                continue
            bass.add(30 if style == 0 else 15, "bass", f"{n}{o}", 52)
        high = 5 if root in ("C", "D") else 4
        seq = [(root, high), (third, high if third != "C" else high + 1),
               (fifth, 5 if fifth in ("C", "D", "E", "F") else high), (root, high + 1)]
        if style == 2:
            seq = [seq[0], seq[2], seq[3], seq[1]]
        for n, o in seq:
            arp.add(15, "arp", f"{n}{o}", 26 if style == 0 else 32)
        backbeat = "snare" if half & 1 else "kick"
        if style == 0:
            drums.add(30, backbeat, vol=40)
            drums.add(30, "hat", vol=22)
        else:
            drums.add(15, "kick", vol=54)
            drums.add(15, "hat", vol=30)
            drums.add(15, "snare" if half & 1 else "kick", vol=44)
            drums.add(15, "hat", vol=30)


def build():
    lead, bass, arp, drums = tracks = [Track() for _ in range(4)]

    # Intro: the four Westminster phrases of the hour.
    marks = {"T_CHIME": 60}
    for t in tracks:
        t.until(marks["T_CHIME"])
    for phrase in ("E4 G#4 F#4 B3", "E4 F#4 G#4 E4", "G#4 E4 F#4 B3", "B3 F#4 G#4 E4"):
        for i, n in enumerate(phrase.split()):
            lead.add(56 if i == 3 else 28, "chime", n, 64)
        lead.add(12)
        bass.until(lead.time)

    # Countdown: heartbeat that doubles, then a snare roll.
    marks["T_COUNT"] = count = lead.time + 40
    for t in tracks:
        t.until(count)
    for sec in range(10):
        number = 10 - sec
        arp.add(12, "arp", "C6" if number <= 3 else "C5", 48)
        arp.add(38)
        lead.add(50, "chime", "E4" if number > 3 else "G#4", 30 + sec * 3)
        bass.add(25, "bass", ["E2", "F2", "F#2", "G2", "G#2", "A2", "A#2", "B2", "C3", "C#3"][sec], 30 + sec * 3)
        bass.add(25)
        if number > 3:
            drums.add(25, "kick", vol=34 + sec * 3)
            drums.add(25, "kick" if number <= 6 else "hat", vol=30 + sec * 2)
        else:
            steps = 4 if number > 1 else 8
            for k in range(steps):
                width = 50 // steps + (1 if k < 50 % steps else 0)
                drums.add(width, "snare", vol=28 + (3 - number) * 12 + k)

    # Midnight: the bong, then one pickup note into Auld Lang Syne.
    marks["T_MIDNIGHT"] = mid = drums.time
    song = mid + 150
    lead.until(mid)
    lead.add(120, "bong", "E2", 64)
    bass.add(120, "bong", "B2", 40)
    arp.add(120, "bong", "E3", 30)
    drums.add(120, "boom", vol=64)
    for t in tracks:
        t.until(song - BEAT)
    lead.add(BEAT, "lead", "C4", 56)
    for t in tracks[1:]:
        t.until(song)
    marks["T_SONG"] = song

    loops = [len(t.events) for t in tracks]
    for text, chords, style, octave in ((VERSE, VERSE_CHORDS, 0, 0), (CHORUS, CHORUS_CHORDS, 0, 0),
                                        (BRIDGE, BRIDGE_CHORDS, 2, 0), (VERSE, VERSE_CHORDS, 1, 0),
                                        (CHORUS, CHORUS_CHORDS, 1, 0)):
        melody(lead, text, octave)
        backing(bass, arp, drums, chords, style)
        assert lead.time == bass.time == arp.time == drums.time, (lead.time, bass.time, arp.time, drums.time)
    marks["SONG_LENGTH"] = lead.time - song
    return tracks, loops, marks


def main():
    OUT.mkdir(exist_ok=True)
    tracks, loops, marks = build()

    s = "".join(f".equ {k},{v}\n" for k, v in marks.items())
    s += f".equ SFX_BOOM,{IDS['boom']}\n.equ SFX_CRACKLE,{IDS['crackle']}\n"
    (OUT / "audio.i").write_text(s)

    d = "| ptr, len, loop ptr, loop len, decay, sustain (16 bytes)\n\t.even\ninstruments:\n"
    for name, (data, looped, decay, sustain) in INSTR.items():
        lp = f"smp_{name}" if looped else "smp_silence"
        ll = len(data) // 2 if looped else 1
        d += f"\t.long smp_{name}\n\t.word {len(data) // 2}\n\t.long {lp}\n\t.word {ll},{decay},{sustain * 256}\n"
    for i, (track, loop) in enumerate(zip(tracks, loops)):
        d += f"track{i}:\n"
        for n, (ticks, per, inst, vol) in enumerate(track.events):
            if n == loop:
                d += f"track{i}_loop:\n"
            d += f"\t.word {ticks},{per}\n\t.byte {inst},{vol}\n"
        d += "\t.word 0\n"
    d += "smp_silence:\n\t.word 0,0\n"
    total = 0
    for name, (data, *_) in INSTR.items():
        (OUT / f"smp_{name}.bin").write_bytes(data)
        d += f"smp_{name}:\n\t.incbin \"smp_{name}.bin\"\n\t.even\n"
        total += len(data)
    (OUT / "music_data.i").write_text(d)
    print("samples:", total, "bytes;", marks)


if __name__ == "__main__":
    main()
