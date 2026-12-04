#!/usr/bin/env python3
"""Makes AquaKind's music and sound effects from scratch (no samples, no
copied tunes), so the team owns every sound.

Run from the repo root:   python3 Tools/make_sounds.py
It writes .m4a files into AquaKind/Sounds/ (Xcode bundles them by itself).
Needs only Python 3 and macOS's built-in `afconvert`.

Replace any track later with your own (e.g. made in GarageBand) by keeping
the same file name.
"""
import math
import os
import random
import struct
import subprocess
import tempfile
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "AquaKind", "Sounds")
TMP = tempfile.mkdtemp(prefix="aquakind-sounds-")

TABLE_SIZE = 4096
SINE = [math.sin(2 * math.pi * i / TABLE_SIZE) for i in range(TABLE_SIZE)]


def freq(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def add_tone(buf, start, midi, dur, vol, partials=((1, 1.0),), attack=0.005, decay=1.0):
    """Adds one note: a few sine partials with a soft attack and an
    exponential fade (like a marimba or music box)."""
    f0 = freq(midi)
    n0 = int(start * RATE)
    n = int(dur * RATE)
    a = max(1, int(attack * RATE))
    size = len(buf)
    for mult, amp in partials:
        step = f0 * mult * TABLE_SIZE / RATE
        phase = 0.0
        k = -1.0 / (decay * RATE / max(1.0, mult ** 0.6))
        for i in range(n):
            j = (n0 + i) % size  # wrap so loops are seamless
            env = (i / a if i < a else 1.0) * math.exp(k * i)
            buf[j] += vol * amp * env * SINE[int(phase) % TABLE_SIZE]
            phase += step


def add_noise(buf, start, dur, vol, attack=0.002, decay=0.05, seed=1, smooth=0.0):
    rnd = random.Random(seed)
    n0 = int(start * RATE)
    n = int(dur * RATE)
    a = max(1, int(attack * RATE))
    last = 0.0
    for i in range(n):
        j = n0 + i
        if j >= len(buf):
            break
        env = (i / a if i < a else 1.0) * math.exp(-i / (decay * RATE))
        v = rnd.uniform(-1, 1)
        last = smooth * last + (1 - smooth) * v
        buf[j] += vol * env * last


def add_sweep(buf, start, dur, f_from, f_to, vol, decay=0.1):
    n0 = int(start * RATE)
    n = int(dur * RATE)
    phase = 0.0
    for i in range(n):
        j = n0 + i
        if j >= len(buf):
            break
        t = i / n
        f = f_from * (f_to / f_from) ** t
        phase += f * TABLE_SIZE / RATE
        env = min(1.0, i / (0.004 * RATE)) * math.exp(-i / (decay * RATE))
        buf[j] += vol * env * SINE[int(phase) % TABLE_SIZE]


def echo(buf, delay, feedback, wrap=True):
    d = int(delay * RATE)
    size = len(buf)
    out = list(buf)
    for _ in range(2):  # two passes so the loop tail wraps round
        for i in range(size):
            src = i - d
            if src < 0:
                if not wrap:
                    continue
                src += size
            out[i] = buf[i] + feedback * out[src]
    return out


def write(name, buf, gain_db=-3.0):
    peak = max(1e-9, max(abs(x) for x in buf))
    g = 10 ** (gain_db / 20) / peak
    os.makedirs(TMP, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    wav_path = os.path.join(TMP, name + ".wav")
    with wave.open(wav_path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x * g)) * 32767)) for x in buf))
    m4a_path = os.path.join(OUT, name + ".m4a")
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "48000", wav_path, m4a_path], check=True)
    print("wrote", m4a_path)


# Instruments --------------------------------------------------------------

MARIMBA = ((1, 1.0), (4, 0.25), (10, 0.05))
MUSIC_BOX = ((1, 1.0), (2, 0.35), (3, 0.12), (5.4, 0.08))
PLUCK = ((1, 1.0), (2, 0.5), (3, 0.25))
SOFT = ((1, 1.0), (2, 0.15))

