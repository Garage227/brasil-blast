#!/usr/bin/env python3
"""Brasil Blast crash layers (wreck pass 2, 2026-12-06). All synthesised here, nothing sampled,
so nothing to clear. They sit on top of the recorded crash_heavy / glass / explosion takes.
  crumple(_2,_3)  the body folding on the killing blow: a low thump, sheet steel buckling in
                  two or three creaking pops, a tearing rasp (one-shots)
  clank(_2,_3)    a torn panel or wheel landing on the road: modal steel ring, short (one-shots)
  fire_crackle    a burning wreck: low roar, licking flutter and random crackles (loop, 8 s)
Run:  python3 tools/make_crash_sfx.py            (needs numpy, scipy)"""
import os, wave
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
rng = np.random.default_rng(1977)


def n_(sec):
    return int(sec * SR)


def tt(sec):
    return np.arange(n_(sec)) / SR


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, "lowpass", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "highpass", fs=SR, output="sos"), x)


def env(sec, a, d):
    t = tt(sec)
    return np.minimum(t / max(a, 1e-4), 1.0) * np.exp(-t / d)


def save(name, x, peak=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("wrote", name, "%.2f s" % (len(x) / SR))


def place(buf, x, at):
    i = n_(at)
    j = min(len(buf), i + len(x))
    buf[i:j] += x[: j - i]


def modal(sec, freqs, decays, amps):
    t = tt(sec)
    out = np.zeros_like(t)
    for f, d, a in zip(freqs, decays, amps):
        out += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t / d)
    return out


def crumple(seed):
    r = np.random.default_rng(seed)
    sec = 1.1
    buf = np.zeros(n_(sec))
    # Thump: the hit itself, felt more than heard.
    t = tt(0.35)
    f = 70 + 50 * np.exp(-t / 0.05)
    thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(0.35, 0.002, 0.09)
    place(buf, thump * 1.0, 0.0)
    place(buf, lp(r.standard_normal(n_(0.12)), 900) * env(0.12, 0.001, 0.03) * 0.8, 0.0)
    # Buckling: sheet steel pops, each a damped inharmonic ring with a noisy edge.
    at = 0.03
    for k in range(r.integers(3, 5)):
        base = r.uniform(180, 420)
        ring = modal(0.32, [base, base * 2.31, base * 3.9, base * 5.4], [0.09, 0.06, 0.035, 0.02], [1.0, 0.6, 0.35, 0.2])
        edge = bp(r.standard_normal(n_(0.32)), 1500, 5000) * env(0.32, 0.001, 0.025)
        place(buf, (ring * 0.55 + edge * 0.5) * r.uniform(0.5, 0.9), at)
        at += r.uniform(0.05, 0.16)
    # Tear: a rasp of grinding metal, amplitude-modulated so it stutters.
    sec_t = r.uniform(0.35, 0.55)
    rasp = bp(r.standard_normal(n_(sec_t)), 700, 3200, 3)
    am = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * r.uniform(28, 45) * tt(sec_t)))
    place(buf, rasp * am * env(sec_t, 0.02, 0.18) * 0.45, at)
    return buf


def clank(seed):
    r = np.random.default_rng(seed)
    base = r.uniform(260, 520)
    ring = modal(0.6, [base, base * 1.58, base * 2.71, base * 4.2, base * 6.1], [0.14, 0.1, 0.07, 0.04, 0.025], [1.0, 0.8, 0.55, 0.35, 0.2])
    hit = hp(r.standard_normal(n_(0.6)), 2000) * env(0.6, 0.0005, 0.012)
    body = lp(r.standard_normal(n_(0.6)), 400) * env(0.6, 0.001, 0.04)
    x = ring * 0.6 + hit * 0.6 + body * 0.8
    # A second, smaller bounce.
    b2 = np.zeros_like(x)
    place(b2, x[: n_(0.3)] * 0.35, r.uniform(0.12, 0.2))
    return x + b2


def fire_crackle(sec=8.0):
    t = tt(sec)
    # Roar: brown-ish noise, low-passed, with a slow breathing swell.
    roar = lp(np.cumsum(rng.standard_normal(len(t))) * 0.02, 260)
    roar -= lp(roar, 30)
    swell = 0.75 + 0.25 * np.sin(2 * np.pi * 0.31 * t) * np.sin(2 * np.pi * 0.17 * t + 1.0)
    # Lick: band noise fluttering at flame rate.
    flick = bp(rng.standard_normal(len(t)), 300, 1400) * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 6.5 * t + np.sin(2 * np.pi * 0.9 * t) * 3)))
    x = roar / (np.std(roar) + 1e-9) * 0.5 * swell + flick / (np.std(flick) + 1e-9) * 0.16
    # Crackles: short bright pops at random (burning paint, rubber, glass).
    for _ in range(int(sec * 14)):
        at = rng.uniform(0, sec - 0.05)
        ln = rng.uniform(0.004, 0.02)
        pop = hp(rng.standard_normal(n_(ln)), rng.uniform(1500, 4000)) * env(ln, 0.0003, ln * 0.3)
        place(x, pop * rng.uniform(0.3, 1.2), at)
    # Seamless loop: crossfade the tail into the head.
    f = n_(0.6)
    ramp = np.linspace(0, 1, f)
    x[:f] = x[:f] * ramp + x[-f:] * (1 - ramp)
    return x[:-f]


if __name__ == "__main__":
    save("crumple", crumple(11))
    save("crumple_2", crumple(23))
    save("crumple_3", crumple(37))
    save("clank", clank(5))
    save("clank_2", clank(8))
    save("clank_3", clank(13))
    save("fire_crackle", fire_crackle(), 0.6)
