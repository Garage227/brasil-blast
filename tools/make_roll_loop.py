#!/usr/bin/env python3
"""Tyre roll loop from a library recording (Daniel 2026-12-10: the roll still sounded like "rolling
rocks"; the first one came from a cabin recording full of grit and thumps).

Scan mode ranks candidate files by how smooth their steady part is:
    python tools/make_roll_loop.py --scan "D:/Downloads/Completed/Sonnis" [--match asphalt,road,tire,tyre,roll,highway,interior,onboard,driving]
  For every matching .wav it finds the steadiest 6 s stretch and prints:
    grit   share of 5 ms frames more than 6 dB over their 100 ms neighbourhood (pebbles, ticks): lower is better
    sway   level spread of 100 ms windows over the 6 s, dB: lower is better
    low    share of energy under 150 Hz (cabin boom, engine): lower is better
    tone   spectral flatness 300 Hz-4 kHz (roar is broadband: higher is better)
  Score = grit*100 + sway + low*20 - tone*10; best first.

Make mode writes the seamless loop:
    python tools/make_roll_loop.py --make "<file.wav>" --start 12.5 [--len 6] [--out audio/road_roll.wav] [--rms -22]
  Mono, 44.1 kHz, 16-bit: high-passed at 140 Hz, gently de-gritted (a slow compressor on the 5 ms
  envelope), crossfaded on the circle so the loop has no seam, levelled to --rms dBFS.
Needs numpy, scipy, soundfile (pip install numpy scipy soundfile).
"""
import sys, os, argparse
import numpy as np
import soundfile as sf
from scipy.signal import resample_poly, butter, sosfiltfilt

SR = 44100


def load(p):
    x, sr = sf.read(p, always_2d=True)
    x = x.mean(axis=1)
    if sr != SR:
        from math import gcd
        g = gcd(sr, SR)
        x = resample_poly(x, SR // g, sr // g)
    return x


def env(x, w):
    n = len(x) // w
    return np.sqrt(np.mean(x[: n * w].reshape(n, w) ** 2, axis=1) + 1e-12)


def measure(seg):
    hp = sosfiltfilt(butter(4, 150, "hp", fs=SR, output="sos"), seg)
    e5 = 20 * np.log10(env(hp, int(SR * 0.005)))
    k = 20
    from scipy.ndimage import median_filter
    med = median_filter(e5, size=k, mode="wrap")
    grit = float(np.mean(e5 > med + 6.0))
    e100 = 20 * np.log10(env(hp, int(SR * 0.1)))
    sway = float(np.percentile(e100, 95) - np.percentile(e100, 5))
    X = np.abs(np.fft.rfft(seg * np.hanning(len(seg)))) ** 2
    f = np.fft.rfftfreq(len(seg), 1 / SR)
    low = float(X[f < 150].sum() / max(X.sum(), 1e-12))
    band = X[(f > 300) & (f < 4000)] + 1e-20
    tone = float(np.exp(np.mean(np.log(band))) / np.mean(band))
    return grit, sway, low, tone


def best_stretch(x, length):
    n = int(length * SR)
    if len(x) < n + SR:
        return None
    best = None
    for st in range(0, len(x) - n, SR):
        seg = x[st: st + n]
        if np.sqrt(np.mean(seg ** 2)) < 10 ** (-45 / 20):
            continue
        g, s, l, t = measure(seg)
        sc = g * 100 + s + l * 20 - t * 10
        if best is None or sc < best[0]:
            best = (sc, st / SR, g, s, l, t)
    return best


def scan(root, words, length):
    rows = []
    for d, _, files in os.walk(root):
        for fn in files:
            if not fn.lower().endswith(".wav"):
                continue
            full = os.path.join(d, fn)
            if words and not any(w in full.lower() for w in words):
                continue
            try:
                x = load(full)
            except Exception as e:
                print("skip", full, e, file=sys.stderr)
                continue
            b = best_stretch(x, length)
            if b:
                rows.append((b, full))
    rows.sort(key=lambda r: r[0][0])
    print("%7s %7s %6s %6s %6s %6s  file" % ("score", "start", "grit", "sway", "low", "tone"))
    for b, full in rows[:40]:
        print("%7.2f %7.1f %6.3f %6.1f %6.2f %6.3f  %s" % (b[0], b[1], b[2], b[3], b[4], b[5], full))


def make(path, start, length, out, rms):
    x = load(path)
    n = int(length * SR)
    xf = int(min(1.0, length * 0.2) * SR)
    seg = x[int(start * SR): int(start * SR) + n + xf]
    seg = sosfiltfilt(butter(4, 140, "hp", fs=SR, output="sos"), seg)
    seg = sosfiltfilt(butter(2, 9000, "lp", fs=SR, output="sos"), seg)
    # De-grit: pull 5 ms peaks that stand above their 100 ms neighbourhood back toward it.
    w = int(SR * 0.005)
    e5 = env(seg, w)
    from scipy.ndimage import uniform_filter1d
    e100 = uniform_filter1d(e5, 20, mode="nearest")
    over = np.maximum(e5 / np.maximum(e100, 1e-9), 1.0)
    gain = 1.0 / over ** 0.6
    g = np.repeat(gain, w)
    g = np.concatenate([g, np.full(len(seg) - len(g), g[-1] if len(g) else 1.0)])
    g = uniform_filter1d(g, w)
    seg = seg * g
    # Circular crossfade: the tail past n fades into the head (equal power).
    body = seg[:n].copy()
    tail = seg[n: n + xf]
    t = np.linspace(0, 1, len(tail))
    body[: len(tail)] = body[: len(tail)] * np.sqrt(t) + tail * np.sqrt(1 - t)
    body *= 10 ** (rms / 20) / np.sqrt(np.mean(body ** 2))
    pk = np.abs(body).max()
    if pk > 0.95:
        body *= 0.95 / pk
    sf.write(out, body.astype(np.float32), SR, subtype="PCM_16")
    gr, sw, lo, to = measure(body)
    print("wrote %s: %.1f s from %s @ %.1f s | grit %.3f sway %.1f low %.2f tone %.3f" % (out, length, path, start, gr, sw, lo, to))


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--scan")
    ap.add_argument("--match", default="asphalt,road,tire,tyre,roll,highway,interior,onboard,driving,cruise,motorway")
    ap.add_argument("--make")
    ap.add_argument("--start", type=float, default=0.0)
    ap.add_argument("--len", type=float, default=6.0)
    ap.add_argument("--out", default="audio/road_roll.wav")
    ap.add_argument("--rms", type=float, default=-22.0)
    a = ap.parse_args()
    if a.scan:
        scan(a.scan, [w for w in a.match.lower().split(",") if w], a.len)
    elif a.make:
        make(a.make, a.start, a.len, a.out, a.rms)
    else:
        ap.print_help()
