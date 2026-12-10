#!/usr/bin/env python3
"""BS.1770-4 loudness of the per-bus dumps from tools/mix_probe.gd --dump=<dir>.

    python3 tools/loudness.py /tmp/mix [--skip=3]

Each <Bus>.f32 is mono float32 at 44.1 kHz with the bus faders already applied (what that bus sends
toward Master). Prints integrated LUFS (gated), max short-term (3 s) LUFS, loudness range (LRA) and
sample peak per bus. Mono is measured as one channel (the stereo sum would read about +3 dB: the
targets in docs/AUDIO_MIX.md are for Master read this way too, so they compare like with like).
"""
import sys, os, glob
import numpy as np
from scipy.signal import lfilter

SR = 44100


def k_weight(x):
    """BS.1770 K-weighting: high shelf (+4 dB above ~1.7 kHz) then the RLB high-pass (~38 Hz), as RBJ
    biquads at the dump's rate (the pyloudnorm derivation)."""
    import math
    G, Q, fc = 3.99984385397, 0.7071752369554193, 1681.9744509555319
    A = 10 ** (G / 40)
    w0 = 2 * math.pi * fc / SR
    al = math.sin(w0) / (2 * Q)
    c = math.cos(w0)
    b = [A * ((A + 1) + (A - 1) * c + 2 * math.sqrt(A) * al), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - 2 * math.sqrt(A) * al)]
    a = [(A + 1) - (A - 1) * c + 2 * math.sqrt(A) * al, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - 2 * math.sqrt(A) * al]
    y = lfilter(b, a, x)
    Q, fc = 0.5003270373253953, 38.13547087613982
    w0 = 2 * math.pi * fc / SR
    al = math.sin(w0) / (2 * Q)
    c = math.cos(w0)
    return lfilter([(1 + c) / 2, -(1 + c), (1 + c) / 2], [1 + al, -2 * c, 1 - al], y)


def blocks(z, length, step):
    n = int(length * SR)
    s = int(step * SR)
    out = []
    for i in range(0, max(len(z) - n, 0) + 1, s):
        out.append(np.mean(z[i:i + n] ** 2))
    return np.array(out)


def lufs(ms):
    return -0.691 + 10 * np.log10(np.maximum(ms, 1e-12))


def measure(x):
    z = k_weight(x)
    m = blocks(z, 0.4, 0.1)
    if len(m) == 0:
        return None
    l = lufs(m)
    g = m[l > -70]
    if len(g) == 0:
        return dict(I=-99, Smax=-99, LRA=0, peak=-99)
    rel = lufs(np.mean(g)) - 10
    g2 = m[(l > -70) & (l > rel)]
    I = lufs(np.mean(g2))
    st = lufs(blocks(z, 3.0, 1.0))
    sg = st[st > -70]
    lra = 0.0
    if len(sg) > 2:
        sg = sg[sg > lufs(np.mean(10 ** ((sg + 0.691) / 10))) - 20]
        if len(sg) > 2:
            lra = np.percentile(sg, 95) - np.percentile(sg, 10)
    return dict(I=I, Smax=st.max() if len(st) else -99, LRA=lra, peak=20 * np.log10(max(np.abs(x).max(), 1e-9)))


def main():
    d = sys.argv[1]
    skip = 3.0
    for a in sys.argv[2:]:
        if a.startswith("--skip="):
            skip = float(a[7:])
    order = ["Master", "Music", "Score", "Radio", "Cars", "PlayerCar", "Traffic", "SFX", "Weapons", "Impacts", "World", "Voice", "UI"]
    files = {os.path.basename(f)[:-4]: f for f in glob.glob(os.path.join(d, "*.f32"))}
    print("%-10s %8s %8s %6s %7s" % ("bus", "LUFS-I", "S max", "LRA", "peak"))
    for b in order + sorted(set(files) - set(order)):
        if b not in files:
            continue
        x = np.fromfile(files[b], dtype=np.float32)[int(skip * SR):]
        if len(x) < SR:
            continue
        r = measure(x.astype(np.float64))
        if r is None:
            continue
        print("%-10s %8.1f %8.1f %6.1f %7.1f" % (b, r["I"], r["Smax"], r["LRA"], r["peak"]))


if __name__ == "__main__":
    main()
