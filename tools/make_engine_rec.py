#!/usr/bin/env python3
"""Recorded V8 for Brasil Blast, built from one take in Daniel's Sonniss #GameAudioGDC bundle
(SoundBits "Cars - Mad Mustang Mercury", royalty-free, commercial use, no AI training).

A real engine is a train of firing pulses ringing through the exhaust. Pitch-shifting a single
loop moves that ringing too (the "chipmunk" rev); here each firing pulse is cut out as a grain
and the grains are laid down again at the firing rate of the target rpm (pitch-synchronous
overlap-add). The exhaust colour stays put while the beat speeds up, like the real car.
The game crossfades the layers by rpm and pitch-scales each only a little around its own rpm.

Run:  python3 tools/make_engine_rec.py "E:/Dev/Sonniss.com-GDC2026-GameAudioBundle"   (numpy, ffmpeg)
Out:  audio/v8rec_on_<rpm>.wav, audio/v8rec_off_<rpm>.wav  (44.1 kHz mono 16-bit, 3 s seamless loops)"""
import os, subprocess, sys, wave
import numpy as np

SR = 44100
SRC = sys.argv[1] if len(sys.argv) > 1 else "E:/Dev/Sonniss.com-GDC2026-GameAudioBundle"
TAKE = "SoundBits - Cars - Mad Mustang Mercury/VEHCar_Various Driving at Slow Speed 15 06_SNDBTS_CRS-MMM.wav"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
CYL = 8                       # firing pulses per two revolutions
ON_LAYERS = [1000, 2200, 3800, 5600]
OFF_LAYERS = [900, 2500, 4800]
# Source stretches of the take: (start s, length s, firing rate estimate Hz).
ON_SRC = (3.0, 2.4, 69.0)     # pulling away under load, about 1,030 rpm
OFF_SRC = (17.0, 4.0, 45.0)   # settled at idle, about 680 rpm
LOOP = 3.0


def load(path):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32).astype(np.float64)


def lowpass(x, fc):
    a = 1.0 - np.exp(-2 * np.pi * fc / SR)
    y = np.empty_like(x); s = 0.0
    for i in range(len(x)):
        s += a * (x[i] - s); y[i] = s
    return y


def pulse_marks(x, f0):
    """One mark per firing pulse: the peak of the low-passed signal in each expected period."""
    env = lowpass(np.abs(lowpass(x, f0 * 3.0)), f0 * 4.0)
    period = SR / f0
    marks = []
    i = int(np.argmax(env[: int(period)]))
    while i + period * 1.4 < len(x):
        lo, hi = int(i + period * 0.7), int(i + period * 1.35)
        j = lo + int(np.argmax(env[lo:hi]))
        marks.append(j); i = j
    return np.array(marks)


def psola(x, marks, target_f, seconds, rng):
    """Re-lay the source pulses at the target firing rate. Source pulses are taken in order (the
    cross-plane V8's uneven beat survives), with slight jitter so the loop never sounds machined."""
    n = int(seconds * SR)
    y = np.zeros(n + SR)
    src_period = np.median(np.diff(marks))
    tgt_period = SR / target_f
    half = int(max(min(src_period * 0.6, tgt_period), 0.003 * SR))
    win = np.hanning(2 * half + 1)
    t = float(half)
    k = 1
    while t < n:
        m = marks[k]
        g = x[m - half: m + half + 1]
        if len(g) == len(win):
            pos = int(t)
            y[pos - half: pos + half + 1] += g * win * rng.uniform(0.92, 1.08)
        t += tgt_period * rng.uniform(0.985, 1.015)
        k += 1
        if k >= len(marks) - 1:
            k = 1
    return y[:n]


def loopify(x, fade=0.25):
    """Crossfade the last `fade` seconds into the start: a seamless loop of len(x) - fade."""
    f = int(fade * SR)
    body = x[:-f].copy()
    ramp = np.linspace(0, 1, f)
    body[:f] = body[:f] * ramp + x[-f:] * (1 - ramp)
    return body


def save(name, x, gain_db):
    x = x - np.mean(x)
    x = x / (np.sqrt(np.mean(x ** 2)) + 1e-9) * 10 ** (gain_db / 20) * 0.12
    x = np.clip(x, -0.98, 0.98)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(name, f"{len(x) / SR:.2f}s")


def build(kind, src, layers, take, rng):
    start, length, f0 = src
    seg = take[int(start * SR): int((start + length) * SR)]
    seg = seg - lowpass(seg, 22.0)            # rumble below the firing rate is the mic, not the car
    marks = pulse_marks(seg, f0)
    est = SR / np.median(np.diff(marks))
    print(f"{kind}: {len(marks)} pulses, firing {est:.1f} Hz = {est * 120 / CYL:.0f} rpm")
    for rpm in layers:
        f = rpm * CYL / 120.0
        y = psola(seg, marks, f, LOOP + 0.25, rng)
        if kind == "off":
            y = lowpass(y, 1800.0 + rpm * 0.25)          # throttle shut: duller, softer
        # Higher revs get louder and brighter on their own; keep layers close so the crossfade is smooth.
        gain = -2.0 + 3.0 * np.log2(rpm / layers[0]) * 0.5
        save(f"v8rec_{kind}_{rpm}", loopify(y), gain)


if __name__ == "__main__":
    take = load(os.path.join(SRC, TAKE))
    rng = np.random.default_rng(1974)
    build("on", ON_SRC, ON_LAYERS, take, rng)
    build("off", OFF_SRC, OFF_LAYERS, take, rng)
