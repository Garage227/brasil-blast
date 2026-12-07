#!/usr/bin/env python3
"""Per-car engine loops and driving one-shots, synthesised from scratch (no samples).
Run from the project root:  python3 tools/make_audio_cars.py   (needs numpy)
Engines are 3 s loops "recorded" at 2,000 rpm so CarAudio pitches them by rpm / 2000:
  v8      cross-plane V8 burble (rival, rádio-patrulha)
  flat4   air-cooled flat four, buzzy with fan whine (besouro bugs, the van)
  diesel  four-cylinder diesel with injector clatter (bus, truck, pickup)
  four    small inline four (cabs)
The inline six (hero, perua, sedã) stays in make_audio.py as engine_on / engine_off.
One-shots: backfire, shift, scrape, crash_heavy, glass."""
import os
import numpy as np
from make_audio import save, onepole_lp, hp, bandpass, env, noise, SR

rng = np.random.default_rng(1977)
N = SR * 3                       # 3 s: every firing rate below is a whole number of cycles
TT = np.arange(N) / SR
CRANK = 2000.0 / 60.0            # 33.3 Hz at 2000 rpm


def loop_fade(x, fade=600):
    x = x.copy()
    x[:fade] = x[:fade] * np.linspace(0, 1, fade) + x[-fade:] * np.linspace(1, 0, fade)
    return x[:-fade]


def harmonics(f0, amps, bright):
    x = np.zeros(N)
    for h, a in enumerate(amps, start=1):
        x += a * (bright if h > 2 else 1.0) * np.sin(2 * np.pi * f0 * h * TT + rng.uniform(0, 6.28))
    return x


