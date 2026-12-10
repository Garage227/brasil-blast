#!/usr/bin/env python3
"""Tyres, road and wind for Brasil Blast, from real recordings (audio rebuild, 2026-12-10).

Daniel, playtest 2026-12-10: "tires sound like rolling boxes". The old set was a 2.4 s synthetic
squeal with a 13 Hz roughness and a 4.3 Hz wobble, a 4 s gravel-skid loop with a 16 dB step at its
seam (it played on every cobbled street), and a 12 s cabin bed cut from town driving whose bumps
came round every 12 s. Nothing rolled. This tool builds the four tyre layers CarAudio mixes from
the physics (see vehicle/car_audio.gd), plus the cabin road bed and the wind at speed.

  road_roll       cabin road roar: the long-term spectrum of real onboard drives (FLYSOUND BMW 520i
                  QUAD onboard, Pole Position Pontiac Firebird 1969 interior) with the engine's
                  harmonics smoothed out, rendered as circular noise: a perfect loop, no bumps
  road_roll_ext   the same from outside, from a roadside pass-by at its closest (Sound Sower #4)
  road_wet        wet asphalt hiss (Soundholder, Cars In Motion, wet asphalt 28)
  road_cobble     paralelepípedo: dense irregular low thumps, rate set by the game from speed
  tyre_scrub      rubber hum before a slide: the skid's own grains, darker and less tonal
  tyre_skid       the full screech: grains from the steady part of the BMW onboard skid
  tyre_chirp_N    short wheelspin/lock-up chirps (BMW exterior launches), one-shots
  kerb_thump_N    suspension thumps (Ivo Vicic, Honda Accord over speed bumps), one-shots
  wind            air past the car at speed (spectrum of Ivo Vicic strong wind, smoothed, slow gusts)

Granular loops are overlap-added on a circle (grain positions wrap modulo the loop length), so
every loop is seamless by construction; tools/fix_loops.py checks them.

Run:  python3 tools/make_tyre_audio.py "D:/Downloads/Completed/Sonnis"      (numpy, soundfile, ffmpeg)"""
import os, subprocess, sys, tempfile
import numpy as np
import soundfile as sf

SR = 44100
ROOT = sys.argv[1] if len(sys.argv) > 1 else "D:/Downloads/Completed/Sonnis"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
G20 = "Sonniss.com - GDC 2020 - Game Audio Bundle"
SRC = {
    "bmw_int": f"{G20}/FLYSOUND - BMW 520i/BMW1502 BMW 520i Exhaust Rear Bumper Interior QUAD Drive Skid.wav",
    "bmw_ext": f"{G20}/FLYSOUND - BMW 520i/BMW1104 BMW 520i Spot A Start Fast Drive with Aggressive Starts and Stops with Skids Stop.wav",
    "pontiac": f"{G20}/Pole Position - Pontiac Firebird 1969/Pontiac, Firebird, t9, Onbrd, Medium, Drive, Various, Interior, AMBEO3.wav",
    "wet": f"{G20}/Soundholder - Cars In Motion - Wet Asphalt/wet asphalt 28 medium speed passby long stereo D100.wav",
    "bumps": f"{G20}/Ivo Vicic - Honda Accord Type S/21 Driving situation 03_speed bumps on road_Interior_suburbs_stereo_position 03.wav",
    "passby": f"{G20}/Sound Sower - Vehicles Pass-by/4 MKH8020, Vehicles, traffic, cars, road, rural, single, moderate speed, MKH8020 4.wav",
    "wind": f"{G20}/Ivo Vicic - Wind/63 Wind strong_indoor_attick window near field 02.wav",
}
rng = np.random.default_rng(1974)
_cache = {}


def load(key):
    """Mono float at 44.1 kHz (ffmpeg downmixes and resamples the 96 kHz, multi-channel originals)."""
    if key not in _cache:
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as t:
            tmp = t.name
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(ROOT, SRC[key]), "-ac", "1",
                        "-ar", str(SR), "-c:a", "pcm_f32le", tmp], check=True)
        _cache[key], _ = sf.read(tmp)
        os.remove(tmp)
    return _cache[key]


def save(name, x, rms_db):
    """Level-match to a reference RMS (dBFS) so the catalogue's levels keep their meaning."""
    x = x - np.mean(x)
    x = x * (10 ** (rms_db / 20) / (np.sqrt(np.mean(x ** 2)) + 1e-12))
    peak = np.abs(x).max()
    if peak > 0.97:
        x *= 0.97 / peak
    sf.write(os.path.join(OUT, name + ".wav"), x, SR, subtype="PCM_16")
    print("%-14s %5.2f s  rms %5.1f dBFS" % (name, len(x) / SR, 20 * np.log10(np.sqrt(np.mean(x ** 2)))))


