#!/usr/bin/env python3
"""Brasil Blast UI and small one-shots at 44.1 kHz (chapter 1 polish, 2026-12-07): replaces the last
22 kHz synth placeholders from make_audio.py. Same layered approach as make_sfx_hifi.py: each sound
is a few physical parts (a bell's inharmonic partials, a clapper, a lever's thud and click) rather
than one filtered tone, so they sit with the recorded engines and the score.
  phone_ring     1970s desk phone: two-gong electromechanical bell, ~20 Hz clapper, 1 s burst + ring-out
  beep, beep_go  start countdown: a small dashboard-speaker tone, the "go" an octave up and longer
  ui_click       a bakelite push switch
  shift          gear lever: rubber-boot thud and the gate's metal click
  pickup         cash: a register bell "ching" and the coin drawer
  radio_squelch  police/crew radio key-up: squelch tail of band-limited hiss with the relay click
  backfire       rocket back-blast: pressure thump and a ragged flame tail
  glass          windscreen pane breaking: crack, shards, tinkle-out
  scrape         steel on asphalt: band noise through moving resonances
Run:  python3 tools/make_ui_sfx_hifi.py            (needs numpy, scipy)"""
import os, wave
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
rng = np.random.default_rng(1977)


def t_(sec):
    return np.arange(int(sec * SR)) / SR


def noise(sec):
    return rng.standard_normal(int(sec * SR))


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, "lowpass", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "highpass", fs=SR, output="sos"), x)


def env(sec, tau, attack=0.002):
    t = t_(sec)
    a = np.clip(t / max(attack, 1e-5), 0.0, 1.0)
    return a * np.exp(-t / tau)


def fade(x, ms_in=1.0, ms_out=8.0):
    n_in = max(1, int(ms_in * SR / 1000))
    n_out = max(1, int(ms_out * SR / 1000))
    x = x.copy()
    x[:n_in] *= np.linspace(0.0, 1.0, n_in)
    x[-n_out:] *= np.linspace(1.0, 0.0, n_out)
    return x


def place(dst, src, at):
    i = int(at * SR)
    n = min(len(src), len(dst) - i)
    if n > 0:
        dst[i:i + n] += src[:n]


def save(name, x, peak=0.89, drive=1.0):
    """`drive` = tanh soft saturation, set so each sound is within ~1.5 dB of the 22 kHz one it
    replaces (the callers' dB offsets were mixed against those)."""
    x = np.asarray(x, dtype=np.float64)
    x = x / max(np.max(np.abs(x)), 1e-9)
    x = fade(np.tanh(x * drive) / np.tanh(drive))
    x = x * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print("wrote", name, round(len(x) / SR, 2), "s")


def bell_strike(f0, sec, tau):
    """One hit on a steel gong: inharmonic partials, the high ones dying first."""
    t = t_(sec)
    out = np.zeros_like(t)
    for ratio, amp, tk in [(1.0, 1.0, 1.0), (2.76, 0.55, 0.55), (5.40, 0.30, 0.30), (8.93, 0.14, 0.18)]:
        out += amp * np.sin(2 * np.pi * f0 * ratio * t + rng.uniform(0, 6.28)) * np.exp(-t / (tau * tk))
    return out


def phone_ring():
    sec = 3.0
    x = np.zeros(int(sec * SR))
    rate = 20.0                                   # clapper strikes per second, alternating gongs
    n = int(1.0 * rate)
    for k in range(n):
        f0 = 1180.0 if k % 2 == 0 else 1410.0
        hit = bell_strike(f0 * rng.uniform(0.997, 1.003), 1.9, 0.55) * rng.uniform(0.85, 1.0)
        tick = hp(noise(0.004), 3000) * env(0.004, 0.0008, 0.0002) * 0.25
        place(x, hit, k / rate)
        place(x, tick, k / rate)
    x += hp(noise(sec), 2000) * 0.0015                                   # a little room
    x = lp(x, 7000)
    return x


def beep(f, sec):
    t = t_(sec)
    tone = np.sin(2 * np.pi * f * t) + 0.18 * np.sin(2 * np.pi * 2 * f * t) + 0.07 * np.sin(2 * np.pi * 3 * f * t)
    a = np.clip(t / 0.004, 0, 1) * np.clip((sec - t) / 0.03, 0, 1)
    x = bp(tone * a, 300, 5000)                    # small dash speaker
    return x


def ui_click():
    x = np.zeros(int(0.06 * SR))
    place(x, bp(noise(0.012), 1800, 7000) * env(0.012, 0.0015, 0.0002), 0.0)
    place(x, bp(noise(0.02), 500, 2500) * env(0.02, 0.003, 0.0003) * 0.6, 0.012)
    place(x, np.sin(2 * np.pi * 2300 * t_(0.02)) * env(0.02, 0.003) * 0.25, 0.0)
    return x


