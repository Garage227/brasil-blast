#!/usr/bin/env python3
"""Brasil Blast weapons, hits and car details at 44.1 kHz (round 2 audio pass): built in layers the
way a late-90s sound designer stacked samples on an AWE card (transient, crack, body, mechanism,
slap-back from the street) instead of one filtered noise burst. Three takes of each gun so a burst
never repeats itself. Overwrites the 22 kHz synth versions from make_audio.py.
Run:  python3 tools/make_sfx_hifi.py            (needs numpy, scipy)"""
import os, wave
import numpy as np
from scipy.signal import butter, lfilter, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
rng = np.random.default_rng(1974)


def n_(sec):
    return int(sec * SR)


def tt(sec):
    return np.arange(n_(sec)) / SR


def noise(sec):
    return rng.uniform(-1, 1, n_(sec))


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, "lowpass", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "highpass", fs=SR, output="sos"), x)


def dec(sec, tau, attack=0.0005):
    t = tt(sec)
    e = np.exp(-t / tau)
    a = n_(attack)
    if a > 0:
        e[:a] *= np.linspace(0, 1, a)
    return e


def pad(x, sec):
    y = np.zeros(n_(sec)); y[: len(x)] = x[: len(y)]
    return y


def street(x, amount=0.35, sec=None):
    """Slap-back off the buildings: a few early reflections and a short darkening tail."""
    sec = sec or len(x) / SR + 0.35
    y = pad(x, sec)
    for d, g in [(0.011, 0.45), (0.019, 0.35), (0.031, 0.28), (0.047, 0.22), (0.071, 0.15), (0.103, 0.1)]:
        k = n_(d)
        y[k:] += lp(pad(x, sec)[: len(y) - k], 5000) * g * amount
    tail = lp(noise(sec), 2500) * np.exp(-tt(sec) / 0.09) * amount * 0.15 * np.max(np.abs(x))
    return y + tail


