#!/usr/bin/env python3
"""Brasil Blast car radio and tapes (2026-12-05): every song, jingle and spot on the dial.

All original. Fictional bands, songs and stations; no real songs, stations or brands. The music
is composed here as note events by four little arrangers (Black Rio soul/funk, samba de
gafieira, MPB/bossa and station jingles) and rendered through the General MIDI SoundFont the
score uses (GeneralUser GS, free for commercial music). Voices are temporary: Piper TTS with the
pt-BR "edresson" voice (CC BY 4.0, TTS-Portuguese-Corpus by Edresson Casanova), meant to be
replaced by real locutores reading tools/radio_vo_script.md.

Run:  python3 tools/make_radio.py [~/sf/GeneralUser-GS.sf2] [--only id,id] [--no-vo]
Needs numpy, tinysoundfont, ffmpeg; piper-tts + ~/piper/pt-br-edresson-low.onnx for voices.
Out:  audio/radio/<id>.ogg (songs, jingles), audio/radio/vo_<id>.ogg (voices), and
      data/radio/manifest.json (durations) that core/car_radio.gd reads."""
import json, os, subprocess, sys
import numpy as np
import tinysoundfont

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "audio", "radio")
MANIFEST = os.path.join(HERE, "..", "data", "radio", "manifest.json")
ARGS = [a for a in sys.argv[1:] if not a.startswith("--")]
SF2 = ARGS[0] if ARGS else os.path.expanduser("~/sf/GeneralUser-GS.sf2")
ONLY = []
for a in sys.argv[1:]:
    if a.startswith("--only="):
        ONLY = a[7:].split(",")
NO_VO = "--no-vo" in sys.argv
PIPER = os.path.expanduser("~/piper/pt-br-edresson-low.onnx")

QUAL = {
    "": [0, 4, 7], "M": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "maj7": [0, 4, 7, 11],
    "m9": [0, 3, 7, 10, 14], "9": [0, 4, 7, 10, 14], "13": [0, 4, 10, 14, 21], "7#9": [0, 4, 10, 15], "maj9": [0, 4, 7, 11, 14],
    "6": [0, 4, 7, 9], "m6": [0, 3, 7, 9], "6/9": [0, 4, 9, 14], "m7b5": [0, 3, 6, 10], "dim7": [0, 3, 6, 9],
    "7b9": [0, 4, 10, 13], "m11": [0, 3, 7, 10, 14, 17], "maj7#11": [0, 4, 7, 11, 18], "7sus": [0, 5, 7, 10],
}
NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7,
        "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
MAJOR = [0, 2, 4, 5, 7, 9, 11]
DORIAN = [0, 2, 3, 5, 7, 9, 10]
MINOR_PENTA = [0, 3, 5, 7, 10]


def chord(sym):
    for n in sorted(NOTE, key=len, reverse=True):
        if sym.startswith(n):
            return NOTE[n], QUAL[sym[len(n):]]
    raise ValueError(sym)


def voicing(root, ints, around=62):
    notes = [root + i for i in ints]
    while notes[0] + 12 <= around - 4:
        notes = [n + 12 for n in notes]
    while notes[0] > around + 3:
        notes = [n - 12 for n in notes]
    return notes