def per_cycle(f, lo, hi, pattern=None):
    """Amplitude that changes every firing (pattern repeats per crank turn if given)."""
    cycles = int(round(f * N / SR))
    if pattern is not None:
        vals = np.tile(pattern, cycles // len(pattern) + 1)[:cycles] * rng.uniform(lo, hi, cycles)
    else:
        vals = rng.uniform(lo, hi, cycles)
    return np.repeat(vals, N // cycles + 1)[:N]


def v8(name, bright):
    f0 = CRANK * 4                                  # 133 Hz firing
    x = harmonics(f0, [1.0, 0.6, 0.45, 0.3, 0.2, 0.12, 0.08], bright)
    # Cross-plane: uneven pulses per bank give the lumpy burble at crank and half-crank rate.
    x += 0.9 * np.sin(2 * np.pi * CRANK * TT) + 0.6 * np.sin(2 * np.pi * CRANK * 0.5 * TT + 1.0)
    x *= per_cycle(f0, 0.7, 1.0, np.array([1.0, 0.72, 0.95, 0.6, 1.0, 0.8, 0.66, 0.9]))
    x += 0.3 * bright * onepole_lp(noise(N), 1800) * np.abs(np.sin(2 * np.pi * f0 * 0.5 * TT))
    x = onepole_lp(x, 1200 + 2200 * bright)
    save(name, loop_fade(x))


def flat4(name, bright):
    f0 = CRANK * 2                                  # 67 Hz firing
    x = harmonics(f0, [1.0, 0.35, 0.7, 0.25, 0.5, 0.18, 0.32, 0.12, 0.2], bright)   # odd-heavy: buzzy
    x *= per_cycle(f0, 0.8, 1.0)
    # Cooling-fan whine and tappet rattle.
    x += 0.10 * np.sin(2 * np.pi * CRANK * 18 * TT)
    rattle = bandpass(noise(N), 3200, q=3) * np.abs(np.sin(2 * np.pi * CRANK * 4 * TT)) ** 6
    x += (0.6 + 0.6 * bright) * rattle
    x = onepole_lp(x, 2200 + 2600 * bright)
    save(name, loop_fade(x))


def diesel(name, bright):
    f0 = CRANK * 2                                  # 67 Hz firing, big and slow
    x = harmonics(f0, [1.0, 0.7, 0.5, 0.35, 0.25, 0.15], 0.6 + 0.4 * bright)
    x += 0.7 * np.sin(2 * np.pi * CRANK * TT)
    x *= per_cycle(f0, 0.85, 1.0)
    # Injector clatter: a hard knock on every firing.
    knock = np.zeros(N)
    period = SR / f0
    k = 0.0
    while k < N - 400:
        i = int(k)
        knock[i:i + 300] += env(300, 0.0005, 0.012) * rng.uniform(0.7, 1.0)
        k += period
    x += (1.4 + bright) * bandpass(noise(N), 2600, q=2) * knock
    x = onepole_lp(x, 1600 + 1800 * bright)
    save(name, loop_fade(x))


def four(name, bright):
    f0 = CRANK * 2
    x = harmonics(f0, [1.0, 0.8, 0.3, 0.45, 0.15, 0.2, 0.08], bright)
    x *= per_cycle(f0, 0.88, 1.0)
    x += 0.2 * bright * onepole_lp(noise(N), 3000) * np.abs(np.sin(2 * np.pi * f0 * TT))
    x = onepole_lp(x, 2000 + 3000 * bright)
    save(name, loop_fade(x))


def backfire():
    n = int(SR * 0.45)
    x = noise(n) * env(n, 0.0005, 0.05)
    x = onepole_lp(x, 3500) * 1.6
    tt = np.arange(n) / SR
    x += 1.2 * np.sin(2 * np.pi * 70 * tt * (1 - 0.4 * tt)) * env(n, 0.001, 0.18)
    x += 0.5 * onepole_lp(noise(n), 400) * env(n, 0.01, 0.3)
    save("backfire", x)


def shift():
    n = int(SR * 0.22)
    tt = np.arange(n) / SR
    x = np.sin(2 * np.pi * 180 * tt) * env(n, 0.001, 0.03)
    x += 0.8 * bandpass(noise(n), 1400, q=6) * env(n, 0.0005, 0.02)
    x[int(SR * 0.07):] += 0.6 * (bandpass(noise(n), 900, q=5) * env(n, 0.0005, 0.025))[: n - int(SR * 0.07)]
    save("shift", x)


def scrape():
    n = int(SR * 0.7)
    tt = np.arange(n) / SR
    f = 1800 + 500 * np.sin(2 * np.pi * 11 * tt) + rng.uniform(-200, 200, n).cumsum() * 0.002
    x = bandpass(noise(n), f.mean(), q=8) * 2.0 + 0.4 * np.sin(2 * np.pi * np.cumsum(f) / SR)
    x += 0.8 * hp(noise(n), 4000) * (rng.uniform(0, 1, n) > 0.985)
    x *= env(n, 0.02, 0.5)
    save("scrape", x)


def crash_heavy():
    n = int(SR * 1.1)
    tt = np.arange(n) / SR
    x = 1.5 * onepole_lp(noise(n), 900) * env(n, 0.001, 0.25)
    x += 1.0 * np.sin(2 * np.pi * 55 * tt) * env(n, 0.001, 0.2)
    # Panels ringing.
    for f in [310, 487, 733, 1150]:
        x += 0.25 * np.sin(2 * np.pi * f * tt + rng.uniform(0, 6)) * env(n, 0.002, 0.35)
    x += 0.5 * bandpass(noise(n), 2400, q=3) * env(n, 0.001, 0.12)
    save("crash_heavy", x)


def glass():
    n = int(SR * 0.9)
    x = np.zeros(n)
    tt = np.arange(n) / SR
    for _ in range(26):
        at = int(rng.uniform(0, 0.35) * SR)
        m = n - at
        f = rng.uniform(2500, 7000)
        x[at:] += rng.uniform(0.2, 0.6) * np.sin(2 * np.pi * f * tt[:m]) * env(m, 0.0005, rng.uniform(0.03, 0.12))
    x += 0.6 * hp(noise(n), 3000) * env(n, 0.001, 0.06)
    save("glass", x)


if __name__ == "__main__":
    for kind, fn in [("v8", v8), ("flat4", flat4), ("diesel", diesel), ("four", four)]:
        fn(kind + "_on", 1.0)
        fn(kind + "_off", 0.25)
    backfire(); shift(); scrape(); crash_heavy(); glass()
