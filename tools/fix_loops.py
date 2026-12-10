#!/usr/bin/env python3
"""Loop seam audit and repair for Brasil Blast (audio rebuild, 2026-12-10).

Every sound the game loops (engine layers, tyres, road, wind, beds, music) must wrap without a
click, a level step or a change of colour at the seam, and must not carry silence at either end.
The audit compares the last and first 50 ms of each loop with how much the sound normally changes
from one 50 ms window to the next.

    python3 tools/fix_loops.py                 # audit every loop in data/audio/catalogue (looped sounds)
    python3 tools/fix_loops.py --fix a b c     # repair: equal-power crossfade of the tail into the head

The repair shortens the loop by the crossfade (15 % of it, at most 1.5 s), so the file wraps with
the tail's own sound running into the head. Periodic loops (engines, the siren) are built seamless
by their generators and are never "fixed" here: a crossfade would smear their pitch period.
Needs numpy and soundfile; .ogg files are re-encoded with ffmpeg (Vorbis q5)."""
import os, subprocess, sys, json
import numpy as np
import soundfile as sf

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
AUDIO = os.path.join(ROOT, "audio")


def path_of(name):
    for ext in (".wav", ".ogg"):
        p = os.path.join(AUDIO, name + ext)
        if os.path.exists(p):
            return p
    return None


def looped_names():
    """Looped sounds, read from the catalogue (core/sound_catalogue.gd) so the list never drifts."""
    src = open(os.path.join(ROOT, "core", "sound_catalogue.gd"), encoding="utf-8").read()
    import re
    out = [m.group(1) for m in re.finditer(r'"(\w+)": \{[^}]*"loop": true', src)]
    return out


def _rms(a):
    return 20 * np.log10(np.sqrt(np.mean(a ** 2)) + 1e-9)


def _spec(a):
    return np.log(np.abs(np.fft.rfft(a * np.hanning(len(a)))) + 1e-6)


def audit(name):
    p = path_of(name)
    if not p:
        return name, None, "missing"
    x, sr = sf.read(p)
    m = x.mean(1) if x.ndim > 1 else x
    w = int(0.05 * sr)
    jump = abs(m[0] - m[-1]) / (np.median(np.abs(np.diff(m))) + 1e-9)
    seam = abs(_rms(m[-w:]) - _rms(m[:w]))
    segs = [_rms(m[i:i + w]) for i in range(0, len(m) - w, w)]
    typ = np.median(np.abs(np.diff(segs)))
    sd = np.mean(np.abs(_spec(m[-w:]) - _spec(m[:w])))
    inner = np.median([np.mean(np.abs(_spec(m[i:i + w]) - _spec(m[i + w:i + 2 * w])))
                       for i in range(0, len(m) - 2 * w, w * 3)])
    nz = np.nonzero(np.abs(m) > 1e-3)[0]
    gap = (nz[0] + len(m) - 1 - nz[-1]) / sr if len(nz) else len(m) / sr
    bad = jump > 40 or seam > 3 * typ + 1.5 or sd > inner * 1.35 or gap > 0.02
    if name.startswith("music_"):
        # A score cue opens on a downbeat and ends on the last beat's decay: the level and colour
        # step there is the music. What must hold is no gap and an exact bar length (make_music.py).
        bad = gap > 0.02 or jump > 200
    info = "%6.2fs jump %5.1fx level %4.1f dB (typ %3.1f) colour %4.2f gap %3.0f ms" % (
        len(m) / sr, jump, seam, typ, sd / inner, gap * 1000)
    return name, info, "BAD" if bad else "ok"


def fix(name):
    p = path_of(name)
    x, sr = sf.read(p, always_2d=True)
    # Drop silent padding at either end first (encoders and old cuts left some).
    a = np.abs(x).max(1)
    nz = np.nonzero(a > 1e-3)[0]
    x = x[nz[0]:nz[-1] + 1]
    n = len(x)
    c = int(min(1.5 * sr, n * 0.15))
    t = np.linspace(0, np.pi / 2, c)[:, None]
    y = x[: n - c].copy()
    y[:c] = x[:c] * np.sin(t) + x[n - c:] * np.cos(t)
    if p.endswith(".ogg"):
        tmp = p[:-4] + "_fix.wav"
        sf.write(tmp, y, sr, subtype="FLOAT")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", p], check=True)
        os.remove(tmp)
    else:
        sf.write(p, y, sr, subtype="PCM_16")
    print("fixed", name, "%.2f s -> %.2f s" % (n / sr, len(y) / sr))


if __name__ == "__main__":
    args = sys.argv[1:]
    if args and args[0] == "--fix":
        for n in args[1:]:
            fix(n)
        args = args[1:]
    names = args or looped_names()
    bad = 0
    for n in names:
        name, info, verdict = audit(n)
        print("%-24s %s %s" % (name, info or "", verdict))
        bad += verdict != "ok"
    sys.exit(1 if bad else 0)