def band(x, lo=None, hi=None):
    """Zero-phase brick-ish filter in the frequency domain (circular: fine for loops)."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = np.ones_like(f)
    if lo:
        g *= 1 / (1 + (lo / np.maximum(f, 1e-3)) ** 4)
    if hi:
        g *= 1 / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * g, len(x))


def envelope(x, frames=None, smooth_oct=1 / 3):
    """Long-term magnitude spectrum of x (median over 4096-sample frames), smoothed in fractional
    octaves so tonal peaks (engine firing harmonics, a bird) melt into the broadband roar."""
    n = 4096
    win = np.hanning(n)
    idx = frames if frames is not None else range(0, len(x) - n, n // 2)
    mags = np.array([np.abs(np.fft.rfft(x[i:i + n] * win)) for i in idx])
    m = np.median(mags, axis=0)
    f = np.fft.rfftfreq(n, 1 / SR)
    out = np.empty_like(m)
    for k, fk in enumerate(f):
        lo, hi = fk * 2 ** (-smooth_oct / 2), fk * 2 ** (smooth_oct / 2)
        sel = (f >= lo) & (f <= max(hi, lo + 12))
        out[k] = np.sqrt(np.mean(m[sel] ** 2))
    return f, out


def circular_noise(f_env, mag, seconds, mod_hz=(0.3, 3.0), mod_db=1.5):
    """Noise of length `seconds` whose spectrum follows (f_env, mag), with a slow random level
    texture of +-mod_db. Built in the frequency domain, so it loops perfectly."""
    n = int(seconds * SR)
    f = np.fft.rfftfreq(n, 1 / SR)
    target = np.interp(f, f_env, mag)
    ph = rng.uniform(0, 2 * np.pi, len(f))
    x = np.fft.irfft(target * np.exp(1j * ph), n)
    # Slow texture: band-limited random curve, also circular.
    M = np.zeros(len(f), complex)
    sel = (f >= mod_hz[0]) & (f <= mod_hz[1])
    M[sel] = rng.normal(size=sel.sum()) + 1j * rng.normal(size=sel.sum())
    mod = np.fft.irfft(M, n)
    mod = mod / (np.abs(mod).max() + 1e-12) * mod_db
    return x * 10 ** (mod / 20)


def frames_where(x, t0, t1, keep=0.6):
    """Frame starts in [t0, t1) s, dropping the loudest (1-keep) share: revs, thumps, door slams."""
    n = 4096
    idx = list(range(int(t0 * SR), min(int(t1 * SR), len(x) - n), n // 2))
    lv = np.array([np.mean(x[i:i + n] ** 2) for i in idx])
    cut = np.quantile(lv, keep)
    return [i for i, l in zip(idx, lv) if l <= cut and l > 1e-8]


def granular_loop(x, windows, seconds, grain=0.12, hop=0.03, pitch_jit=0.012, lo=350, hi=9000):
    """Overlap-add Hann grains taken at random from `windows` [(t0, t1) s] onto a circle of
    `seconds`: a continuous, seamless texture with none of the source's pulsing."""
    n = int(seconds * SR)
    g = int(grain * SR)
    out = np.zeros(n)
    win = np.hanning(g)
    pos = 0
    src = band(x, lo, hi)
    spans = [(int(a * SR), int(b * SR) - g - 8) for a, b in windows]
    weights = np.array([b - a for a, b in spans], float)
    weights /= weights.sum()
    while pos < n + g:
        a, b = spans[rng.choice(len(spans), p=weights)]
        s = rng.integers(a, max(a + 1, b))
        r = 1.0 + rng.uniform(-pitch_jit, pitch_jit)
        idx = s + np.arange(g) * r
        gr = np.interp(idx, np.arange(len(src)), src) * win
        k = (pos + np.arange(g)) % n
        np.add.at(out, k, gr)
        pos += int(hop * SR * rng.uniform(0.8, 1.2))
    return out


def onsets(x, thr_db=12.0, min_gap=0.25):
    """Times (s) where the 10 ms level jumps thr_db over the previous 60 ms."""
    w = int(0.01 * SR)
    lv = np.array([10 * np.log10(np.mean(x[i:i + w] ** 2) + 1e-12) for i in range(0, len(x) - w, w)])
    out, last = [], -1e9
    for i in range(6, len(lv)):
        if lv[i] - np.max(lv[i - 6:i]) > thr_db and lv[i] > np.max(lv) - 40 and (i * w / SR) - last > min_gap:
            out.append(i * w / SR)
            last = i * w / SR
    return out


def cut(x, t, length, fade_in=0.004, fade_out=0.08):
    a = int(t * SR)
    y = x[a:a + int(length * SR)].copy()
    fi, fo = int(fade_in * SR), int(fade_out * SR)
    y[:fi] *= np.linspace(0, 1, fi)
    y[-fo:] *= np.linspace(1, 0, fo) ** 2
    return y


