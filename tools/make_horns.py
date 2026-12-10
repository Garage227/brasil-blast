"""Car and bus horns for street traffic (AI plan phase 2, 2026-12-10). Synthesised, no library:
a 1970s electric car horn is a buzzing diaphragm on two notes a third apart; a bus air horn is
lower and breathier. Writes audio/car_horn(_2,_3).wav, car_horn_long.wav, bus_horn.wav as 44.1 kHz
16-bit mono at about -18 dBFS RMS (the one-shot level in tools/sfx_ref_levels.json).
Swap for recorded horns from the Sonniss bundle when the audio pass gets to it (same names).
Run: python3 -I tools/make_horns.py"""
import os, sys, wave
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
rng = np.random.default_rng(1974)


def lowpass(x, fc):
    a = np.exp(-2 * np.pi * fc / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def note(f, dur, buzz=0.55, droop=0.0):
    t = np.arange(int(dur * SR)) / SR
    f_t = f * (1.0 - droop * t / max(dur, 1e-3)) * (1 + 0.004 * np.sin(2 * np.pi * 31 * t))
    ph = 2 * np.pi * np.cumsum(f_t) / SR
    saw = 2 * ((ph / (2 * np.pi)) % 1.0) - 1          # diaphragm buzz: bright
    sq = np.sign(np.sin(ph))
    sig = buzz * saw + (1 - buzz) * sq
    return np.tanh(2.2 * sig)


def env(n, att=0.012, rel=0.05):
    e = np.ones(n)
    a, r = int(att * SR), int(rel * SR)
    e[:a] = np.linspace(0, 1, a)
    e[-r:] *= np.linspace(1, 0, r)
    return e


def horn(dur, f1=415.0, f2=520.0, fc=2600.0, droop=0.01):
    s = note(f1, dur, droop=droop) + 0.85 * note(f2, dur, droop=droop)
    s = lowpass(s, fc) - 0.6 * lowpass(s, 180.0)          # band-limit: small trumpet horn
    s += 0.02 * rng.standard_normal(len(s))
    return s * env(len(s))


def air_horn(dur):
    s = note(233.0, dur, buzz=0.8, droop=0.03) + 0.9 * note(294.0, dur, buzz=0.8, droop=0.03)
    s = lowpass(s, 1700.0) - 0.5 * lowpass(s, 120.0)
    s += 0.06 * lowpass(rng.standard_normal(len(s)), 3000.0)  # air
    return s * env(len(s), 0.05, 0.12)


def gap(sec):
    return np.zeros(int(sec * SR))


def write(name, s, rms_db=-18.0):
    s = s / (np.sqrt(np.mean(s ** 2)) + 1e-9) * 10 ** (rms_db / 20)
    peak = np.max(np.abs(s))
    if peak > 0.94:
        s *= 0.94 / peak
    pcm = (np.clip(s, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(name, "%.2f s" % (len(s) / SR))


write("car_horn", np.concatenate([horn(0.32), gap(0.05)]))
write("car_horn_2", np.concatenate([horn(0.14, 440, 550), gap(0.09), horn(0.22, 440, 550), gap(0.05)]))
write("car_horn_3", np.concatenate([horn(0.2, 370, 466, 2200), gap(0.05)]))       # tired Fusca horn
write("car_horn_long", np.concatenate([horn(1.1, 415, 520, droop=0.02), gap(0.05)]))
write("bus_horn", np.concatenate([air_horn(0.85), gap(0.08)]))
