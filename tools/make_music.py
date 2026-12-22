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
    s, length = compose_abertura(SCORED[name]) if name in SCORED else compose(name, cue)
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
    if name in SCORED:
        loop = out                      # scored to picture: keep the ring-out, no loop
    
    # The room echo, compressor and loudnorm run on three copies of the loop end to end and the
    # middle copy is kept, so the effects see the loop as circular: no echo tail past the bar line
    # (that tail used to make every cue 89 ms too long, a hiccup at each loop) and no seam.
    # tools/fix_loops.py checks the result (audio rebuild 2026-12-10).
    raw = os.path.join("/tmp", f"bb_{name}.f32")
    src = loop if name in SCORED else np.concatenate([loop, loop, loop])
    src.astype(np.float32).tofile(raw)
    dst = os.path.join(OUT, f"music_{name}{'_calm' if STEM == 'calm' else ''}.ogg")
    flt = ("aecho=0.9:0.55:31|53|89:0.22|0.16|0.11,"          # small studio room, 70s dry-ish
           "acompressor=threshold=-18dB:ratio=2.5:attack=15:release=180,"
           "loudnorm=I=-16:TP=-1.5:LRA=9:linear=true")
    if name in SCORED:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", raw,
                        "-af", flt, "-ar", str(SR), "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
    else:
        mid = os.path.join("/tmp", f"bb_{name}_mid.f32")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", raw,
                        "-af", flt, "-ar", str(SR), "-f", "f32le", mid], check=True)
        y = np.fromfile(mid, dtype=np.float32).reshape(-1, 2)[n:2 * n]
        y.tofile(raw)
        os.remove(mid)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", raw,
                        "-c:a", "libvorbis", "-q:a", "5", dst], check=True)
    os.remove(raw)
    print(f"music_{name}.ogg {length:.1f}s ({len(s.ev)//2} notes)")



# ---------------------------------------------------------------- the opening montage
# "abertura" is not a loop: it is scored to the opening cutscene's shot list. The cut list is
# read from the roteiro (data/story/roteiro/01_abertura.story, beat abertura_akira): every
# [shot ... bars=N mus=...] and [card ... bars=N] is a segment, so a cut always lands on a bar
# and gets its hit, a freeze-frame card stops the band (Cidade de Deus), the [logo] shot is the
# big hit, and the end lands on the last bar. Change the edit there, re-run this, and the music
# follows. Run: python3 tools/make_music.py ~/sf/GeneralUser-GS.sf2 abertura
ABERTURA = dict(bpm=120, swing=0.54, seed=11, prog=["Em9", "Em9", "A13", "A13", "Cmaj7", "B7#9", "Em9", "B7#9"],
                kick="x..x..x.x.x...x.", snare="....X..g.g..X.gg", hat="xXxxxXxxxXxxxXxx",
                bass="R.-R.oR.-.R.boR.", bass_b="R.oR-.5.R.oR.b5o", clav="x.xx.x.xx.x.x.xx", gtr="..x...x...x...x.",
                lead=BRASS, lead_prog=61, slap=True)
STORY = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "story", "roteiro", "01_abertura.story")


# The two openings: cue name -> the beat it is scored to. "montagem" is the split-screen cut
# (2026-12-22): its segments are the [panels: bars=N mus=...] lines. Its own sections: fita (the tape
# has just gone in: bass and hats, one layer more per bar), passeio (the walk: the band without the
# brass), cerco (the Major has no groove: heartbeat, low organ, the walk's clavinet far away) and
# apaga (the panels going dark on the half beats).
SCORED = {"abertura": "abertura_akira", "montagem": "abertura_montagem"}


def abertura_segments(path=STORY, beat="abertura_akira"):
    import re
    segs, inside = [], False
    for line in open(path, encoding="utf-8"):
        line = line.strip()
        if line.startswith("=== "):
            inside = line[4:].strip() == beat
            continue
        if not inside or not line.startswith("["):
            continue
        kv = dict(re.findall(r"(\w+)=([^\s\]|]+)", line))
        if line.startswith("[cine:"):
            ABERTURA["bpm"] = int(float(kv.get("bpm", 120)))
        elif line.startswith("[panels:"):
            mus = kv.get("mus", "groove")
            segs.append({"kind": "card" if mus == "card" else "shot", "bars": int(float(kv.get("bars", 2))), "mus": mus, "cam": ""})
        elif line.startswith("[shot:"):
            segs.append({"kind": "shot", "bars": float(kv.get("bars", 2)), "mus": kv.get("mus", "groove"),
                         "cam": kv.get("cam", "")})
        elif line.startswith("[card:"):
            segs.append({"kind": "card", "bars": int(float(kv.get("bars", 1))), "mus": "card"})
        elif line.startswith("[logo:") and segs:
            segs[-1]["mus"] = "hit"
    # Inserts shorter than a bar come in groups that fill one: the band plays the whole bar.
    out = []
    for sg in segs:
        if out and out[-1]["bars"] % 1 and sg["kind"] == "shot":
            out[-1]["bars"] += sg["bars"]
        else:
            out.append(sg)
    for sg in out:
        assert sg["bars"] % 1 == 0, "short shots must add up to whole bars: %s" % sg
        sg["bars"] = int(sg["bars"])
    return out