def main():
    # --- Roll: the cabin's road roar --------------------------------------------------------
    bi, po = load("bmw_int"), load("pontiac")
    # Cruising stretches (the BMW take's first 300 s are mostly driving, its last 40 s skids).
    fr_b = frames_where(bi, 20, 300)
    fr_p = frames_where(po, 5, len(po) / SR - 5)
    f, eb = envelope(bi, fr_b)
    _, ep = envelope(po, fr_p)
    # Geometric mean of the two cars, then drop the engine's sub rumble (the engine loops own it)
    # and tilt a little towards the 300 Hz-1.5 kHz "tyre on asphalt" band.
    env = np.sqrt(eb * ep)
    env *= 1 / (1 + (90 / np.maximum(f, 1)) ** 3)
    env *= 1 + 0.6 * np.exp(-0.5 * (np.log2(np.maximum(f, 1) / 700) / 0.9) ** 2)
    save("road_roll", circular_noise(f, env, 8.0, mod_db=1.2), -20.0)

    # --- Roll from outside: the closest second of a roadside pass-by --------------------------
    pb = load("passby")
    w = int(0.25 * SR)
    lv = [np.mean(pb[i:i + w] ** 2) for i in range(0, len(pb) - w, w)]
    top = int(np.argmax(lv)) * w
    f2, e2 = envelope(pb, list(range(max(0, top - SR // 2), min(len(pb) - 4096, top + SR // 2), 1024)))
    e2 *= 1 / (1 + (120 / np.maximum(f2, 1)) ** 3)
    save("road_roll_ext", circular_noise(f2, e2, 6.0, mod_db=1.5), -20.0)

    # --- Wet asphalt: the hiss of the pass-by in the rain ------------------------------------
    we = load("wet")
    lv = [np.mean(we[i:i + w] ** 2) for i in range(0, len(we) - w, w)]
    top = int(np.argmax(lv)) * w
    f3, e3 = envelope(we, list(range(max(0, top - SR), min(len(we) - 4096, top + SR), 1024)))
    e3 *= 1 / (1 + (400 / np.maximum(f3, 1)) ** 3)          # the hiss, not the car
    save("road_wet", circular_noise(f3, e3, 6.0, mod_hz=(0.5, 4.0), mod_db=2.5), -22.0)

    # --- Cobbles: dense irregular low thumps on top of the roll ------------------------------
    # At 50 km/h a car crosses ~90 setts a second per wheel: heard as a coarse rumble, not as clicks.
    # Built at a base rate of 38 thumps/s; the game pitches it with speed (rate and brightness).
    n = int(4.0 * SR)
    x = np.zeros(n)
    t = 0.0
    thump = np.exp(-np.arange(int(0.03 * SR)) / (0.006 * SR))
    while t < 4.0:
        i = int(t * SR)
        amp = rng.uniform(0.35, 1.0)
        k = (i + np.arange(len(thump))) % n
        np.add.at(x, k, amp * thump * rng.normal(size=len(thump)))
        t += rng.exponential(1 / 38.0)
    x = band(x, 60, 900)
    x += 0.35 * band(rng.normal(size=n), 150, 2500) * np.std(x)  # grit between the stones
    save("road_cobble", x, -22.0)

    # --- Skid and scrub from the BMW onboard skid (steady screech at ~690 Hz) ----------------
    steady = [(332.4, 332.75), (333.55, 333.85), (335.45, 335.75), (336.75, 336.9), (337.75, 338.7), (339.8, 340.05)]
    save("tyre_skid", granular_loop(bi, steady, 5.0, grain=0.14, hop=0.035), -18.0)
    softer = [(331.2, 331.65), (334.3, 334.9), (339.2, 339.7), (330.4, 330.85)]
    sc = granular_loop(bi, softer, 5.0, grain=0.18, hop=0.045, pitch_jit=0.03, lo=250, hi=4000)
    save("tyre_scrub", sc, -22.0)

    # --- Chirps: launches and lock-ups from the exterior take --------------------------------
    be = load("bmw_ext")
    for k, (t0, ln) in enumerate([(6.0, 0.9), (98.45, 0.45), (111.38, 0.5), (145.25, 0.75)]):
        y = band(cut(be, t0, ln, 0.006, 0.12), 300, 9000)
        save("tyre_chirp" if k == 0 else "tyre_chirp_%d" % (k + 1), y, -18.0)

    # --- Kerb and pothole thumps --------------------------------------------------------------
    bu = load("bumps")
    hits = onsets(band(bu, 30, 400), 10.0, 0.6)[:12]
    takes = 0
    for t0 in hits:
        y = band(cut(bu, max(0.0, t0 - 0.01), 0.45, 0.003, 0.2), 30, 3000)
        takes += 1
        save("kerb_thump" if takes == 1 else "kerb_thump_%d" % takes, y, -16.0)
        if takes == 4:
            break

    # --- Wind at speed ------------------------------------------------------------------------
    wi = load("wind")
    fw, ew = envelope(wi, frames_where(wi, 2, len(wi) / SR - 2, keep=0.8), smooth_oct=1 / 2)
    save("wind", circular_noise(fw, ew, 6.0, mod_hz=(0.15, 1.2), mod_db=3.0), -20.0)


if __name__ == "__main__":
    main()
