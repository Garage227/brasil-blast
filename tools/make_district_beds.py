#!/usr/bin/env python3
"""Brasil Blast district beds (chapter 1 slice, 2026-12-06): what makes Porto, Aterro and Lapa sound
like themselves under the city bed. All synthesised here, nothing sampled, so nothing to clear.
  sea_bed      Guanabara surf on the Aterro seawall / Porto quays: slow swells of washed noise (loop)
  ship_horn    a freighter at the Mauá quays, far off, with the bay's slap-back (one-shot, 2 takes)
  samba_bar    a botequim two blocks away in Lapa at night: surdo, tamborim, pandeiro and a cavaco
               strum through a wall, plus a murmur of talk (loop)
Run:  python3 tools/make_district_beds.py            (needs numpy, scipy)"""
import os, wave
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
rng = np.random.default_rng(1974)


def n_(sec):
    return int(sec * SR)


def tt(sec):
    return np.arange(n_(sec)) / SR


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, "lowpass", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "highpass", fs=SR, output="sos"), x)


def smooth_noise(sec, rate):
    """Slow random control signal in 0..1 (rate = changes per second)."""
    k = max(2, int(sec * rate) + 2)
    pts = rng.uniform(0, 1, k)
    x = np.interp(np.linspace(0, k - 1, n_(sec)), np.arange(k), pts)
    return lp(x, rate * 0.7, 1)


def loop_seam(x, fade=1.5):
    """Crossfade the tail into the head so the loop has no seam."""
    f = n_(fade)
    head, tail = x[..., :f], x[..., -f:]
    w = np.linspace(0, 1, f)
    x = x[..., : -f].copy()
    x[..., :f] = head * w + tail * (1 - w)
    return x


def save(name, st, peak=0.7):
    st = st / (np.max(np.abs(st)) + 1e-9) * peak
    if st.ndim == 1:
        st = np.stack([st, st])
    data = (np.clip(st.T, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("wrote", name)


def sea_bed(sec=40.0):
    chans = []
    for c in range(2):
        out = np.zeros(n_(sec))
        t = 0.0
        while t < sec:
            # One swell: rises 2-3 s, breaks, washes back over 3-4 s.
            rise, fall = rng.uniform(1.8, 3.0), rng.uniform(3.0, 4.5)
            dur = rise + fall
            env = np.concatenate([np.linspace(0, 1, n_(rise)) ** 2, np.exp(-np.linspace(0, 4, n_(fall)))])
            body = bp(rng.uniform(-1, 1, env.size), 120, 1400) * 0.8 + bp(rng.uniform(-1, 1, env.size), 1500, 5000) * 0.35 * env
            seg = body * env * rng.uniform(0.6, 1.0)
            i0 = n_(t)
            i1 = min(out.size, i0 + seg.size)
            out[i0:i1] += seg[: i1 - i0]
            t += dur * rng.uniform(0.55, 0.8)
        out += lp(rng.uniform(-1, 1, out.size), 300) * 0.25     # the bay's constant low wash
        chans.append(out)
    st = np.stack(chans)
    st = st * 0.8 + st[::-1] * 0.2
    return loop_seam(st)


def ship_horn(seed):
    r = np.random.default_rng(seed)
    sec = 6.5
    t = tt(sec)
    f0 = r.uniform(68, 82)
    blast = r.uniform(2.2, 3.2)
    env = np.clip(t / 0.25, 0, 1) * np.clip((blast - t) / 0.4, 0, 1)
    tone = np.zeros_like(t)
    for h, a in [(1, 1.0), (2, 0.55), (3, 0.35), (4, 0.2), (5, 0.12), (6, 0.07)]:
        tone += a * np.sin(2 * np.pi * f0 * h * t * (1 + 0.002 * np.sin(2 * np.pi * 4.5 * t)))
    tone += 0.6 * np.sin(2 * np.pi * f0 * 1.26 * t)       # the second whistle, a third up
    tone = lp(tone * env, 900)
    # Far away across the water: high end gone, two slap-backs off the warehouses.
    out = tone.copy()
    for d, g in [(0.42, 0.35), (1.1, 0.18)]:
        k = n_(d)
        out[k:] += tone[:-k] * g
    out = lp(out, 650) + lp(rng.uniform(-1, 1, out.size), 200) * 0.01
    st = np.stack([out, np.roll(out, n_(0.012))])
    fade = np.clip((sec - t) / 1.0, 0, 1)
    return st * fade


def samba_bar(sec=32.0):
    bpm = 100.0
    beat = 60.0 / bpm
    out = np.zeros(n_(sec))
    def hit(at, x, g=1.0):
        i0 = n_(at)
        if i0 >= out.size:
            return
        i1 = min(out.size, i0 + x.size)
        out[i0:i1] += x[: i1 - i0] * g
    surdo = np.sin(2 * np.pi * 58 * tt(0.6)) * np.exp(-tt(0.6) / 0.18)
    surdo_mute = np.sin(2 * np.pi * 62 * tt(0.2)) * np.exp(-tt(0.2) / 0.05)
    tamb = bp(rng.uniform(-1, 1, n_(0.08)), 2500, 6000) * np.exp(-tt(0.08) / 0.015) + np.sin(2 * np.pi * 820 * tt(0.08)) * np.exp(-tt(0.08) / 0.02)
    pand = bp(rng.uniform(-1, 1, n_(0.06)), 4000, 9000) * np.exp(-tt(0.06) / 0.02)
    chords = [[220, 277, 330, 415], [196, 247, 294, 370], [165, 208, 247, 311], [220, 262, 330, 392]]
    def strum(fs):
        x = np.zeros(n_(0.25))
        for k, f in enumerate(fs):
            tk = tt(0.25)
            s = np.sign(np.sin(2 * np.pi * f * tk)) * np.exp(-tk / 0.07)
            x[n_(0.008 * k):] += s[: x.size - n_(0.008 * k)] * 0.3
        return bp(x, 300, 3000)
    b = 0
    t = 0.0
    while t < sec:
        bar = int(b // 2)
        hit(t, surdo_mute, 0.6)
        hit(t + beat, surdo, 1.0)
        for s16 in range(8):
            ts = t + s16 * beat / 4
            hit(ts, pand, 0.35 if s16 % 2 else 0.6)
            if s16 in (0, 3, 6) or (b % 2 and s16 in (2, 5)):
                hit(ts, tamb, 0.45)
            if s16 in (0, 3, 4, 6):
                hit(ts, strum(chords[bar % 4]), 0.5)
        t += 2 * beat
        b += 1
    # Through a wall two blocks away: lows kept, highs dulled, a little room.
    out = lp(out, 1800)
    room = out.copy()
    for d, g in [(0.03, 0.4), (0.07, 0.25), (0.13, 0.15)]:
        k = n_(d)
        room[k:] += out[:-k] * g
    talk = bp(rng.uniform(-1, 1, out.size), 250, 1600) * (0.35 + 0.65 * smooth_noise(sec, 3.0)) * 0.5
    mix = room * 0.8 + talk * 0.35
    st = np.stack([mix, lp(np.roll(mix, n_(0.015)), 1500)])
    return loop_seam(st)


if __name__ == "__main__":
    save("sea_bed", sea_bed(), 0.6)
    save("ship_horn", ship_horn(11), 0.7)
    save("ship_horn_2", ship_horn(23), 0.7)
    save("samba_bar", samba_bar(), 0.6)