class Score:
    def __init__(self, bpm, swing, seed):
        self.ev = []
        self.rng = np.random.default_rng(seed)
        self.beat = 60.0 / bpm
        self.swing = swing

    def t(self, bar, step):
        eighth = self.beat / 2.0
        return bar * 4 * self.beat + (step // 2) * eighth + (step % 2) * eighth * self.swing

    def note(self, t, ch, key, vel, dur, human=0.006):
        t = max(0.0, t + self.rng.normal(0, human))
        vel = int(np.clip(vel + self.rng.normal(0, 5), 1, 127))
        key = int(np.clip(key, 0, 127))
        self.ev.append((t, 1, "on", ch, key, vel))
        self.ev.append((t + max(dur, 0.02), 0, "off", ch, key, 0))

    def bend(self, t, ch, value):
        self.ev.append((t, 2, "bend", ch, int(value), 0))


def form_bars(form, sizes):
    out, bar = [], 0
    for part in form:
        out.append((part, bar, sizes[part]))
        bar += sizes[part]
    return out, bar


# ---------------------------------------------------------------- melody

def make_motif(rng, steps=32, density=0.38, must=(0, 6, 16)):
    rhythm = sorted(set([i for i in range(steps) if rng.random() < density] + list(must)))
    contour, d = [], 0
    for _ in rhythm:
        d += int(rng.choice([-2, -1, -1, 0, 1, 1, 2, 3, -3]))
        d = int(np.clip(d, -4, 6))
        contour.append(d)
    return list(zip(rhythm, contour))


def vary(rng, motif, amount=0.3):
    out = []
    for i, d in motif:
        if rng.random() < amount:
            d += int(rng.choice([-1, 1, 2, -2]))
        out.append((i, d))
    return out


def snap(key, root, ints, strong):
    """On strong steps pull the note to the nearest chord tone."""
    if not strong:
        return key
    tones = [(root + i) % 12 for i in ints[:4]]
    best = min(range(-2, 3), key=lambda o: (0 if (key + o) % 12 in tones else 1, abs(o)))
    return key + best


def play_melody(s, ch, motif, bar, chords_2, scale, tonic, base, vel, dur_steps=1.8, legato=False):
    """Two bars of melody: motif steps 0..31 over bars `bar`, `bar+1` with chords_2[0|1]."""
    six = s.beat / 4.0
    pts = sorted(motif)
    for k, (i, d) in enumerate(pts):
        b = bar + i // 16
        root, ints = chord(chords_2[i // 16])
        deg = d % len(scale)
        octv = d // len(scale)
        key = base + tonic + scale[deg] + 12 * octv
        key = snap(key, root, ints, i % 4 == 0)
        if legato and k + 1 < len(pts):
            dur = six * max(1.0, pts[k + 1][0] - i) * 0.95
        else:
            dur = six * dur_steps
        s.note(s.t(b, i % 16), ch, key, vel + (8 if i % 8 == 0 else 0), dur, 0.01)


# ---------------------------------------------------------------- soul / funk (Black Rio)

def arrange_soul(c):
    s = Score(c["bpm"], c.get("swing", 0.55), c["seed"])
    BASS, CLAV, KEYS, BRASS, GTR, PAD, LEAD, DR = 0, 1, 2, 3, 4, 5, 6, 9
    sizes = {"intro": 4, "A": 8, "B": 8, "C": 8, "outro": 4}
    secs, total = form_bars(c["form"], sizes)
    motif_a = make_motif(s.rng, density=c.get("density", 0.34))
    motif_b = make_motif(s.rng, density=c.get("density", 0.34) + 0.08, must=(0, 4, 16, 20))
    tonic = NOTE[c["key"]]
    scale = DORIAN if c.get("minor", True) else MAJOR
    for part, b0, n in secs:
        prog = c["prog_b"] if part in ("B", "C") else c["prog"]
        for k in range(n):
            b = b0 + k
            sym = prog[k % len(prog)] if part not in ("intro", "outro") else prog[0]
            root, ints = chord(sym)
            last = k == n - 1
            six = s.beat / 4.0
            if part == "outro" and k == n - 1:
                for n_ in voicing(root, ints, 60):
                    s.note(s.t(b, 0), KEYS, n_, 80, s.beat * 4)
                    s.note(s.t(b, 0), BRASS, n_ + 12, 96, s.beat * 3)
                s.note(s.t(b, 0), BASS, 28 + (root - 4) % 12, 110, s.beat * 4)
                s.note(s.t(b, 0), DR, 49, 110, 2.0)
                s.note(s.t(b, 0), DR, 36, 120, 0.2)
                continue
            # Drums.
            for i, ch in enumerate(c["kick"]):
                if ch == "x":
                    s.note(s.t(b, i), DR, 36, 110 if i % 4 == 0 else 94, 0.1, 0.003)
            for i, ch in enumerate(c["snare"]):
                if part == "intro" and k < 2:
                    break
                if ch == "X":
                    s.note(s.t(b, i), DR, 38, 110, 0.1, 0.004)
                elif ch == "g":
                    s.note(s.t(b, i), DR, 38, 32, 0.05, 0.006)
            for i, ch in enumerate(c["hat"]):
                if ch in "xX":
                    s.note(s.t(b, i), DR, 42, (90 if ch == "X" else 60) + (12 if i % 4 == 0 else 0), 0.05, 0.004)
                elif ch == "o":
                    s.note(s.t(b, i), DR, 46, 76, 0.2)
            for i in range(0, 16, 2):
                s.note(s.t(b, i), DR, 70, 40 + 12 * (i % 4 == 0), 0.05)
            if c.get("conga") and part != "intro":
                for i, ch in enumerate("x..x..x.x.x..x.."):
                    if ch == "x":
                        s.note(s.t(b, i), DR, 63 if i % 3 else 64, 70, 0.08)
            if k == 0 and part in ("A", "B", "C"):
                s.note(s.t(b, 0), DR, 49, 96, 1.0)
            if last and part in ("A", "B", "C"):
                for i, tom in zip(range(12, 16), [50, 50, 47, 45]):
                    s.note(s.t(b, i), DR, tom, 100, 0.1)
            # Bass.
            pat = c["bass_b"] if part in ("B", "C") else c["bass"]
            br = 28 + (root - 4) % 12
            for i, ch in enumerate(pat):
                if ch == ".":
                    continue
                key = {"R": br, "5": br + 7, "o": br + 12, "b": br + 10, "3": br + (3 if 3 in ints else 4), "-": br}[ch]
                if ch == "o":
                    s.bend(s.t(b, i), BASS, 8192 - 2600)
                    s.bend(s.t(b, i) + six * 0.5, BASS, 8192)
                s.note(s.t(b, i), BASS, key, 104 if i == 0 else (40 if ch == "-" else 90), six * (1.6 if ch != "-" else 0.4), 0.004)
            if part == "intro" and k < 2:
                continue
            # Keys, clav, guitar.
            v = voicing(root, ints, 62)
            for i in (0, 3, 6, 10):
                if s.rng.random() < (0.9 if i in (0, 6) else 0.45):
                    for n_ in v[:4]:
                        s.note(s.t(b, i), KEYS, n_, 66 if i == 0 else 54, six * (3 if i == 6 else 1.6), 0.008)
            for i, ch in enumerate(c.get("clav", "")):
                if ch == "x":
                    for n_ in voicing(root, [ints[1], ints[-1] if len(ints) > 3 else ints[2]], 67):
                        s.note(s.t(b, i), CLAV, n_, 80 if i % 4 == 0 else 62, six * 0.6, 0.004)
            for i, ch in enumerate(c.get("gtr", "")):
                if ch == "x":
                    for n_ in voicing(root, ints[1:4], 64):
                        s.note(s.t(b, i), GTR, n_, 76, six * 0.5, 0.004)
            if c.get("strings") and part in ("B", "C"):
                for n_ in voicing(root, ints[:4], 67):
                    s.note(s.t(b, 0), PAD, n_, 52, s.beat * 3.9, 0.0)
            # Horn stabs.
            if part in ("B", "C") or k % 4 == 3:
                for i in ((6, 12) if part in ("B", "C") else (12, 14)):
                    for n_ in voicing(root, ints[1:4], 70):
                        s.note(s.t(b, i), BRASS, n_, 104, six * 1.3, 0.004)
            # The tune: lead in A, horns in B, lead again in C with more notes.
            if part in ("A", "B", "C") and k % 2 == 0:
                nxt = prog[(k + 1) % len(prog)]
                m = motif_a if part == "A" else motif_b
                if k in (4, ):
                    m = vary(s.rng, m, 0.4)
                if part == "C":
                    m = vary(s.rng, m, 0.25)
                ch_ = LEAD if part != "B" else BRASS
                base = c.get("lead_base", 60) + (12 if ch_ == BRASS else 0)
                play_melody(s, ch_, m, b, [sym, nxt], scale, tonic, base, 92, legato=c.get("legato", False))
    progs = {BASS: 36 if c.get("slap") else 33, CLAV: 7, KEYS: c.get("keys", 4), BRASS: 61, GTR: 28,
             PAD: 49, LEAD: c["lead"], DR: None}
    return s, total * 4 * s.beat, progs, c.get("kit", 0)


# ---------------------------------------------------------------- samba (gafieira)

def arrange_samba(c):
    s = Score(c["bpm"], c.get("swing", 0.53), c["seed"])
    BASS, CAVACO, VIOLAO, BRASS, LEAD, LEAD2, PAD, DR = 0, 1, 2, 3, 4, 5, 6, 9
    sizes = {"intro": 4, "A": 8, "B": 8, "C": 8, "outro": 4}
    secs, total = form_bars(c["form"], sizes)
    motif_a = make_motif(s.rng, density=0.42, must=(0, 3, 8, 16, 19))
    motif_b = make_motif(s.rng, density=0.48, must=(0, 2, 6, 16, 22))
    tonic = NOTE[c["key"]]
    scale = MAJOR if not c.get("minor") else [0, 2, 3, 5, 7, 8, 11]
    six = s.beat / 4.0
    for part, b0, n in secs:
        prog = c["prog_b"] if part in ("B", "C") else c["prog"]
        for k in range(n):
            b = b0 + k
            sym = prog[k % len(prog)] if part not in ("intro", "outro") else prog[0]
            root, ints = chord(sym)
            if part == "outro" and k == n - 1:
                for n_ in voicing(root, ints, 64):
                    s.note(s.t(b, 0), CAVACO, n_ + 12, 90, s.beat * 2)
                    s.note(s.t(b, 0), BRASS, n_ + 12, 96, s.beat * 3)
                s.note(s.t(b, 0), DR, 41, 120, 0.6)
                s.note(s.t(b, 0), DR, 49, 100, 2.0)
                continue
            # Bateria: surdo marks the second beat of each 2/4, tamborim teleco-teco, pandeiro, ganzá, agogô.
            for i in (0, 8):
                s.note(s.t(b, i), DR, 43, 58, 0.2, 0.003)
            for i in (4, 12):
                s.note(s.t(b, i), DR, 41, 116, 0.3, 0.003)
            if k % 2 == 1:
                s.note(s.t(b, 14), DR, 41, 70, 0.1)
            for i, ch in enumerate(c.get("tamb", "x.x..x.x.x..x.x.")):
                if ch == "x":
                    s.note(s.t(b, i), DR, 65, 76 if i % 4 == 0 else 62, 0.05, 0.003)
            for i in range(16):
                s.note(s.t(b, i), DR, 54, 74 if i % 4 == 3 else 42, 0.05, 0.003)
                s.note(s.t(b, i), DR, 70, 46 if i % 2 == 0 else 30, 0.04, 0.003)
            if part != "intro":
                for i, ch in enumerate("h.l.h.hlh.l.h.hl"):
                    if ch != ".":
                        s.note(s.t(b, i), DR, 67 if ch == "h" else 68, 60, 0.08)
                for i, ch in enumerate("x.gx.gx.x.gx.gxg"):
                    if ch == "x":
                        s.note(s.t(b, i), DR, 38, 64, 0.05)
                    elif ch == "g":
                        s.note(s.t(b, i), DR, 38, 26, 0.04)
            if c.get("cuica") and k % 4 == 1 and part != "intro":
                for i, nt in ((2, 79), (6, 78), (10, 79), (11, 78)):
                    s.note(s.t(b, i), DR, nt, 78, 0.18)
            if k == 0 and part in ("A", "B", "C"):
                s.note(s.t(b, 0), DR, 49, 90, 1.0)
            # Seven-string guitar: bass on the beat, a baixaria run into the next chord every other bar.
            br = 40 + (root - 4) % 12
            for i in (0, 8):
                s.note(s.t(b, i), VIOLAO, br, 94, six * 3.5)
            s.note(s.t(b, 4), VIOLAO, br + 7, 80, six * 3.5)
            if k % 2 == 1:
                nroot, _ = chord(prog[(k + 1) % len(prog)])
                target = 40 + (nroot - 4) % 12
                run = [target + d for d in (7, 5, 4, 2)] if target + 7 < br + 9 else [target - d for d in (5, 4, 2, 1)]
                for j, nn in enumerate(run):
                    s.note(s.t(b, 12 + j), VIOLAO, nn, 84, six * 0.9)
            else:
                s.note(s.t(b, 12), VIOLAO, br + 7, 80, six * 3.5)
            s.note(s.t(b, 0), BASS, br - 12, 70, six * 3)
            s.note(s.t(b, 8), BASS, br - 12 + 7, 64, six * 3)
            if part == "intro" and k < 2:
                continue
            # Cavaquinho: short strummed chords on the partido-alto pattern.
            for i, ch in enumerate(c.get("cav", "x.xx.x.xx.x.x.xx")):
                if ch == "x":
                    for n_ in voicing(root, ints[:4], 69):
                        s.note(s.t(b, i), CAVACO, n_, 80 if i % 4 == 0 else 64, six * 0.55, 0.003)
            if part in ("B", "C") and k % 2 == 1:
                for i in (6, 10):
                    for n_ in voicing(root, ints[1:4], 70):
                        s.note(s.t(b, i), BRASS, n_, 100, six * 1.2, 0.004)
            if c.get("pad") and part == "B":
                for n_ in voicing(root, ints[:4], 64):
                    s.note(s.t(b, 0), PAD, n_, 44, s.beat * 3.9, 0.0)
            # The tune: lead (A), second voice (B), both an octave apart in C.
            if part in ("A", "B", "C") and k % 2 == 0:
                nxt = prog[(k + 1) % len(prog)]
                m = motif_a if part == "A" else motif_b
                if k == 4:
                    m = vary(s.rng, m, 0.35)
                chans = [LEAD] if part == "A" else ([LEAD2] if part == "B" else [LEAD, LEAD2])
                for j, chn in enumerate(chans):
                    base = c.get("lead_base", 60) - (12 if chn == LEAD2 and c.get("low2") else 0)
                    play_melody(s, chn, m, b, [sym, nxt], scale, tonic, base, 90 - 6 * j, legato=True)
    progs = {BASS: 32, CAVACO: c.get("cav_prog", 25), VIOLAO: 24, BRASS: 61, LEAD: c["lead"], LEAD2: c["lead2"], PAD: 48}
    return s, total * 4 * s.beat, progs, 0


# ---------------------------------------------------------------- MPB / bossa

def arrange_bossa(c):
    s = Score(c["bpm"], c.get("swing", 0.5), c["seed"])
    BASS, GTR, KEYS, PAD, LEAD, LEAD2, DR = 0, 1, 2, 3, 4, 5, 9
    sizes = {"intro": 2, "A": 8, "B": 8, "C": 8, "outro": 2}
    secs, total = form_bars(c["form"], sizes)
    motif_a = make_motif(s.rng, density=0.24, must=(0, 6, 10, 16))
    motif_b = make_motif(s.rng, density=0.30, must=(0, 3, 16, 24))
    tonic = NOTE[c["key"]]
    scale = MAJOR if not c.get("minor") else DORIAN
    six = s.beat / 4.0
    gpat = [0, 3, 6, 10, 12, 16, 19, 22, 26, 28]
    for part, b0, n in secs:
        prog = c["prog_b"] if part in ("B", "C") else c["prog"]
        for k in range(n):
            b = b0 + k
            sym = prog[k % len(prog)] if part not in ("intro", "outro") else prog[0]
            root, ints = chord(sym)
            if part == "outro" and k == n - 1:
                for n_ in voicing(root, ints, 60):
                    s.note(s.t(b, 0), GTR, n_, 70, s.beat * 4)
                    s.note(s.t(b, 0), PAD, n_ + 12, 50, s.beat * 4)
                s.note(s.t(b, 0), BASS, 28 + (root - 4) % 12, 90, s.beat * 4)
                continue
            # Brushes: a swish on every sixteenth, rim on the bossa clave.
            for i in range(16):
                s.note(s.t(b, i), DR, 38, 30 if i % 4 else 44, 0.05, 0.004)
            for i in ((0, 3, 6, 10, 12) if k % 2 == 0 else (2, 6, 10)):
                s.note(s.t(b, i), DR, 37, 70, 0.05)
            s.note(s.t(b, 0), DR, 36, 64, 0.1)
            s.note(s.t(b, 8), DR, 36, 54, 0.1)
            # Upright bass: root and fifth, a little anticipation into the next bar.
            br = 28 + (root - 4) % 12
            s.note(s.t(b, 0), BASS, br, 92, six * 6)
            s.note(s.t(b, 8), BASS, br + 7, 84, six * 5)
            if k % 2 == 1:
                nroot, _ = chord(prog[(k + 1) % len(prog)])
                s.note(s.t(b, 14), BASS, 28 + (nroot - 4) % 12, 70, six * 2)
            # Nylon guitar: thumb on the beat, fingers on the syncopated bossa pattern.
            v = voicing(root, ints[1:5] if len(ints) > 4 else ints[1:], 60)
            for i in (0, 4, 8, 12):
                s.note(s.t(b, i), GTR, 40 + (root - 4) % 12 + (7 if i in (4, 12) else 0), 70, six * 3)
            for i in gpat:
                if (k % 2) * 16 <= i < (k % 2) * 16 + 16:
                    for n_ in v:
                        s.note(s.t(b, i % 16), GTR, n_, 62, six * 1.6, 0.004)
            if part == "intro":
                continue
            if c.get("keys") and k % 2 == 0:
                for n_ in voicing(root, ints, 64):
                    s.note(s.t(b, 2), KEYS, n_, 50, s.beat * 2.5, 0.01)
            if part in ("B", "C"):
                for n_ in voicing(root, ints[:4], 67):
                    s.note(s.t(b, 0), PAD, n_, 46, s.beat * 3.9, 0.0)
            if part in ("A", "B", "C") and k % 2 == 0:
                nxt = prog[(k + 1) % len(prog)]
                m = motif_a if part != "B" else motif_b
                if part == "C":
                    m = vary(s.rng, m, 0.3)
                chn = LEAD if part != "B" else LEAD2
                play_melody(s, chn, m, b, [sym, nxt], scale, tonic, c.get("lead_base", 64), 84, legato=True)
    progs = {BASS: 32, GTR: 24, KEYS: c.get("keys_prog", 4), PAD: c.get("pad", 49), LEAD: c["lead"], LEAD2: c["lead2"]}
    return s, total * 4 * s.beat, progs, 40


# ---------------------------------------------------------------- jingles

def arrange_jingle(c):
    """A station ID or a spot bed: a short fanfare in the station's style."""
    s = Score(c["bpm"], 0.52, c["seed"])
    BASS, KEYS, BRASS, LEAD, DR = 0, 1, 2, 3, 9
    six = s.beat / 4.0
    root0 = NOTE[c["key"]]
    bars = c.get("bars", 2)
    for b in range(bars):
        sym = c["prog"][b % len(c["prog"])]
        root, ints = chord(sym)
        last = b == bars - 1
        if c["style"] == "samba":
            for i in (4, 12):
                s.note(s.t(b, i), DR, 41, 110, 0.3)
            for i in range(16):
                s.note(s.t(b, i), DR, 54, 70 if i % 4 == 3 else 40, 0.05)
            for i, ch in enumerate("x.x..x.x.x..x.x."):
                if ch == "x":
                    s.note(s.t(b, i), DR, 65, 70, 0.05)
        elif c["style"] == "news":
            for i in range(0, 16, 2):
                s.note(s.t(b, i), DR, 42, 70, 0.05)
            s.note(s.t(b, 0), DR, 36, 110, 0.1)
            s.note(s.t(b, 0), DR, 49, 90, 1.0)
        else:
            for i, ch in enumerate("x.....x.x.......".replace(".", ".")):
                if ch == "x":
                    s.note(s.t(b, i), DR, 36, 110, 0.1)
            for i in (4, 12):
                s.note(s.t(b, i), DR, 38, 106, 0.1)
            for i in range(0, 16, 2):
                s.note(s.t(b, i), DR, 42, 70, 0.05)
        s.note(s.t(b, 0), BASS, 28 + (root - 4) % 12, 100, s.beat * (4 if last else 1.5))
        if not last:
            s.note(s.t(b, 10), BASS, 28 + (root - 4) % 12 + 7, 90, six * 2)
        # The hook: a rising arpeggio on the chord, landing on a held stab.
        v = voicing(root, ints, 67)
        for j, n_ in enumerate(v[:4] if not last else v[:1]):
            s.note(s.t(b, j * 2), LEAD, n_ + 12, 100, six * 1.8)
        for n_ in v:
            s.note(s.t(b, 12 if not last else 0), BRASS, n_, 108, six * (2 if not last else 10))
            s.note(s.t(b, 12 if not last else 0), KEYS, n_ - 12, 70, six * (2 if not last else 12))
        if last:
            s.note(s.t(b, 0), DR, 49, 110, 2.0)
    progs = {BASS: 33, KEYS: 4, BRASS: 61, LEAD: c.get("lead", 56)}
    return s, bars * 4 * s.beat + 1.5, progs, 0


# ---------------------------------------------------------------- render

def render(item, sf2):
    style = item["style"]
    arr = arrange_jingle if item["id"].startswith("j_") else {"soul": arrange_soul, "samba": arrange_samba, "bossa": arrange_bossa}[style]
    s, length, progs, kit = arr(item)
    syn = tinysoundfont.Synth(samplerate=SR, gain=-4)
    sf = syn.sfload(sf2)
    for ch, prog in progs.items():
        if prog is not None and ch != 9:
            syn.program_select(ch, sf, 0, prog)
    syn.program_select(9, sf, 128, kit, True)
    syn.pitchbend_range(0, 2.0)
    tail = 3.5
    total = int((length + tail) * SR)
    out = np.zeros((total, 2), dtype=np.float32)
    pos = 0
    for t, _o, kind, ch, a, b in sorted(s.ev, key=lambda e: (e[0], e[1])):
        at = min(total, int(t * SR))
        if at > pos:
            out[pos:at] = np.frombuffer(syn.generate(at - pos), dtype=np.float32).reshape(-1, 2)
            pos = at
        if kind == "on":
            syn.noteon(ch, a, b)
        elif kind == "off":
            syn.noteoff(ch, a)
        else:
            syn.pitchbend(ch, a)
    if pos < total:
        out[pos:] = np.frombuffer(syn.generate(total - pos), dtype=np.float32).reshape(-1, 2)
    raw = f"/tmp/bbr_{item['id']}.f32"
    out.astype(np.float32).tofile(raw)
    dst = os.path.join(OUT, item["id"] + ".ogg")
    dur = total / SR
    room = {"soul": "aecho=0.9:0.5:29|47|83:0.22|0.15|0.10", "samba": "aecho=0.9:0.55:37|61|97:0.25|0.18|0.12",
            "bossa": "aecho=0.88:0.6:43|79|131:0.28|0.2|0.14"}.get(style, "aecho=0.9:0.5:31|53:0.2|0.12")
    # 70s records: a little tape-ish top end roll-off and glue.
    flt = (room + ",lowpass=f=14500,acompressor=threshold=-18dB:ratio=2.5:attack=15:release=180,"
           f"afade=t=out:st={dur - 2.5:.2f}:d=2.5,loudnorm=I=-16:TP=-1.5:LRA=9")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", raw,
                    "-af", flt, "-ar", str(SR), "-c:a", "libvorbis", "-q:a", "4", dst], check=True)
    os.remove(raw)
    print(f"{item['id']}.ogg {dur:.1f}s ({len(s.ev)//2} notes)")
    return round(dur, 2)


def voice(vid, text, kind):
    """Temporary voice: Piper TTS, then shaped like a 70s FM/AM announcer (tight, bright, compressed)."""
    wav = f"/tmp/bbv_{vid}.wav"
    take = os.path.join(HERE, "vo_takes", vid + ".wav")
    if os.path.exists(take):
        # A real locutor's take (tools/radio_vo_script.md) replaces the temporary TTS line.
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", take, "-ac", "1", wav], check=True)
    p = subprocess.run(["true"]) if os.path.exists(take) else subprocess.run([sys.executable, "-m", "piper", "-m", PIPER, "-f", wav, "--length-scale", "0.92"],
                       input=text.encode("utf-8"), capture_output=True)
    if p.returncode != 0 or not os.path.exists(wav):
        print("VO failed", vid, p.stderr.decode()[-300:])
        return 0.0
    band = "highpass=f=320,lowpass=f=3400" if kind == "am" else "highpass=f=110,lowpass=f=7200"
    flt = (f"{band},acompressor=threshold=-22dB:ratio=5:attack=4:release=90:makeup=6,"
           "aecho=0.8:0.3:23:0.12,loudnorm=I=-15:TP=-1.5:LRA=6")
    dst = os.path.join(OUT, f"vo_{vid}.ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-af", flt, "-ar", "22050", "-ac", "1",
                    "-c:a", "libvorbis", "-q:a", "3", dst], check=True)
    os.remove(wav)
    d = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", dst],
                             capture_output=True, text=True).stdout.strip() or 0)
    print(f"vo_{vid}.ogg {d:.1f}s")
    return round(d, 2)