def compose_abertura(beat="abertura_akira"):
    cue = ABERTURA
    segs = abertura_segments(beat=beat)
    s = Score(cue)
    st = lambda bar, i: s.step_time(bar, i)
    six = s.beat / 4.0
    bar, g = 0, 0
    lead_motif = None
    em_root, em = chord("Em9")

    def stab(b, step=0, vel=116, big=True):
        r, ints = chord(cue["prog"][g % len(cue["prog"])]) if False else (em_root, chord("E7#9")[1])
        s.note(st(b, step), DRUMS, CRASH, vel, 1.8)
        s.note(st(b, step), DRUMS, KICK, 120, 0.1)
        s.note(st(b, step), DRUMS, SNARE, 110 if big else 80, 0.1)
        for n_ in voicing(r, ints, 70):
            s.note(st(b, step), BRASS, n_, vel, s.beat * (1.4 if big else 0.6), 0.002)
        for n_ in voicing(r, ints[:3], 60):
            s.note(st(b, step), KEYS, n_, 90, s.beat * 1.2, 0.002)
        s.note(st(b, step), BASS, 28, 118, s.beat * 1.5, 0.002)

    for si, seg in enumerate(segs):
        kind, mus, n = seg["kind"], seg["mus"], seg["bars"]
        nxt = segs[si + 1] if si + 1 < len(segs) else None
        prev = segs[si - 1] if si > 0 else None
        for k in range(n):
            b = bar + k
            first = k == 0
            last = k == n - 1
            if kind == "card":
                # Freeze frame: one hit, then the band holds its breath; a clock ticks.
                if first:
                    stab(b, 0, 118)
                    s.note(st(b, 8), DRUMS, CUICA_OPEN, 84, 0.4)
                for i in range(4, 16, 4):
                    s.note(st(b, i), DRUMS, SIDE, 46, 0.05)
                if n > 1:
                    # A long card (the Major): a low organ and a heartbeat on the bass.
                    for n_ in voicing(em_root, [0, 3, 7, 10], 52):
                        s.note(st(b, 0), PAD, n_, 58, s.beat * 3.9, 0.0)
                    for i in (0, 3):
                        s.note(st(b, i), BASS, 28, 96 if i == 0 else 70, six * 1.5)
                        s.note(st(b, i), DRUMS, KICK, 90 if i == 0 else 64, 0.1)
                if last and nxt is not None:
                    for i, tom in zip(range(12, 16), [TOM_HI, TOM_HI, TOM_MID, TOM_LO]):
                        s.note(st(b, i), DRUMS, tom, 96, 0.1)
                continue
            sym = cue["prog"][g % len(cue["prog"])]
            root, ints = chord(sym)
            if mus == "intro":
                # Engines in the dark: low pulse, hats rising, cuíca, Rhodes cloud; every cut a tom hit.
                ramp = (bar + k) / max(1, sum(x["bars"] for x in segs if x["mus"] == "intro"))
                for i in range(0, 16, 4):
                    s.note(st(b, i), DRUMS, KICK, int(70 + 40 * ramp), 0.1)
                for i in range(16):
                    s.note(st(b, i), DRUMS, HAT, int(30 + 50 * ramp + (16 if i % 4 == 0 else 0)), 0.05)
                s.note(st(b, 0), BASS, 28, 104, s.beat * 2.0)
                for i in (10, 11, 14):
                    s.note(st(b, i), BASS, 28 + (12 if i == 11 else 0), 80, six * 0.9)
                if first:
                    for n_ in voicing(em_root, em, 62):
                        s.note(st(b, 0), KEYS, n_, 56, s.beat * 4.0 * n, 0.0)
                    s.note(st(b, 0), DRUMS, TOM_LO, 100, 0.2)
                    if si > 0:
                        s.note(st(b, 0), DRUMS, CRASH, 70, 1.2)
                if k % 2 == 1:
                    s.note(st(b, 6), DRUMS, CUICA_OPEN, 70, 0.25)
                    s.note(st(b, 14), DRUMS, CUICA_MUTE, 64, 0.2)
                if last and nxt is not None and nxt["mus"] != "intro":
                    for i in range(16):                       # snare roll into the title hit
                        s.note(st(b, i), DRUMS, SNARE, 40 + 4 * i, 0.05)
                continue
            if mus == "fita":
                # Tape hiss is the deck's own sound; the band walks in one by one.
                pat = cue["bass"]
                for i, ch in enumerate(pat):
                    if ch == "." or (k == 0 and i < 4):
                        continue
                    key = {"R": 28, "5": 35, "o": 40, "b": 38, "3": 31, "-": 28}[ch]
                    s.note(st(b, i), BASS, key, 100 if i == 0 else (38 if ch == "-" else 84), six * (1.5 if ch != "-" else 0.4), 0.004)
                for i in range(0, 16, 2):
                    if k >= 1 or i >= 8:
                        s.note(st(b, i), DRUMS, HAT, 70 if i % 4 == 0 else 46, 0.05, 0.004)
                if k >= 1:
                    for i, ch in enumerate(cue["clav"]):
                        if ch == "x":
                            for n_ in voicing(em_root, [em[1], em[-1]], 67):
                                s.note(st(b, i), CLAV, n_, 74 if i % 4 == 0 else 54, six * 0.6, 0.004)
                if k >= 2:
                    for i, ch in enumerate(cue["kick"]):
                        if ch == "x":
                            s.note(st(b, i), DRUMS, KICK, 100, 0.1, 0.003)
                    s.note(st(b, 4), DRUMS, SNARE, 92, 0.1)
                    if not last:
                        s.note(st(b, 12), DRUMS, SNARE, 96, 0.1)
                if last:
                    s.note(st(b, 6), DRUMS, CUICA_OPEN, 84, 0.25)
                    for i, tom in zip(range(10, 16), [SNARE, SNARE, TOM_HI, TOM_HI, TOM_MID, TOM_LO]):
                        s.note(st(b, i), DRUMS, tom, 82 + 4 * (i - 10), 0.1)
                continue
            if mus in ("cerco", "apaga"):
                if mus == "apaga":
                    # One panel dark per half beat: a side stick each, then nothing under the last one.
                    s.note(st(b, 0), BASS, 28, 104, s.beat * 1.8)
                    for i in range(2, 12, 2):
                        s.note(st(b, i), DRUMS, SIDE, 104 - 4 * i, 0.05)
                        s.note(st(b, i), DRUMS, KICK, 84, 0.1)
                    for i in range(12, 16):
                        s.note(st(b, i), DRUMS, SNARE, 40 + 16 * (i - 12), 0.05)
                    continue
                low = [28, 28, 27, 26][k % 4]
                for i in (0, 3, 8, 11):
                    s.note(st(b, i), DRUMS, KICK, 96 if i in (0, 8) else 66, 0.1)
                s.note(st(b, 0), BASS, low, 104, s.beat * 1.6)
                s.note(st(b, 8), BASS, low, 84, s.beat * 1.4)
                for n_ in voicing(em_root + (low - 28), [0, 3, 6 if k % 4 == 3 else 7], 50):
                    s.note(st(b, 0), PAD, n_, 46 + min(k, 5) * 4, s.beat * 3.9, 0.0)
                for i in range(0, 16, 4):
                    s.note(st(b, i), DRUMS, SIDE, 40, 0.05)
                if first:
                    s.note(st(b, 0), DRUMS, CRASH, 74, 1.6)
                    s.note(st(b, 0), KEYS, 28 + 12, 88, s.beat * 3.0)
                # Chico's tape, two rooms away.
                for i, ch in enumerate(cue["clav"]):
                    if ch == "x" and n > 1:
                        for n_ in voicing(em_root, [em[1], em[-1]], 67):
                            s.note(st(b, i), CLAV, n_, max(18, 40 - 4 * k), six * 0.5, 0.004)
                continue
            # ---- the band
            if first:
                s.note(st(b, 0), DRUMS, CRASH, 108 if mus in ("hit", "drop") or (prev and prev["kind"] == "card") else 84, 1.4)
                if mus in ("hit", "drop") or (prev and prev["kind"] == "card"):
                    stab(b, 0, 112, big=mus == "hit")
            half = mus == "break"
            for i, ch in enumerate(cue["kick"]):
                if ch == "x" and (not half or i in (0, 6, 10)):
                    s.note(st(b, i), DRUMS, KICK, 112 if i % 4 == 0 else 94, 0.1, 0.003)
            for i, ch in enumerate(cue["snare"]):
                if half:
                    if i == 8:
                        s.note(st(b, i), DRUMS, SIDE, 96, 0.1)
                    continue
                if ch == "X":
                    s.note(st(b, i), DRUMS, SNARE, 112, 0.1, 0.004)
                elif ch == "g":
                    s.note(st(b, i), DRUMS, SNARE, 34, 0.05, 0.006)
            for i, ch in enumerate(cue["hat"]):
                if half and i % 2:
                    continue
                if ch in "xX":
                    s.note(st(b, i), DRUMS, HAT, (90 if ch == "X" else 62) + (14 if i % 4 == 0 else 0), 0.05, 0.004)
            for i in range(0, 16, 2):
                s.note(st(b, i), DRUMS, TIMB_HI, 50 if i % 4 else 66, 0.05)
            if k % 2 == 1 and not half:
                s.note(st(b, 6), DRUMS, CUICA_OPEN, 82, 0.2)
                s.note(st(b, 10), DRUMS, CUICA_MUTE, 74, 0.2)
            if last and nxt is not None and nxt["kind"] == "shot":
                for i, tom in zip(range(12, 16), [TOM_HI, TOM_HI, TOM_MID, TOM_LO]):
                    s.note(st(b, i), DRUMS, tom, 100, 0.1)
            # bass
            pat = cue["bass_b"] if mus in ("hit", "drop") else cue["bass"]
            bass_root = 28 + ((root - 4) % 12)
            for i, ch in enumerate(pat):
                if ch == "." or (half and i not in (0, 3, 8, 10)):
                    continue
                t0 = st(b, i)
                key = {"R": bass_root, "5": bass_root + 7, "o": bass_root + 12, "b": bass_root + 10,
                       "3": bass_root + (3 if 3 in ints else 4), "-": bass_root}[ch]
                if ch == "o":
                    s.bend(t0, BASS, 8192 - 2600)
                    s.bend(t0 + six * 0.5, BASS, 8192)
                s.note(t0, BASS, key, 104 if i == 0 else (40 if ch == "-" else 92), six * (1.6 if ch != "-" else 0.4), 0.004)
            v = voicing(root, ints, 62)
            if half:
                for n_ in v:
                    s.note(st(b, 0), KEYS, n_, 58, s.beat * 3.8, 0.01)
            else:
                for i in (0, 3, 6, 10):
                    if s.rng.random() < (0.9 if i in (0, 6) else 0.5):
                        for n_ in v[:4]:
                            s.note(st(b, i), KEYS, n_, 68 if i == 0 else 56, six * (3 if i == 6 else 1.6), 0.008)
                for i, ch in enumerate(cue["clav"]):
                    if ch == "x":
                        for n_ in voicing(root, [ints[1], ints[-1] if len(ints) > 3 else ints[2]], 67):
                            s.note(st(b, i), CLAV, n_, 84 if i % 4 == 0 else 64, six * 0.6, 0.004)
                for i, ch in enumerate(cue["gtr"]):
                    if ch == "x":
                        for n_ in voicing(root, ints[1:4], 64):
                            s.note(st(b, i), GTR, n_, 78, six * 0.5, 0.004)
            if mus == "drop":
                for i in (0, 3, 6, 8, 11, 14):
                    s.note(st(b, i), GTR + 3, root + 40 - 12 * ((root + 40) > 52), 96, six * 1.5, 0.003)
                    s.note(st(b, i), GTR + 3, root + 47 - 12 * ((root + 40) > 52), 90, six * 1.5, 0.003)
            if not half and mus != "passeio" and (mus in ("hit", "drop") or k % 2 == 1):
                for i in (6, 12) if mus in ("hit", "drop") else (12,):
                    for n_ in voicing(root, ints[1:4], 70):
                        s.note(st(b, i), BRASS, n_, 106, six * 1.4, 0.004)
            if mus in ("hit", "drop"):
                if lead_motif is None:
                    rhythm = [i for i in range(32) if s.rng.random() < 0.32 or i in (0, 6, 16)]
                    degrees = s.rng.choice([0, 2, 3, 4, 5, 7, 9, 10], len(rhythm))
                    lead_motif = list(zip(rhythm, degrees))
                hh = (k % 2) * 16
                scale = [0, 3, 5, 7, 10] if 3 in ints else [0, 2, 4, 7, 9]
                for i, d in lead_motif:
                    if hh <= i < hh + 16:
                        deg = scale[int(d) % 5] + 12 * (int(d) // 5 > 0)
                        s.note(st(b, i - hh), LEAD, 60 + ((root + deg) % 12), 96, six * 1.8, 0.01)
            g += 1
        bar += n
    # The last hit: the band stops dead on the downbeat after the last shot; the engine takes over.
    stab(bar, 0, 124)
    total = bar + 1
    print("%s: %d segments, %d bars + end hit, %.1f s" % (beat, len(segs), bar, bar * 4 * s.beat))
    return s, total * 4 * s.beat

if __name__ == "__main__":
    for scored in SCORED:
        if scored in ONLY:
            render(scored, ABERTURA, SF2)
    for name, cue in CUES.items():
        if ONLY and name not in ONLY:
            continue
        render(name, cue, SF2)
