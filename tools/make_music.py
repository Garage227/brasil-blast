#!/usr/bin/env python3
"""Brasil Blast score: six original 70s Rio soul-funk cues, composed here as note events and
rendered offline through a General MIDI SoundFont, the way a late-90s Sound Blaster AWE card
played game music (clavinet, Rhodes, slap bass, brass section, muted guitar, kit, tamborim, cuíca).

Run:  python3 tools/make_music.py /path/to/GeneralUser-GS.sf2      (needs numpy, tinysoundfont, ffmpeg)
Bank: GeneralUser GS by S. Christian Collins (free for music creation, private or commercial).
Out:  audio/music_<cue>.ogg, 44.1 kHz stereo Vorbis, loop-ready (the tail is folded into the head).
Everything here is original: progressions, grooves and riffs are generated from the tables below."""
import os, subprocess, sys
import numpy as np
import tinysoundfont

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
SF2 = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/sf/GeneralUser-GS.sf2")
ONLY = sys.argv[2:]
## Intensity stems (feel pass Phase 3): BB_STEM=calm renders the same cue without brass, lead and
## the dirty guitar, and with the snare/hats pulled back, to music_<cue>_calm.ogg. The game plays
## both in sync and crossfades on combat heat. Same seed, same events, so they line up.
STEM = os.environ.get("BB_STEM", "")

# Channels and General MIDI programs.
BASS, CLAV, KEYS, BRASS, GTR, PAD, LEAD, DRUMS = 0, 1, 2, 3, 4, 5, 6, 9
KICK, SIDE, SNARE, HAT, PEDAL, OPENHAT, CRASH, RIDE, TAMB = 36, 37, 38, 42, 44, 46, 49, 51, 54
COWBELL, TIMB_HI, TIMB_LO, AGOGO_HI, AGOGO_LO, CABASA, SHAKER = 56, 65, 66, 67, 68, 69, 70
CUICA_MUTE, CUICA_OPEN, CONGA_MUTE, CONGA_OPEN, CONGA_LO, TOM_LO, TOM_MID, TOM_HI = 78, 79, 62, 63, 64, 45, 47, 50

QUAL = {
    "m9": [0, 3, 7, 10, 14], "m7": [0, 3, 7, 10], "m11": [0, 3, 7, 10, 14, 17], "9": [0, 4, 7, 10, 14],
    "13": [0, 4, 10, 14, 21], "7#9": [0, 4, 10, 15], "maj7": [0, 4, 7, 11], "maj9": [0, 4, 7, 11, 14],
    "m": [0, 3, 7], "M": [0, 4, 7], "7": [0, 4, 7, 10], "6/9": [0, 4, 9, 14],
}
NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7,
        "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def chord(sym):
    for n in sorted(NOTE, key=len, reverse=True):
        if sym.startswith(n):
            return NOTE[n], QUAL[sym[len(n):] or "M"]
    raise ValueError(sym)