def shift():
    sec = 0.26
    x = np.zeros(int(sec * SR))
    thud = lp(noise(0.12), 260, 3) * env(0.12, 0.035, 0.003) * 1.6
    thud += np.sin(2 * np.pi * 95 * t_(0.12)) * env(0.12, 0.03, 0.002) * 0.8
    place(x, thud, 0.0)
    place(x, bp(noise(0.03), 2500, 9000) * env(0.03, 0.004, 0.0002) * 0.9, 0.055)      # gate click
    place(x, bell_strike(3100, 0.08, 0.02) * 0.10, 0.055)
    return x


def pickup():
    sec = 0.6
    x = np.zeros(int(sec * SR))
    place(x, bell_strike(2093.0, 0.55, 0.16) * 0.9, 0.0)                             # register bell
    place(x, bell_strike(2637.0, 0.45, 0.12) * 0.35, 0.004)
    for k in range(5):                                                                 # coin drawer
        place(x, bp(noise(0.02), 1500, 6000) * env(0.02, 0.004, 0.0003) * rng.uniform(0.15, 0.3), 0.07 + k * 0.035 + rng.uniform(0, 0.01))
    place(x, lp(noise(0.08), 400) * env(0.08, 0.02, 0.002) * 0.5, 0.06)
    return x


def radio_squelch():
    sec = 0.34
    t = t_(sec)
    hiss = bp(noise(sec), 400, 3200, 3) * (0.35 + 0.65 * np.clip((0.26 - t) / 0.26, 0, 1))
    hiss *= np.clip(t / 0.003, 0, 1) * np.clip((0.30 - t) / 0.01, 0, 1)
    x = hiss * (1.0 + 0.15 * np.sin(2 * np.pi * 120 * t))                             # hum through the PA
    place(x, bp(noise(0.006), 1500, 6000) * env(0.006, 0.001, 0.0001) * 3.0, 0.0)      # relay in
    place(x, bp(noise(0.006), 1500, 6000) * env(0.006, 0.001, 0.0001) * 2.0, 0.30)     # and out
    return x


def backfire():
    sec = 0.55
    x = np.zeros(int(sec * SR))
    place(x, lp(noise(0.25), 180, 3) * env(0.25, 0.06, 0.002) * 2.4, 0.0)               # thump
    place(x, np.sin(2 * np.pi * 48 * t_(0.2)) * env(0.2, 0.06, 0.003) * 1.0, 0.0)
    tail = bp(noise(0.5), 300, 4000) * env(0.5, 0.12, 0.01)
    tail *= 1.0 + 0.6 * np.sign(np.sin(2 * np.pi * 31 * t_(0.5)))                      # ragged flame
    place(x, tail * 0.5, 0.01)
    place(x, hp(noise(0.02), 2500) * env(0.02, 0.003, 0.0002) * 0.8, 0.0)               # crack
    return x


def glass():
    sec = 1.0
    x = np.zeros(int(sec * SR))
    place(x, hp(noise(0.05), 1500, 3) * env(0.05, 0.008, 0.0002) * 2.0, 0.0)            # crack
    place(x, bp(noise(0.3), 2000, 9000) * env(0.3, 0.06, 0.001) * 0.9, 0.0)             # burst
    for k in range(70):                                                                # shards
        at = 0.01 + rng.exponential(0.14)
        if at > sec - 0.1:
            continue
        f = rng.uniform(2500, 9500)
        g = np.sin(2 * np.pi * f * t_(0.06)) * env(0.06, rng.uniform(0.006, 0.02), 0.0002)
        place(x, g * rng.uniform(0.05, 0.3) * np.exp(-at / 0.35), at)
    return x


def scrape():
    sec = 0.75
    t = t_(sec)
    base = bp(noise(sec), 600, 6000, 2)
    res = np.zeros_like(t)
    for f0, drift in [(1400, 180), (2300, 260), (3700, 300)]:
        f = f0 + drift * np.sin(2 * np.pi * rng.uniform(2, 5) * t)
        ph = 2 * np.pi * np.cumsum(f) / SR
        res += np.sin(ph) * 0.25
    grit = (np.abs(noise(sec)) > 2.2) * noise(sec) * 0.6
    x = (base + res * (0.5 + 0.5 * np.abs(base)) + grit)
    x *= np.clip(t / 0.01, 0, 1) * np.clip((sec - t) / 0.25, 0, 1)
    return x


if __name__ == "__main__":
    save("phone_ring", phone_ring(), 0.92, 3.1)
    save("beep", beep(880.0, 0.15), 0.92, 2.4)
    save("beep_go", beep(1760.0, 0.45), 0.92, 2.4)
    save("ui_click", ui_click(), 0.90, 5.0)
    save("shift", shift(), 0.92, 2.0)
    save("pickup", pickup(), 0.92, 2.0)
    save("radio_squelch", radio_squelch(), 0.92, 2.4)
    save("backfire", backfire(), 0.92, 1.0)
    save("glass", glass(), 0.92, 4.8)
    save("scrape", scrape(), 0.92, 3.1)
