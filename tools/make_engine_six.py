#!/usr/bin/env python3
"""Recorded straight-six for the Ventania SS and the Perua Brava (feel pass Phase 4, D4: each car
its own sound). Same method as make_engine_rec.py, but the source is our own recorded V8 layers
(audio/v8rec_on_1000.wav, v8rec_off_900.wav, already cut from the Sonniss take) and the pulses
are laid down at a six's firing rate (3 per revolution instead of 4), evenly, with the low end
thinned and a little rasp kept: smoother and higher than the V8 at the same rpm.

Run:  python3 tools/make_engine_six.py      (numpy, ffmpeg)
Out:  audio/sixrec_on_<rpm>.wav, audio/sixrec_off_<rpm>.wav (same rpm layers as the V8)"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_engine_rec as R

CYL = 6
AUD = R.OUT


def build(kind, src_name, src_rpm, layers, rng):
    x = R.load(os.path.join(AUD, src_name + ".wav"))
    f0 = src_rpm * 8 / 120.0
    x = x - R.lowpass(x, 22.0)
    marks = R.pulse_marks(x, f0)
    print(f"{kind}: {len(marks)} pulses from {src_name}")
    for rpm in layers:
        f = rpm * CYL / 120.0
        y = R.psola(x, marks, f, R.LOOP + 0.25, rng)
        y = y - 0.35 * R.lowpass(y, 180.0)              # less chest than the V8
        if kind == "off":
            y = R.lowpass(y, 1900.0 + rpm * 0.3)
        gain = -2.0 + 3.0 * np.log2(rpm / layers[0]) * 0.5
        R.save(f"sixrec_{kind}_{rpm}", R.loopify(y), gain)


if __name__ == "__main__":
    rng = np.random.default_rng(1968)
    build("on", "v8rec_on_1000", 1000.0, R.ON_LAYERS, rng)
    build("off", "v8rec_off_900", 900.0, R.OFF_LAYERS, rng)