if __name__ == "__main__":
    sys.path.insert(0, HERE)
    import radio_content as RC
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(os.path.dirname(MANIFEST), exist_ok=True)
    man = {"songs": {}, "voices": {}}
    if os.path.exists(MANIFEST):
        man = json.load(open(MANIFEST))
    for item in RC.SONGS + RC.JINGLES:
        if ONLY and item["id"] not in ONLY:
            continue
        man["songs"][item["id"]] = render(item, SF2)
    if not NO_VO and os.path.exists(PIPER):
        for vid, (kind, text) in RC.VOICES.items():
            if ONLY and vid not in ONLY:
                continue
            man["voices"][vid] = voice(vid, text, kind)
    # Everything the game needs to build the dial: song titles, tapes, stations, subtitles.
    man["meta"] = {x["id"]: {"title": x["title"], "artist": x["artist"], "tape": x["tape"], "style": x["style"]} for x in RC.SONGS}
    man["text"] = {k: v[1] for k, v in RC.VOICES.items()}
    man["stations"] = RC.STATIONS
    man["tapes"] = RC.TAPES
    json.dump(man, open(MANIFEST, "w"), indent=1, ensure_ascii=False, sort_keys=True)
    print("manifest:", len(man["songs"]), "songs/jingles,", len(man["voices"]), "voices")