def save(name, x, peak=0.89):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.max(np.abs(x)) or 1.0)
    x = np.tanh(x * 1.4) / np.tanh(1.4) * peak
    fade = min(len(x) // 4, n_(0.01))
    x[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(name, f"{len(x) / SR:.2f}s")


def gun(name, body_hz, crack_band, length, mech_hz, weight, takes=3):
    for k in range(takes):
        L = length * rng.uniform(0.95, 1.05)
        t = tt(L)
        click = hp(noise(L), 6000) * dec(L, 0.0006)
        crack = bp(noise(L), *crack_band) * dec(L, 0.012 * rng.uniform(0.85, 1.15)) * 1.3
        f = body_hz * (1.0 + 1.6 * np.exp(-t / 0.008)) * rng.uniform(0.94, 1.06)
        body = np.sin(2 * np.pi * np.cumsum(f) / SR) * dec(L, 0.045 * weight) * 1.1
        thump = lp(noise(L), 380) * dec(L, 0.035 * weight) * 2.0
        bolt = np.zeros(n_(L))
        m = bp(noise(0.05), mech_hz * 0.97, mech_hz * 1.03, 2) * dec(0.05, 0.012) * 0.5
        s0 = n_(0.006 + 0.004 * rng.random())
        bolt[s0: s0 + len(m)] += m[: len(bolt) - s0]
        x = click * 0.6 + crack + body + thump + bolt
        save(name if k == 0 else f"{name}_{k + 1}", street(x, 0.4))


def bullet_hit(takes=3):
    for k in range(takes):
        L = 0.28
        ring_f = rng.uniform(2200, 3600)
        x = hp(noise(L), 2500) * dec(L, 0.004) * 1.2
        x += np.sin(2 * np.pi * ring_f * tt(L)) * dec(L, 0.03) * 0.5
        x += np.sin(2 * np.pi * ring_f * 1.47 * tt(L)) * dec(L, 0.018) * 0.3
        x += lp(noise(L), 900) * dec(L, 0.01) * 0.8                  # the thud into the panel
        save("bullet_hit" if k == 0 else f"bullet_hit_{k + 1}", x)


def impact():
    L = 0.7
    t = tt(L)
    x = np.sin(2 * np.pi * np.cumsum(70 * np.exp(-t * 9) + 38) / SR) * dec(L, 0.09) * 1.6
    x += lp(noise(L), 2200) * dec(L, 0.04) * 1.2
    for f, g, tau in [(410, 0.5, 0.25), (1130, 0.35, 0.18), (2380, 0.3, 0.12), (3710, 0.2, 0.08)]:
        x += bp(noise(L), f * 0.98, f * 1.02, 2) * dec(L, tau) * g * 6      # panel modes ringing
    save("impact", street(x, 0.25))


def mine_drop():
    L = 0.5
    x = lp(noise(L), 1200) * dec(L, 0.02) * 0.9
    x += np.sin(2 * np.pi * 180 * tt(L)) * dec(L, 0.05) * 0.8
    tick = np.zeros(n_(L)); s = n_(0.18)
    tick[s: s + n_(0.04)] = bp(noise(0.04), 3000, 3400) * dec(0.04, 0.006) * 2
    s = n_(0.26)
    tick[s: s + n_(0.04)] += bp(noise(0.04), 3900, 4300) * dec(0.04, 0.006) * 2     # armed
    save("mine_drop", x + tick)


def tyre_squeal():
    L = 2.4
    t = tt(L)
    f = 820 + 90 * np.sin(2 * np.pi * 2.7 * t) + 40 * np.sin(2 * np.pi * 6.1 * t) + 25 * rng.standard_normal(len(t)).cumsum() / np.sqrt(len(t)) * 3
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.5 + np.sin(2 * np.pi * np.cumsum(f * 2.02) / SR) * 0.2
    rough = bp(noise(L), 700, 2600) * (0.6 + 0.4 * np.sin(2 * np.pi * 13 * t) ** 2)
    x = tone * (0.7 + 0.3 * np.sin(2 * np.pi * 4.3 * t)) + rough * 0.45
    x = lp(x, 2200, 2)                      # rubber, not a whistle: take the top off (playtest 1)
    fade = n_(0.2)
    x[:fade] = x[:fade] * np.linspace(0, 1, fade) + x[-fade:] * np.linspace(1, 0, fade)
    save("tyre_squeal", x[:-fade], 0.6)


def wind():
    L = 3.2
    t = tt(L)
    gust = 0.75 + 0.25 * np.sin(2 * np.pi * 0.31 * t) * np.sin(2 * np.pi * 0.83 * t + 1)
    x = (lp(noise(L), 350, 2) * 1.6 + bp(noise(L), 600, 2200) * 0.35) * gust
    fade = n_(0.25)
    x[:fade] = x[:fade] * np.linspace(0, 1, fade) + x[-fade:] * np.linspace(1, 0, fade)
    save("wind", x[:-fade], 0.7)


def siren():
    """Electro-mechanical wail of the period: a rotor tone with its own harmonics, rising and
    falling, a little beating from the second rotor. Loop of exactly two cycles."""
    L = 4.8
    t = tt(L)
    f = 900 - 260 * np.cos(2 * np.pi * t / 2.4)
    ph = np.cumsum(f) / SR
    x = sum(np.sin(2 * np.pi * h * ph) / h ** 1.1 for h in range(1, 8))
    x += 0.4 * np.sin(2 * np.pi * np.cumsum(f * 1.006) / SR)
    x = bp(x, 400, 4200)
    save("siren", x, 0.8)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    gun("mg_shot", 110, (1400, 4800), 0.22, 3200, 1.0)
    gun("turret_shot", 80, (900, 3600), 0.30, 2600, 1.4)
    gun("smg_shot", 170, (1800, 6000), 0.14, 3800, 0.7)
    bullet_hit(); impact(); mine_drop()   # tyres, wind: make_tyre_audio.py; siren: make_siren.py (2026-12-10)