# ---------------------------------------------------------------- the cues
# Pattern strings are 16 steps a bar. Drums: x hit, X accent, g ghost. Bass: R root, 5 fifth,
# o octave up (slid into), b flat seventh, 3 third, - dead note, . rest.
CUES = {
    "menu": dict(bpm=104, swing=0.56, seed=1, prog=["Am9", "D9", "Am9", "D9", "Fmaj7", "E7#9", "Am9", "E7#9"],
                 kick="x.....x.x..x....", snare="....X..g.g..X..g", hat="xxxxxxxxxxxxxxxx",
                 bass="R..R.-o.R.5.b.R.", bass_b="R.-R..5.o.R.b..5", clav="..x.x..x..x.x..x", gtr="....x.......x...",
                 tamb="x.xx.x.xx.x.xx.x", cuica=True, lead=LEAD, lead_prog=66, brass_hits=True,
                 form=["intro", "A", "A", "B", "A", "break"], slap=False),
    "oficina": dict(bpm=96, swing=0.58, seed=2, prog=["Dm9", "G13", "Dm9", "G13", "Bbmaj7", "A7#9", "Dm9", "A7#9"],
                    kick="x......xx.......", snare="....X..g..g.X...", hat="x.x.x.x.x.x.x.xx",
                    bass="R...-.5.R..o..b.", bass_b="R..5..o.R..3.5..", clav="", gtr="..x...x...x...x.",
                    tamb="x.xx.x.xx.x.xx.x", cuica=True, lead=LEAD, lead_prog=4, brass_hits=False,
                    form=["intro", "A", "A", "B", "A", "break"], slap=False),
    "perseguicao": dict(bpm=120, swing=0.54, seed=3, prog=["Em9", "Em9", "A13", "A13", "Cmaj7", "B7#9", "Em9", "B7#9"],
                        kick="x..x..x.x.x...x.", snare="....X..g.g..X.gg", hat="xXxxxXxxxXxxxXxx",
                        bass="R.-R.oR.-.R.boR.", bass_b="R.oR-.5.R.oR.b5o", clav="x.xx.x.xx.x.x.xx", gtr="..x...x...x...x.",
                        tamb="x.xx.x.xx.x.xx.x", cuica=True, lead=BRASS, lead_prog=61, brass_hits=True,
                        form=["intro", "A", "B", "A", "B", "break"], slap=True),
    "noturno": dict(bpm=86, swing=0.6, seed=4, prog=["Cm9", "F13", "Cm9", "F13", "Abmaj7", "G7#9", "Cm9", "G7#9"],
                    kick="x.......x.x.....", snare="....S.......S..g", hat="x.x.x.x.x.x.x.x.",
                    bass="R.....5...R..b..", bass_b="R..........o.5..", clav="", gtr="",
                    tamb="x...x...x...x.x.", cuica=False, lead=LEAD, lead_prog=73, brass_hits=False,
                    form=["intro", "A", "B", "A", "break"], slap=False, pad=48),
    "pega": dict(bpm=128, swing=0.53, seed=5, prog=["F#m9", "F#m9", "B9", "B9", "Dmaj7", "C#7#9", "F#m9", "C#7#9"],
                 kick="x.x...x.x.x..x..", snare="....X..g....X.gX", hat="xoxxxoxxxoxxxoxx",
                 bass="R.oR.-R.5.oR-.Ro", bass_b="R.-.o.R.b.5.R.o.", clav="x.x.x.xxx.x.x.xx", gtr="x.x.x.x.x.x.x.x.",
                 tamb="x.xx.x.xx.x.xx.x", cuica=True, lead=BRASS, lead_prog=61, brass_hits=True,
                 form=["intro", "A", "B", "B", "A", "break"], slap=True, timbales=True),
    "chefe": dict(bpm=134, swing=0.52, seed=6, prog=["Gm7", "Gm7", "Ebmaj7", "D7#9", "Gm7", "Gm7", "Cm7", "D7#9"],
                  kick="x.x..x..x.x..x.x", snare="....X.......X.gX", hat="xxxxxxxxxxxxxxxx",
                  bass="R-R-.oR-R-.bR-5o", bass_b="RRo.RRb.RR5.RRo.", clav="x.x.xx.xx.x.xx.x", gtr="",
                  tamb="x.xx.x.xx.x.xx.x", cuica=False, lead=BRASS, lead_prog=62, brass_hits=True,
                  form=["intro", "A", "B", "A", "B", "break"], slap=True, organ=True, dist=True, timbales=True),
}


