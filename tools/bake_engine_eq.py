#!/usr/bin/env python3
"""Bake the engine voicing EQ into the engine loops (audio rebuild, 2026-12-10).

Revision 2 of the mix (2026-12-09) put an EQ10 on an "Engines" bus: the recorded loops carry almost
all their energy under 320 Hz and read as quiet at any level. The rebuild drops that bus (engines,
tyres and wind of one car now share the PlayerCar or Traffic bus, and a bus EQ would have lifted
the skid screech too), so the same curve is applied to the files instead. The filter runs in the
frequency domain over the whole loop, which is circular, so the loops stay seamless.

Run ONCE after tools/make_engine_rec.py / make_engine_loops.py regenerate the raw loops:
    python3 tools/bake_engine_eq.py            (numpy, soundfile)
Every layer of one engine gets the same gain, so the crossfades between rpm layers keep their balance."""
import glob, os
import numpy as np
import soundfile as sf

AUDIO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
BANDS = [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
GAIN = [-6.0, -2.0, 0.0, 0.0, 5.0, 8.0, 8.0, 5.0, 2.0, 0.0]      # was Sfx.CARS_EQ
FAMILIES = ["v8rec_*", "sixrec_*", "engine_o*", "v8_o*", "flat4_o*", "four_o*", "diesel_o*"]


def eq(x, sr):
    X = np.fft.rfft(x, axis=0)
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / sr), 1.0)
    g = np.interp(np.log2(f), np.log2(BANDS), GAIN)
    return np.fft.irfft(X * (10 ** (g / 20))[:, None] if X.ndim > 1 else X * 10 ** (g / 20), len(x), axis=0)


for fam in FAMILIES:
    files = sorted(glob.glob(os.path.join(AUDIO, fam + ".wav")))
    outs = []
    for p in files:
        x, sr = sf.read(p)
        outs.append((p, eq(x, sr), sr))
    peak = max(np.abs(y).max() for _, y, _ in outs)
    for p, y, sr in outs:
        sf.write(p, y * (0.89 / peak), sr, subtype="PCM_16")
    print(fam, len(files), "files, family gain %.1f dB" % (20 * np.log10(0.89 / peak)))
