#!/usr/bin/env python3
"""Police siren for Brasil Blast, 1970s electro-mechanical wail (replaces make_sfx_hifi.siren, which
Daniel found too shrill, "agudo", 2026-12-09).

A rotor siren: one rounded tone sweeping slowly up and down (about 330 to 680 Hz, an octave lower
than before), only a few soft harmonics, a little beating from the second rotor and the motor's
hum under it, rolled off above 2 kHz and given a short street slap so it sits in the city instead
of in the ear. Seamless loop of exactly two cycles (4.8 s).

Run:  python3 tools/make_siren.py   (numpy, scipy) -> audio/siren.wav"""
import os, wave
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio", "siren.wav")
L, CYCLE = 4.8, 2.4


def main():
    n = int(L * SR)
    t = np.arange(n) / SR
    # Slow rise, slower fall (a rotor spinning up then coasting): skewed cosine.
    ph_c = 2 * np.pi * t / CYCLE
    sweep = 0.5 - 0.5 * np.cos(ph_c + 0.35 * np.sin(ph_c))
    f = 330.0 + 350.0 * sweep
    # Seamless: every partial must finish a whole number of cycles over the loop, or its phase
    # jumps at the seam (a click every 4.8 s, found by tools/fix_loops.py on 2026-12-10). Scale the
    # sweep a hair so the fundamental's cycle count is even, and detune the second rotor by whole
    # cycles instead of a ratio.
    cyc = f.sum() / SR
    f = f * (2 * round(cyc / 2) / cyc)
    cyc = f.sum() / SR
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = sum(np.sin(h * ph) / h ** 2.2 for h in range(1, 6))
    beat = round(cyc * 0.008)                                           # ~ +0.8 %, in whole cycles
    x += 0.35 * np.sin(ph * (1 + beat / cyc))                           # second rotor beating
    x += 0.12 * np.sin(ph * 0.5)                                        # motor body (cyc is even)
    x *= 0.85 + 0.15 * sweep                                           # louder at the top of the wail
    # Filter three copies and keep the middle one, so the filter's start-up never lands on the seam.
    x = sosfilt(butter(2, [180, 2000], "bandpass", fs=SR, output="sos"), np.tile(x, 3))[n:2 * n]
    # Street slap-back, wrapped around the loop so the seam stays clean.
    y = x.copy()
    for d, g in ((0.031, 0.32), (0.057, 0.22), (0.093, 0.14)):
        y += np.roll(x, int(d * SR)) * g
    y = y / np.abs(y).max() * 0.7
    with wave.open(OUT, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype("<i2").tobytes())
    print("siren", L, "s")


if __name__ == "__main__":
    main()
