#!/usr/bin/env python3
"""Nitro sounds, synthesised from scratch (no samples). Run from the project root:
    py tools/make_nitro_audio.py      (needs numpy)
  nitro_burn  2 s loop: a blowtorch roar through the pipes (rumble flutter + hiss), played while it burns
  nitro_kick  the tranco: a low whump and a crack as the bottle lights
  nitro_cut   cut-off: a hiss release and a couple of pops
  nitro_boil  overheat: a gargling sputter and a steam hiss"""
import numpy as np
from make_audio import save, onepole_lp, hp, bandpass, env, noise, SR

rng = np.random.default_rng(1979)


def loop_fade(x, fade=900):
    x = x.copy()
    x[:fade] = x[:fade] * np.linspace(0, 1, fade) + x[-fade:] * np.linspace(1, 0, fade)
    return x[:-fade]


def burn():
    n = SR * 2 + 900
    tt = np.arange(n) / SR
    roar = onepole_lp(noise(n), 420) * 3.0
    # Flutter: the flame chuffs at ~28 Hz with a slower wobble, so it reads as fire, not wind.
    flutter = 0.65 + 0.35 * np.sin(2 * np.pi * 28 * tt) * (0.6 + 0.4 * np.sin(2 * np.pi * 3.5 * tt))
    hiss = hp(noise(n), 3000) * 0.35
    body = bandpass(noise(n), 160, 1.5) * 1.4
    x = roar * flutter + hiss + body * flutter
    save("nitro_burn", loop_fade(x))


def kick():
    n = int(SR * 1.1)
    tt = np.arange(n) / SR
    f = 95 * np.exp(-tt * 4.0) + 38
    thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.004, 0.22) * 1.6
    crack = onepole_lp(noise(n), 5000) * env(n, 0.0005, 0.035) * 1.3
    whoosh = onepole_lp(noise(n), 900) * env(n, 0.06, 0.35) * 1.1
    save("nitro_kick", thump + crack + whoosh)


def cut():
    n = int(SR * 0.7)
    x = hp(noise(n), 1800) * env(n, 0.002, 0.18) * 0.6
    for at, g in [(0.05, 1.0), (0.21, 0.7), (0.38, 0.45)]:
        i = int(at * SR)
        m = int(SR * 0.08)
        x[i:i + m] += onepole_lp(noise(m), 2500) * env(m, 0.0005, 0.02) * g * 1.8
    save("nitro_cut", x)


def boil():
    n = int(SR * 1.6)
    tt = np.arange(n) / SR
    gargle = onepole_lp(noise(n), 600) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * (11 + 6 * tt) * tt))) * 1.5
    steam = hp(noise(n), 2500) * env(n, 0.05, 0.6) * 0.7
    x = (gargle + steam) * env(n, 0.01, 0.7)
    for at in [0.1, 0.33, 0.62, 0.9]:
        i = int(at * SR)
        m = int(SR * 0.06)
        x[i:i + m] += onepole_lp(noise(m), 2000) * env(m, 0.0005, 0.02) * 1.4
    save("nitro_boil", x)


if __name__ == "__main__":
    burn(); kick(); cut(); boil()
