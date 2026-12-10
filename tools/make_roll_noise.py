#!/usr/bin/env python3
"""Tyre roll as shaped noise (Daniel 2026-12-10: "tune it down and make closer to white brown noise";
the recorded rolls read as "rolling rocks"). A tyre on asphalt at speed is a broadband roar with no
events in it, so the loop is made in the frequency domain: a brown/pink spectrum, band-limited, with
a soft hump where tyre roar sits, random phases. Built on the loop's own FFT bins, so it is seamless
by construction and has no grit, ticks or seams at all.

    python3 tools/make_roll_noise.py         -> audio/road_roll.wav (your car), audio/road_roll_ext.wav (others)
"""
import numpy as np, soundfile as sf

SR = 44100


def roar(seconds, tilt_db_oct, hp, lp, hump_hz, hump_db, rms_db, seed):
    n = int(seconds * SR)
    f = np.fft.rfftfreq(n, 1 / SR)
    ff = np.maximum(f, 1.0)
    # tilt: -6 dB/oct = brown, -3 = pink, 0 = white (power spectrum slope, as amplitude)
    mag = ff ** (tilt_db_oct / 6.0206)
    mag *= 1.0 / np.sqrt(1.0 + (hp / ff) ** 6)
    mag *= 1.0 / np.sqrt(1.0 + (ff / lp) ** 4)
    mag *= 10 ** (hump_db / 20.0 * np.exp(-0.5 * (np.log2(ff / hump_hz) / 0.9) ** 2))
    mag[0] = 0.0
    rng = np.random.default_rng(seed)
    out = []
    for ch in range(2):          # decorrelated stereo: a wide, soft bed rather than a point
        ph = rng.uniform(0, 2 * np.pi, len(f))
        x = np.fft.irfft(mag * np.exp(1j * ph), n=n)
        out.append(x)
    x = np.stack(out, axis=1)
    x *= 10 ** (rms_db / 20) / np.sqrt(np.mean(x ** 2))
    return x


if __name__ == "__main__":
    # Your car: mostly brown (dark, soft rumble) with a little body around 300-500 Hz.
    sf.write("audio/road_roll.wav", roar(6.0, -4.5, 60, 4500, 380, 4.0, -22.0, 11).astype(np.float32), SR, subtype="PCM_16")
    # Other cars passing: pinker and brighter, so a car going by reads as tyre hiss.
    sf.write("audio/road_roll_ext.wav", roar(6.0, -3.0, 120, 7000, 900, 3.0, -22.0, 23).astype(np.float32), SR, subtype="PCM_16")
    print("wrote audio/road_roll.wav, audio/road_roll_ext.wav")