class Score:
    def __init__(self, cue):
        self.c = cue
        self.ev = []        # (time, order, kind, chan, a, b)
        self.rng = np.random.default_rng(cue["seed"])
        self.beat = 60.0 / cue["bpm"]

    def step_time(self, bar, step):
        """Swung 16ths: the first 16th of each 8th takes `swing` of it."""
        eighth = self.beat / 2.0
        t = bar * 4 * self.beat + (step // 2) * eighth + (step % 2) * eighth * self.c["swing"]
        return t

    def note(self, t, ch, key, vel, dur, human=0.006):
        t = max(0.0, t + self.rng.normal(0, human))
        vel = int(np.clip(vel + self.rng.normal(0, 6), 1, 127))
        self.ev.append((t, 1, "on", ch, int(key), vel))
        self.ev.append((t + dur, 0, "off", ch, int(key), 0))

    def bend(self, t, ch, value):
        self.ev.append((t, 2, "bend", ch, int(value), 0))


def voicing(root, ints, around=62):
    notes = [root + i for i in ints]
    base = notes[0]
    while base + 12 <= around - 4:
        notes = [n + 12 for n in notes]; base += 12
    while base > around + 3:
        notes = [n - 12 for n in notes]; base -= 12
    return notes


def compose(name, cue):
    s = Score(cue)
    st = lambda bar, i: s.step_time(bar, i)
    six = s.beat / 4.0
    bar = 0
    sections = []
    for part in cue["form"]:
        n = {"intro": 2, "A": 8, "B": 8, "break": 2}[part]
        sections.append((part, bar, n))
        bar += n
    total = bar
    lead_motif = None
    for part, b0, n in sections:
        for k in range(n):
            b = b0 + k
            sym = cue["prog"][k % len(cue["prog"])] if part in ("A", "B") else cue["prog"][0]
            root, ints = chord(sym)
            last_bar = k == n - 1
            # ---- drums
            for i, ch in enumerate(cue["kick"]):
                if ch == "x":
                    s.note(st(b, i), DRUMS, KICK, 112 if i % 4 == 0 else 96, 0.1, 0.003)
            sn_pat = cue["snare"]
            for i, ch in enumerate(sn_pat):
                if part == "intro" and i < 8 and b == b0:
                    continue
                if ch == "X":
                    s.note(st(b, i), DRUMS, SNARE, 112, 0.1, 0.004)
                elif ch == "S":
                    s.note(st(b, i), DRUMS, SIDE, 100, 0.1, 0.004)
                elif ch == "g":
                    s.note(st(b, i), DRUMS, SNARE, 34, 0.05, 0.006)
            for i, ch in enumerate(cue["hat"]):
                if ch in "xX":
                    s.note(st(b, i), DRUMS, HAT, (92 if ch == "X" else 64) + (14 if i % 4 == 0 else 0), 0.05, 0.004)
                elif ch == "o":
                    s.note(st(b, i), DRUMS, OPENHAT, 78, 0.2, 0.004)
            if cue.get("tamb"):
                for i, ch in enumerate(cue["tamb"]):
                    if ch == "x":
                        s.note(st(b, i), DRUMS, TIMB_HI, 54 if i % 4 else 70, 0.05, 0.004)
                s.note(st(b, 0), DRUMS, SHAKER, 50, 0.05)
                for i in range(2, 16, 4):
                    s.note(st(b, i), DRUMS, CABASA, 44, 0.05)
            if cue.get("cuica") and part != "intro" and k % 2 == 1:
                s.note(st(b, 6), DRUMS, CUICA_OPEN, 82, 0.2)
                s.note(st(b, 10), DRUMS, CUICA_MUTE, 74, 0.2)
                s.note(st(b, 14), DRUMS, CUICA_OPEN, 70, 0.2)
            if cue.get("timbales") and last_bar:
                for i in range(8, 16):
                    s.note(st(b, i), DRUMS, TIMB_HI if i % 2 == 0 else TIMB_LO, 90 + 3 * (i - 8), 0.08)
            elif last_bar and part in ("A", "B"):
                for i, tom in zip(range(12, 16), [TOM_HI, TOM_HI, TOM_MID, TOM_LO]):
                    s.note(st(b, i), DRUMS, tom, 100, 0.1)
            if k == 0 and part in ("A", "B"):
                s.note(st(b, 0), DRUMS, CRASH, 100, 1.0)
            if part == "break":
                continue
            # ---- bass
            pat = cue["bass_b"] if part == "B" else cue["bass"]
            bass_root = 28 + ((root - 4) % 12)        # E1..D#2
            for i, ch in enumerate(pat):
                t0 = st(b, i)
                if ch == ".":
                    continue
                key = {"R": bass_root, "5": bass_root + 7, "o": bass_root + 12, "b": bass_root + 10,
                       "3": bass_root + (3 if 3 in ints else 4), "-": bass_root}[ch]
                dur = six * (1.6 if ch != "-" else 0.4)
                vel = 104 if ch == "R" and i == 0 else (40 if ch == "-" else 92)
                if ch == "o":
                    s.bend(t0, BASS, 8192 - 2600)
                    s.bend(t0 + six * 0.5, BASS, 8192)
                s.note(t0, BASS, key, vel, dur, 0.004)
            if part == "intro":
                continue
            # ---- keys: Rhodes comping (or held chords at night), clavinet 16ths
            v = voicing(root, ints, 62)
            if cue["bpm"] < 90:
                for n_ in v:
                    s.note(st(b, 0), KEYS, n_, 62, s.beat * 3.6, 0.012)
                s.note(st(b, 10), KEYS, v[1] + 12, 48, s.beat * 1.2)
            else:
                for i in (0, 3, 6, 10):
                    if s.rng.random() < (0.9 if i in (0, 6) else 0.5):
                        for n_ in v[:4]:
                            s.note(st(b, i), KEYS, n_, 70 if i == 0 else 58, six * (3 if i == 6 else 1.6), 0.008)
            for i, ch in enumerate(cue["clav"]):
                if ch == "x":
                    for n_ in voicing(root, [ints[1], ints[-1] if len(ints) > 3 else ints[2]], 67):
                        s.note(st(b, i), CLAV, n_, 84 if i % 4 == 0 else 66, six * 0.6, 0.004)
            for i, ch in enumerate(cue["gtr"]):
                if ch == "x":
                    for n_ in voicing(root, ints[1:4], 64):
                        s.note(st(b, i), GTR, n_, 80, six * 0.5, 0.004)
            if cue.get("pad"):
                for n_ in voicing(root, ints[:4], 58):
                    s.note(st(b, 0), PAD, n_, 46, s.beat * 4.0, 0.0)
            if cue.get("organ"):
                for n_ in voicing(root, ints[:3], 55):
                    s.note(st(b, 0), PAD, n_, 64, s.beat * 3.9, 0.0)
            if cue.get("dist") and part == "B":
                for i in (0, 3, 6, 8, 11, 14):
                    s.note(st(b, i), GTR + 3, root + 40 - 12 * ((root + 40) > 52), 96, six * 1.5, 0.003)
                    s.note(st(b, i), GTR + 3, root + 47 - 12 * ((root + 40) > 52), 90, six * 1.5, 0.003)
            # ---- brass stabs: on the "a" of 2 and on 4, every other bar
            if cue["brass_hits"] and (part == "B" or k % 2 == 1):
                for i in (6, 12) if part == "B" else (12,):
                    for n_ in voicing(root, ints[1:4], 70):
                        s.note(st(b, i), BRASS, n_, 108, six * 1.4, 0.004)
            # ---- lead motif in B: a two-bar phrase on the pentatonic, moved to each chord
            if part == "B":
                if lead_motif is None:
                    rhythm = [i for i in range(32) if s.rng.random() < 0.32 or i in (0, 6, 16)]
                    degrees = s.rng.choice([0, 2, 3, 4, 5, 7, 9, 10], len(rhythm))
                    lead_motif = list(zip(rhythm, degrees))
                half = (k % 2) * 16
                minor = 3 in ints
                scale = [0, 3, 5, 7, 10] if minor else [0, 2, 4, 7, 9]
                for i, d in lead_motif:
                    if half <= i < half + 16:
                        deg = scale[int(d) % 5] + 12 * (int(d) // 5 > 0)
                        key = 72 + ((root + deg) % 12) - (12 if cue["lead"] == BRASS else 0)
                        s.note(st(b, i - half), cue["lead"] if cue["lead"] != BRASS else LEAD, key, 96, six * 1.8, 0.01)
    return s, total * 4 * s.beat


def render(name, cue, sf2):
    s, length = compose(name, cue)
    syn = tinysoundfont.Synth(samplerate=SR, gain=-4)
    sf = syn.sfload(sf2)
    syn.program_select(BASS, sf, 0, 36 if cue["slap"] else 33)
    syn.program_select(CLAV, sf, 0, 7)
    syn.program_select(KEYS, sf, 0, 4)
    syn.program_select(BRASS, sf, 0, 61)
    syn.program_select(GTR, sf, 0, 28)
    syn.program_select(GTR + 3, sf, 0, 30)
    syn.program_select(PAD, sf, 0, cue.get("pad", 16))
    syn.program_select(LEAD, sf, 0, cue["lead_prog"])
    syn.program_select(DRUMS, sf, 128, 8 if cue["bpm"] < 90 else 0, True)   # room kit at night
    syn.pitchbend_range(BASS, 2.0)
    tail = 3.0
    total = int((length + tail) * SR)
    out = np.zeros((total, 2), dtype=np.float32)
    pos = 0
    for t, _o, kind, ch, a, b in sorted(s.ev, key=lambda e: (e[0], e[1])):
        if STEM == "calm":
            if ch in (BRASS, LEAD, GTR + 3):
                continue
            if kind == "on" and ch == DRUMS and a not in (35, 36):
                b = max(1, int(b * 0.55))
        at = min(total, int(t * SR))
        if at > pos:
            buf = np.frombuffer(syn.generate(at - pos), dtype=np.float32).reshape(-1, 2)
            out[pos:at] = buf; pos = at
        if kind == "on":
            syn.noteon(ch, a, b)
        elif kind == "off":
            syn.noteoff(ch, a)
        else:
            syn.pitchbend(ch, a)
    if pos < total:
        out[pos:] = np.frombuffer(syn.generate(total - pos), dtype=np.float32).reshape(-1, 2)
    # Loop-ready: fold the ring-out after the last bar into the head of the cue.
    n = int(length * SR)
    loop = out[:n].copy()
    loop[: total - n] += out[n:]
    raw = os.path.join("/tmp", f"bb_{name}.f32")
    loop.astype(np.float32).tofile(raw)
    dst = os.path.join(OUT, f"music_{name}{'_calm' if STEM == 'calm' else ''}.ogg")
    flt = ("aecho=0.9:0.55:31|53|89:0.22|0.16|0.11,"          # small studio room, 70s dry-ish
           "acompressor=threshold=-18dB:ratio=2.5:attack=15:release=180,"
           "loudnorm=I=-16:TP=-1.5:LRA=9")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", raw,
                    "-af", flt, "-ar", str(SR), "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
    os.remove(raw)
    print(f"music_{name}.ogg {length:.1f}s ({len(s.ev)//2} notes)")


if __name__ == "__main__":
    for name, cue in CUES.items():
        if ONLY and name not in ONLY:
            continue
        render(name, cue, SF2)
