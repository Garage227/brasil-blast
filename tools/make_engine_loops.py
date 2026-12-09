#!/usr/bin/env python3
"""Recorded single-loop engines for Brasil Blast traffic and work vehicles (flat four, diesel),
replacing the synthesized flat4_*, four_* and diesel_* loops.

The game plays these loops at pitch = rpm / 2000 (vehicle/car_audio.gd), so each loop is a steady
stretch of a real engine varispeeded to what it would be at 2,000 rpm: at the recorded rpm the game
plays it back exactly as recorded, and around it the beat and exhaust tone move together like tape.

Sources (Sonniss #GameAudioGDC 2020, Pole Position Production; royalty-free, commercial use, no AI
training, never shipped raw): Volkswagen Van 1978 (air-cooled flat four, = Fusca/Kombi), Volvo 142 rally car
(inline four, onboard: sedans and cabs) and
Volvo F6 1979 tow truck (six-cylinder diesel, = buses, trucks, pickups).

Run:  python3 tools/make_engine_loops.py "D:/Downloads/Completed/Sonnis"   (ffmpeg, numpy, scipy)"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import import_sfx_library as L

G20 = L.G20
VAN = G20 + "Pole Position - Volkswagen Van 1978/Volkswagen_Van_t8_Ext_Start_Idle_Blips_Steady_in_Neutral_Off_XY_RSM191.wav"
VOLVO142 = G20 + "Pole Position - Volvo 142 Rally car/Volvo, 142, Rally, t1, Onbrd, Start, Slow, Drive, Stop, Reverse, Stop, Drive, Stop, Off, Interior, Left, DPA4061.wav"
F6 = G20 + "Pole Position - Volvo F6 1979 tow truck/Volvo_F6_Tow_Truck_t6_Onbrd_Drive_Steady_RPMs_Interior_DPA4021.wav"
REF_RPM = 2000.0
LOOP = 3.0
# name: (file, start s, recorded rpm (from the firing rate), lowpass Hz or 0, target active RMS dB)
# Firing rate read off the spectrum: van 78.5 s = 59.3 Hz (1,780 rpm), 69 s = 46.6 Hz (1,400 rpm);
# Volvo 142 141 s = 45.8 Hz (1,375 rpm), 166 s = 40 Hz (1,200 rpm); F6 41 s = 65 Hz (1,300 rpm), 71 s = 46.7 Hz (930 rpm).
LOOPS = {
    "flat4_on": (VAN, 78.6, 1780.0, 0, -9.1),
    "flat4_off": (VAN, 69.2, 1400.0, 2400, -12.0),
    "four_on": (VOLVO142, 141.5, 1375.0, 0, -7.8),
    "four_off": (VOLVO142, 166.2, 1200.0, 2000, -10.0),
    "diesel_on": (F6, 42.0, 1300.0, 0, -11.1),
    "diesel_off": (F6, 72.0, 930.0, 1800, -10.0),
}


def build(root, name, spec):
    f, t0, rpm, lp, rms = spec
    x = L.load(root, f)
    ratio = REF_RPM / rpm
    fade = 0.4
    need = (LOOP + fade) * ratio
    seg = x[int(t0 * L.SR):int((t0 + need) * L.SR)].astype(np.float64)
    seg = L.filt(seg, hp=25.0, lp=lp)
    seg = L.resample_pitch(seg, ratio)
    n = int(fade * L.SR)
    r = np.linspace(0, 1, n)[:, None]
    body = seg[n:].copy()
    body[-n:] = body[-n:] * (1 - r) + seg[:n] * r      # linear: the two ends are alike, equal-power would swell
    body *= 10 ** ((rms - L.active_rms_db(body)) / 20)
    L.save(name, body, -1.0)
    print("ok %-11s %.2fs from %.0f rpm (x%.2f)" % (name, len(body) / L.SR, rpm, ratio))


if __name__ == "__main__":
    root = sys.argv[1] if len(sys.argv) > 1 else "D:/Downloads/Completed/Sonnis"
    for k, v in LOOPS.items():
        build(root, k, v)