# Scales (semitones)
MAJOR = [0, 2, 4, 5, 7, 9, 11]
PENTA = [0, 2, 4, 7, 9]


def chord(root, kind):
    return [root, root + (4 if kind == "M" else 3), root + 7]


def melody(rnd, scale_notes, length, start_idx):
    """A gentle random walk on the scale: mostly steps, sometimes a leap."""
    idx = start_idx
    out = []
    for _ in range(length):
        r = rnd.random()
        idx += rnd.choice([-1, 1]) if r < 0.7 else rnd.choice([-2, 2, 3])
        idx = max(0, min(len(scale_notes) - 1, idx))
        out.append(scale_notes[idx])
    return out


def scale_range(tonic, steps, low, high):
    notes = []
    for octave in range(-2, 4):
        for s in steps:
            m = tonic + 12 * octave + s
            if low <= m <= high:
                notes.append(m)
    return sorted(notes)


# Tracks -------------------------------------------------------------------

def morning_reef():
    """Calm and bright: marimba arpeggios over I–vi–IV–V in C."""
    bpm, bars = 92, 24
    beat = 60 / bpm
    buf = [0.0] * int(bars * 4 * beat * RATE)
    rnd = random.Random(7)
    prog = [(60, "M"), (57, "m"), (53, "M"), (55, "M")]
    notes = scale_range(60, PENTA, 67, 86)
    motif_a = melody(rnd, notes, 8, 5)
    motif_b = melody(rnd, notes, 8, 7)
    form = [motif_a, motif_a, motif_b, motif_a]
    for bar in range(bars):
        root, kind = prog[bar % 4]
        t0 = bar * 4 * beat
        c = chord(root, kind)
        # bass
        add_tone(buf, t0, root - 12, 3.5 * beat, 0.30, SOFT, attack=0.02, decay=1.2)
        add_tone(buf, t0 + 2 * beat, root - 5, 1.8 * beat, 0.18, SOFT, attack=0.02, decay=0.8)
        # arpeggio
        for i, m in enumerate([c[0], c[1], c[2], c[1] + 12, c[2], c[1], c[0] + 12, c[2]]):
            add_tone(buf, t0 + i * beat / 2, m, 1.2, 0.16, MARIMBA, decay=0.35)
        # melody (rests every 4th bar)
        if bar % 8 != 7:
            phrase = form[(bar // 2) % 4]
            for i in range(4):
                m = phrase[(bar % 2) * 4 + i]
                if m % 12 in [(x % 12) for x in c] or i % 2 == 0:
                    add_tone(buf, t0 + i * beat, m, 1.6, 0.22, MARIMBA, decay=0.5)
    buf = echo(buf, beat * 0.75, 0.22)
    write("music_morning", buf)


def bubble_bounce():
    """Playful: bouncy plucks and a hopping bass in F."""
    bpm, bars = 118, 32
    beat = 60 / bpm
    buf = [0.0] * int(bars * 4 * beat * RATE)
    rnd = random.Random(21)
    prog = [(53, "M"), (58, "M"), (50, "m"), (60, "M")]
    notes = scale_range(65, MAJOR, 69, 89)
    motifs = [melody(rnd, notes, 8, 4), melody(rnd, notes, 8, 6), melody(rnd, notes, 8, 3)]
    for bar in range(bars):
        root, kind = prog[bar % 4]
        t0 = bar * 4 * beat
        c = chord(root, kind)
        for i in range(4):
            add_tone(buf, t0 + i * beat, (root - 12) + (7 if i % 2 else 0), 0.5, 0.28, PLUCK, decay=0.12)
        for i in [1, 3]:
            for m in c:
                add_tone(buf, t0 + i * beat + beat / 2, m + 12, 0.4, 0.07, PLUCK, decay=0.08)
        # tiny "tick" percussion
        for i in range(8):
            add_noise(buf, t0 + i * beat / 2, 0.03, 0.05 if i % 2 else 0.08, decay=0.01, seed=bar * 8 + i, smooth=0.3)
        phrase = motifs[[0, 0, 1, 0, 2, 2, 1, 0][(bar // 4) % 8]]
        rhythm = [0, 0.5, 1, 1.75, 2, 2.5, 3, 3.5]
        for i, r in enumerate(rhythm):
            if (bar + i) % 5 == 4:
                continue
            add_tone(buf, t0 + r * beat, phrase[i], 0.6, 0.2, PLUCK, decay=0.18)
    buf = echo(buf, beat * 0.5, 0.18)
    write("music_play", buf)


def moonlight_bowl():
    """Lullaby: a slow music box in 3/4 over soft chords in G."""
    bpm, bars = 66, 24
    beat = 60 / bpm
    buf = [0.0] * int(bars * 3 * beat * RATE)
    rnd = random.Random(3)
    prog = [(55, "M"), (52, "m"), (48, "M"), (50, "M")]
    notes = scale_range(67, PENTA, 74, 91)
    a = melody(rnd, notes, 6, 4)
    b = melody(rnd, notes, 6, 6)
    for bar in range(bars):
        root, kind = prog[(bar // 2) % 4]
        t0 = bar * 3 * beat
        c = chord(root, kind)
        if bar % 2 == 0:
            for m in c:
                add_tone(buf, t0, m - 12, 6 * beat, 0.08, SOFT, attack=0.4, decay=3.0)
        phrase = a if (bar // 4) % 2 == 0 else b
        for i in range(3):
            if bar % 4 == 3 and i > 0:
                continue
            add_tone(buf, t0 + i * beat, phrase[(bar % 2) * 3 + i], 2.5, 0.2, MUSIC_BOX, decay=0.9)
    buf = echo(buf, beat, 0.3)
    write("music_night", buf)


def coral_dance():
    """Swingy and fun: marimba off-beats over A minor, F, C, G."""
    bpm, bars = 104, 32
    beat = 60 / bpm
    buf = [0.0] * int(bars * 4 * beat * RATE)
    rnd = random.Random(42)
    prog = [(57, "m"), (53, "M"), (48, "M"), (55, "M")]
    notes = scale_range(57, [0, 3, 5, 7, 10], 69, 88)  # A minor pentatonic
    motifs = [melody(rnd, notes, 8, 4), melody(rnd, notes, 8, 6)]
    for bar in range(bars):
        root, kind = prog[bar % 4]
        t0 = bar * 4 * beat
        c = chord(root, kind)
        add_tone(buf, t0, root - 12, 1.2 * beat, 0.3, SOFT, attack=0.01, decay=0.5)
        add_tone(buf, t0 + 1.5 * beat, root - 12, 0.8 * beat, 0.22, SOFT, attack=0.01, decay=0.3)
        add_tone(buf, t0 + 2.5 * beat, root - 5, 0.8 * beat, 0.22, SOFT, attack=0.01, decay=0.3)
        for i in range(4):  # chords on the off-beats
            for m in c:
                add_tone(buf, t0 + (i + 0.5) * beat, m + 12, 0.5, 0.06, MARIMBA, decay=0.12)
        for i in range(8):
            add_noise(buf, t0 + i * beat / 2, 0.04, 0.09 if i % 2 else 0.05, decay=0.015, seed=bar * 9 + i, smooth=0.5)
        phrase = motifs[(bar // 4) % 2]
        for i, r in enumerate([0, 0.75, 1.5, 2, 2.75, 3.5]):
            if bar % 8 == 7 and i > 2:
                continue
            add_tone(buf, t0 + r * beat, phrase[i], 0.9, 0.2, MARIMBA, decay=0.3)
    buf = echo(buf, beat * 0.75, 0.2)
    write("music_coral", buf)


def sunny_splash():
    """Happy and quick: plucked G-major tune, hopping bass and claps."""
    bpm, bars = 132, 32
    beat = 60 / bpm
    buf = [0.0] * int(bars * 4 * beat * RATE)
    rnd = random.Random(99)
    prog = [(55, "M"), (60, "M"), (52, "m"), (50, "M")]
    notes = scale_range(67, PENTA, 71, 91)
    motifs = [melody(rnd, notes, 8, 5), melody(rnd, notes, 8, 3), melody(rnd, notes, 8, 7)]
    for bar in range(bars):
        root, kind = prog[(bar // 2) % 4]
        t0 = bar * 4 * beat
        c = chord(root, kind)
        for i in range(4):
            add_tone(buf, t0 + i * beat, root - 12 + (12 if i == 3 else 0), 0.45, 0.28, PLUCK, decay=0.1)
        for i in [1, 3]:  # claps
            add_noise(buf, t0 + i * beat, 0.08, 0.16, decay=0.03, seed=bar * 4 + i, smooth=0.1)
        for i in range(4):
            add_tone(buf, t0 + i * beat + beat / 2, c[i % 3] + 12, 0.35, 0.07, PLUCK, decay=0.08)
        phrase = motifs[[0, 1, 0, 2][(bar // 4) % 4]]
        for i in range(8):
            if (bar * 3 + i) % 7 == 6:
                continue
            add_tone(buf, t0 + i * beat / 2, phrase[i], 0.4, 0.18, MUSIC_BOX, decay=0.2)
    buf = echo(buf, beat * 0.5, 0.15)
    write("music_sunny", buf)


def ocean_lullaby():
    """Very gentle: slow waves of soft chords and a music box in D, 3/4."""
    bpm, bars = 72, 24
    beat = 60 / bpm
    buf = [0.0] * int(bars * 3 * beat * RATE)
    rnd = random.Random(5)
    prog = [(50, "M"), (54, "m"), (55, "M"), (57, "M")]
    notes = scale_range(62, PENTA, 74, 90)
    a = melody(rnd, notes, 6, 3)
    b = melody(rnd, notes, 6, 5)
    for bar in range(bars):
        root, kind = prog[(bar // 2) % 4]
        t0 = bar * 3 * beat
        c = chord(root, kind)
        if bar % 2 == 0:
            for m in c:
                add_tone(buf, t0, m - 12, 6 * beat, 0.07, SOFT, attack=0.6, decay=3.5)
        # a soft "wave" of noise every two bars
        if bar % 2 == 0:
            add_noise(buf, t0, 2.5 * beat, 0.03, attack=0.8, decay=1.2, seed=bar, smooth=0.97)
        phrase = a if (bar // 4) % 2 == 0 else b
        for i in range(3):
            if bar % 4 == 3 and i > 0:
                continue
            add_tone(buf, t0 + i * beat, phrase[(bar % 2) * 3 + i], 2.8, 0.17, MUSIC_BOX, decay=1.1)
    buf = echo(buf, beat, 0.32)
    write("music_ocean", buf)


def treasure_march():
    """A little adventure: a marching plucked bass and a bright tune in B-flat."""
    bpm, bars = 100, 32
    beat = 60 / bpm
    buf = [0.0] * int(bars * 4 * beat * RATE)
    rnd = random.Random(77)
    prog = [(58, "M"), (63, "M"), (53, "M"), (58, "M")]
    notes = scale_range(70, MAJOR, 70, 89)
    motifs = [melody(rnd, notes, 8, 3), melody(rnd, notes, 8, 5)]
    for bar in range(bars):
        root, kind = prog[bar % 4]
        t0 = bar * 4 * beat
        c = chord(root, kind)
        for i in range(4):  # marching bass: root, fifth
            add_tone(buf, t0 + i * beat, root - 24 + (7 if i % 2 else 0), 0.6, 0.3, PLUCK, decay=0.14)
            add_noise(buf, t0 + i * beat, 0.05, 0.1 if i % 2 == 0 else 0.06, decay=0.02, seed=bar * 5 + i, smooth=0.6)
        for m in c:
            add_tone(buf, t0, m, 2 * beat, 0.05, SOFT, attack=0.05, decay=1.0)
        phrase = motifs[(bar // 4) % 2]
        for i, r in enumerate([0, 0.5, 1, 2, 2.5, 3, 3.5, 3.75]):
            if bar % 4 == 3 and i > 3:
                continue
            add_tone(buf, t0 + r * beat, phrase[i], 0.7, 0.19, MARIMBA, decay=0.25)
    buf = echo(buf, beat * 0.5, 0.16)
    write("music_treasure", buf)


# Sound effects -------------------------------------------------------------

def sfx():
    def blank(seconds):
        return [0.0] * int(seconds * RATE)

    b = blank(0.35)  # a fingertip on glass
    add_tone(b, 0, 98, 0.3, 0.5, ((1, 1.0), (1.48, 0.6), (2.7, 0.3)), attack=0.001, decay=0.05)
    add_noise(b, 0, 0.02, 0.3, decay=0.004, seed=2)
    write("sfx_glass", b, -6)

    b = blank(0.25)  # a bubble
    add_sweep(b, 0, 0.18, 320, 1100, 0.6, decay=0.07)
    write("sfx_bubble", b, -8)

    b = blank(0.6)  # food jar shake
    for i in range(4):
        add_noise(b, i * 0.12, 0.1, 0.5, decay=0.03, seed=10 + i, smooth=0.1)
    write("sfx_shake", b, -8)

    b = blank(0.35)  # chomp
    add_sweep(b, 0, 0.08, 260, 120, 0.7, decay=0.04)
    add_sweep(b, 0.12, 0.08, 240, 110, 0.6, decay=0.04)
    write("sfx_chomp", b, -6)

    b = blank(1.0)  # sparkle (reward)
    for i, m in enumerate([84, 88, 91, 96]):
        add_tone(b, i * 0.07, m, 0.8, 0.3, MUSIC_BOX, decay=0.25)
    write("sfx_sparkle", b, -6)

    b = blank(0.7)  # whoosh (trick)
    n = int(0.6 * RATE)
    rnd = random.Random(5)
    last = 0.0
    for i in range(n):
        env = math.sin(math.pi * i / n) ** 2
        last = 0.85 * last + 0.15 * rnd.uniform(-1, 1)
        b[i] += 0.8 * env * last
    write("sfx_whoosh", b, -8)

    b = blank(0.6)  # grumpy "hmph"
    add_sweep(b, 0, 0.45, 220, 140, 0.6, decay=0.25)
    add_noise(b, 0, 0.3, 0.25, decay=0.12, seed=9, smooth=0.6)
    write("sfx_grumpy", b, -6)

    b = blank(1.4)  # yay (Good Day, chapter)
    for i, m in enumerate([72, 76, 79, 84]):
        add_tone(b, i * 0.11, m, 1.2, 0.3, MARIMBA, decay=0.4)
    add_tone(b, 0.45, 88, 1.0, 0.25, MUSIC_BOX, decay=0.5)
    write("sfx_yay", b, -4)

    b = blank(0.4)  # camera click
    add_noise(b, 0, 0.05, 0.6, decay=0.01, seed=4)
    add_noise(b, 0.09, 0.05, 0.5, decay=0.012, seed=5)
    write("sfx_camera", b, -6)


if __name__ == "__main__":
    import sys
    if "--new-only" in sys.argv:
        # Just the extra tunes (leaves the existing files alone).
        coral_dance()
        sunny_splash()
        ocean_lullaby()
        treasure_march()
    else:
        sfx()
        morning_reef()
        bubble_bounce()
        moonlight_bowl()
        coral_dance()
        sunny_splash()
        ocean_lullaby()
        treasure_march()
