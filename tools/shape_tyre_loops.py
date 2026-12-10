#!/usr/bin/env python3
"""Second pass on the tyre/road loops from tools/make_tyre_audio.py (Daniel 2026-12-10: "tire sound
still horrible and loud"). The roll and cobble loops came mostly from cabin recordings and carried
their energy under 150 Hz: a hollow boom under the engine, the "boxes rolling". This reshapes each
loop's spectrum on the circle (FFT of the whole loop, so the seam stays seamless): a high-pass around
the corner below, a presence lift where tyre roar lives, and re-levels to the same RMS.

    python3 tools/shape_tyre_loops.py            (run once after make_tyre_audio.py)
"""
import numpy as np, soundfile as sf

#            name          hp Hz  lift Hz   lift dB  rms dBFS
SHAPES = {
    "road_roll":     (160.0, 700.0, 5.0, -22.0),
    "road_roll_ext": (130.0, 800.0, 2.0, -22.0),
    "road_cobble":   (120.0, 600.0, 4.0, -24.0),
    "road_wet":      (200.0, 2500.0, 0.0, -23.0),
}


def shape(x, sr, hp, lift_hz, lift_db):
    X = np.fft.rfft(x, axis=0)
    f = np.fft.rfftfreq(x.shape[0], 1.0 / sr)
    g = 1.0 / np.sqrt(1.0 + (hp / np.maximum(f, 1.0)) ** 8)          # 4th-order high-pass magnitude
    g *= 10 ** (lift_db / 20.0 * np.exp(-0.5 * (np.log2(np.maximum(f, 1.0) / lift_hz) / 1.0) ** 2))
    g *= 1.0 / np.sqrt(1.0 + (f / 9000.0) ** 4)                       # no fizz above 9 kHz
    X *= g[:, None] if X.ndim == 2 else g
    return np.fft.irfft(X, n=x.shape[0], axis=0)


for name, (hp, lh, ld, rms) in SHAPES.items():
    p = "audio/%s.wav" % name
    x, sr = sf.read(p, always_2d=True)
    y = shape(x, sr, hp, lh, ld)
    cur = np.sqrt(np.mean(y ** 2))
    y *= 10 ** (rms / 20.0) / max(cur, 1e-9)
    pk = np.abs(y).max()
    if pk > 0.95:
        y *= 0.95 / pk
    sf.write(p, y if y.shape[1] > 1 else y[:, 0], sr, subtype="PCM_16")
    print("%-14s hp %4.0f Hz, +%.0f dB at %4.0f Hz, rms %.1f dBFS" % (name, hp, ld, lh, rms))
