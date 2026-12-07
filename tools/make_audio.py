#!/usr/bin/env python3
"""Synthesises every sound in res://audio/ from scratch (no samples, no third-party audio).
Run from the project root:  python3 tools/make_audio.py   (needs numpy)
Sound effects and two original instrumental tracks in a 70s Brazilian soul-funk style
(drum kit, tamborim, cuíca-like slides, slap-ish bass, electric piano, brass stabs, wah guitar)."""
import wave, os
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "audio")
rng = np.random.default_rng(1974)


def save(name, x, sr=SR):
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) or 1.0
    x = np.tanh(x / peak * 1.2) / np.tanh(1.2) * 0.92
    data = (x * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes(data)
    print(name, f"{len(x)/sr:.2f}s")


def t(sec):
    return np.arange(int(sec * SR)) / SR


def onepole_lp(x, cutoff):
    """Simple one-pole low-pass; cutoff may be an array (time-varying)."""
    cutoff = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x); s = 0.0
    for i in range(len(x)):
        s += a[i] * (x[i] - s); y[i] = s
    return y


def hp(x, cutoff):
    return x - onepole_lp(x, cutoff)


def bandpass(x, f, q=4.0):
    """State-variable band-pass, f may vary over time."""
    f = np.broadcast_to(np.asarray(f, dtype=float), x.shape)
    y = np.empty_like(x); low = band = 0.0
    damp = 1.0 / q
    for i in range(len(x)):
        fc = 2 * np.sin(np.pi * min(f[i], SR / 6) / SR)
        low += fc * band
        high = x[i] - low - damp * band
        band += fc * high
        y[i] = band
    return y


def env(n, a, d, sustain=0.0):
    e = np.ones(n)
    na = max(1, int(a * SR)); e[:na] = np.linspace(0, 1, na)
    rest = n - na
    if rest > 0:
        e[na:] = sustain + (1 - sustain) * np.exp(-np.arange(rest) / (d * SR))
    return e


def saw(freq, n, phase=0.0):
    ph = (phase + np.cumsum(np.broadcast_to(freq, (n,)) / SR)) % 1.0
    return 2 * ph - 1


def noise(n):
    return rng.uniform(-1, 1, n)


# ------------------------------------------------------------------ engine and car
def engine(name, bright):
    # Inline-six at 2000 rpm: firing at 100 Hz. Exactly 100 cycles so the loop is seamless.
    n = SR  # 1.0 s
    tt = np.arange(n) / SR
    f0 = 100.0
    x = np.zeros(n)
    for h, amp in enumerate([1.0, 0.55, 0.42, 0.30, 0.22, 0.15, 0.10, 0.07], start=1):
        x += amp * (bright if h > 2 else 1.0) * np.sin(2 * np.pi * f0 * h * tt + rng.uniform(0, 6.28))
    # Half-order rumble (uneven firing) and per-cycle burble.
    x += 0.45 * np.sin(2 * np.pi * 50 * tt)
    cyc = np.repeat(rng.uniform(0.75, 1.0, 100), n // 100 + 1)[:n]
    x *= cyc
    x += 0.25 * bright * onepole_lp(noise(n), 2500) * np.abs(np.sin(2 * np.pi * f0 * tt))
    x = onepole_lp(x, 1800 + 2500 * bright)
    # Crossfade the ends for a clean loop.
    fade = 400
    x[:fade] = x[:fade] * np.linspace(0, 1, fade) + x[-fade:] * np.linspace(1, 0, fade)
    save(name, x[:n - fade])


def squeal():
    n = SR * 2
    tt = np.arange(n) / SR
    f = 950 + 120 * np.sin(2 * np.pi * 3.1 * tt) + 60 * np.sin(2 * np.pi * 7.3 * tt)
    x = bandpass(noise(n), f, q=18) * 3 + 0.3 * np.sin(2 * np.pi * np.cumsum(f) / SR)
    fade = 800
    x[:fade] = x[:fade] * np.linspace(0, 1, fade) + x[-fade:] * np.linspace(1, 0, fade)
    save("tyre_squeal", x[:n - fade])


def wind():
    n = SR * 2
    x = onepole_lp(noise(n), 400) + 0.3 * onepole_lp(noise(n), 1500)
    fade = 1000
    x[:fade] = x[:fade] * np.linspace(0, 1, fade) + x[-fade:] * np.linspace(1, 0, fade)
    save("wind", x[:n - fade])


# ------------------------------------------------------------------ weapons and impacts
def gunshot(name, length, body_hz, crack, tone):
    n = int(length * SR)
    x = noise(n) * env(n, 0.001, length * 0.18)
    x = onepole_lp(x, crack) + 0.6 * np.sin(2 * np.pi * body_hz * t(length)) * env(n, 0.001, length * 0.25)
    x += tone * hp(noise(n), 3000) * env(n, 0.0005, 0.01)
    save(name, x)


def explosion():
    n = int(2.2 * SR)
    e = env(n, 0.004, 0.45)
    x = onepole_lp(noise(n), 300 + 2500 * np.exp(-t(2.2) * 6)) * e * 2
    x += np.sin(2 * np.pi * np.cumsum(55 * np.exp(-t(2.2) * 1.5) + 25) / SR) * env(n, 0.002, 0.6) * 1.2
    x += onepole_lp(noise(n), 120) * env(n, 0.05, 0.9) * 2
    save("explosion", x)


def impact():
    n = int(0.45 * SR)
    x = np.sin(2 * np.pi * np.cumsum(90 * np.exp(-t(0.45) * 8) + 40) / SR) * env(n, 0.001, 0.08) * 1.5
    x += onepole_lp(noise(n), 1800) * env(n, 0.001, 0.05)
    x += bandpass(noise(n), 2400, 30) * env(n, 0.002, 0.12) * 3      # sheet-metal ring
    save("impact", x)


def ping():
    n = int(0.18 * SR)
    x = np.sin(2 * np.pi * 2900 * t(0.18)) * env(n, 0.0005, 0.03) + hp(noise(n), 2000) * env(n, 0.0005, 0.008)
    save("bullet_hit", x)


def clunk():
    n = int(0.3 * SR)
    x = np.sin(2 * np.pi * 160 * t(0.3)) * env(n, 0.001, 0.05) + onepole_lp(noise(n), 900) * env(n, 0.001, 0.03)
    x += 0.5 * np.sin(2 * np.pi * 1300 * t(0.3)) * env(n, 0.001, 0.06)   # arming tick
    save("mine_drop", x)


def chime():
    n = int(0.5 * SR); x = np.zeros(n)
    for start, f in [(0.0, 880), (0.09, 1318.5)]:
        i = int(start * SR); m = n - i
        x[i:] += np.sin(2 * np.pi * f * t(m / SR)) * env(m, 0.002, 0.12) + 0.3 * np.sin(4 * np.pi * f * t(m / SR)) * env(m, 0.002, 0.05)
    save("pickup", x)


def squelch():
    n = int(0.32 * SR)
    x = bandpass(noise(n), 1800, 2.5) * env(n, 0.003, 0.12) * 1.5
    x[: int(0.06 * SR)] += 0.6 * np.sign(np.sin(2 * np.pi * 1200 * t(0.06)))
    save("radio_squelch", x)


def siren():
    # Two-tone wail, 2.4 s loop: rises and falls between 650 and 1150 Hz.
    n = int(2.4 * SR)
    tt = np.arange(n) / SR
    f = 900 - 250 * np.cos(2 * np.pi * tt / 2.4)
    ph = np.cumsum(f) / SR
    x = np.sign(np.sin(2 * np.pi * ph)) * 0.5 + np.sin(2 * np.pi * ph)
    x = onepole_lp(x, 3000)
    save("siren", x)


def beeps():
    for name, f, d in [("beep", 880, 0.15), ("beep_go", 1760, 0.45), ("ui_click", 1500, 0.03)]:
        n = int(d * SR)
        x = np.sign(np.sin(2 * np.pi * f * t(d))) * 0.4 * env(n, 0.002, d * 0.6, 0.0)
        save(name, onepole_lp(x, 5000))


def phone():
    # Old wall phone: two bells alternating at 20 Hz, two rings.
    d = 3.0; n = int(d * SR); tt = t(d)
    gate = ((tt % 3.0) < 0.9) | (((tt % 3.0) > 1.2) & ((tt % 3.0) < 2.1))
    clap = np.sign(np.sin(2 * np.pi * 20 * tt))
    x = (np.sin(2 * np.pi * 1350 * tt) * (clap > 0) + np.sin(2 * np.pi * 1700 * tt) * (clap < 0)) * gate
    x = onepole_lp(x, 4000) * 0.8
    save("phone_ring", x)


# ------------------------------------------------------------------ music
def note_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def drum_kick():
    d = 0.32; n = int(d * SR)
    return np.sin(2 * np.pi * np.cumsum(45 + 110 * np.exp(-t(d) * 30)) / SR) * env(n, 0.001, 0.12)


def drum_snare():
    d = 0.22; n = int(d * SR)
    return hp(noise(n), 900) * env(n, 0.001, 0.06) * 0.9 + np.sin(2 * np.pi * 190 * t(d)) * env(n, 0.001, 0.04) * 0.5


def drum_hat(open_=False):
    d = 0.25 if open_ else 0.05; n = int(d * SR)
    return hp(noise(n), 6000) * env(n, 0.0005, d * 0.35) * 0.45


def tamborim():
    d = 0.06; n = int(d * SR)
    return (np.sin(2 * np.pi * 1100 * t(d)) * 0.5 + hp(noise(n), 3000) * 0.4) * env(n, 0.0005, 0.015)


def cuica(up=True):
    d = 0.28; n = int(d * SR)
    f = np.linspace(380, 720, n) if up else np.linspace(700, 420, n)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.25 * np.sin(4 * np.pi * np.cumsum(f) / SR)
    return x * env(n, 0.02, 0.09) * 0.35


def place(buf, sample, at, gain=1.0):
    i = int(at * SR)
    if i >= len(buf):
        return
    m = min(len(sample), len(buf) - i)
    buf[i:i + m] += sample[:m] * gain


def epiano(midis, d):
    n = int(d * SR); tt = t(d); x = np.zeros(n)
    for m in midis:
        f = note_hz(m)
        x += (np.sin(2 * np.pi * f * tt) + 0.25 * np.sin(2 * np.pi * 2 * f * tt) * np.exp(-tt * 9)) * env(n, 0.003, 0.5)
    return x * (1 + 0.15 * np.sin(2 * np.pi * 5.5 * tt)) * 0.18


def bass(m, d):
    n = int(d * SR)
    x = saw(note_hz(m), n) * env(n, 0.002, 0.16, 0.35)
    return onepole_lp(x, 300 + 1400 * np.exp(-t(d) * 18)) * 0.9


def brass(midis, d):
    n = int(d * SR); x = np.zeros(n)
    for m in midis:
        f = note_hz(m)
        x += saw(f * 1.003, n) + saw(f * 0.997, n, 0.3)
    return onepole_lp(x, 900 + 2200 * env(n, 0.02, 0.15, 0.3)) * env(n, 0.015, 0.2, 0.4) * 0.12


def wah(m, d, sweep):
    n = len(sweep)
    x = saw(note_hz(m), n) + saw(note_hz(m + 7), n, 0.5)
    return bandpass(x, sweep, q=6) * env(n, 0.001, 0.03) * 0.5


def track(name, bpm, bars, prog, bassline, intensity):
    beat = 60.0 / bpm
    s16 = beat / 4
    total = bars * 4 * beat
    buf = np.zeros(int(total * SR) + SR)
    kick, snare, hat, ohat, tam = drum_kick(), drum_snare(), drum_hat(), drum_hat(True), tamborim()
    kick_pat = [0, 3, 8, 10] if intensity > 0.5 else [0, 7, 10]
    tam_pat = [2, 3, 6, 9, 11, 14, 15]
    for bar in range(bars):
        b0 = bar * 4 * beat
        section_b = (bar // 4) % 2 == 1
        for step in range(16):
            at = b0 + step * s16
            swing = s16 * 0.12 if step % 2 == 1 else 0.0
            if step in kick_pat:
                place(buf, kick, at, 1.0)
            if step in (4, 12):
                place(buf, snare, at, 0.85)
            if step % 2 == 0:
                place(buf, hat, at + swing, 0.7 if step % 4 == 2 else 0.45)
            if step == 14 and bar % 2 == 1:
                place(buf, ohat, at + swing, 0.6)
            if step in tam_pat:
                place(buf, tam, at + swing, 0.55 * intensity + 0.2)
        if bar % 2 == 1:
            place(buf, cuica(bar % 4 == 1), b0 + 2.5 * beat, 0.9)
        chord = prog[bar % len(prog)]
        # E-piano: offbeat stabs.
        for st in ([1.5, 3.5] if not section_b else [0.75, 1.5, 2.75, 3.5]):
            place(buf, epiano(chord, beat * 0.9), b0 + st * beat, 1.0)
        # Bass: one-bar riff over the chord root.
        root = chord[0] - 24
        for step, off, dur in bassline:
            place(buf, bass(root + off, s16 * dur), b0 + step * s16, 1.0)
        # Wah guitar on 16ths in the B section (and lightly in A for the run track).
        if section_b or intensity > 0.6:
            for step in range(16):
                if step % 4 in (1, 3):
                    wn = int(s16 * 0.9 * SR)
                    sweep = 500 + 1800 * (0.5 + 0.5 * np.sin(np.linspace(0, np.pi, wn)))
                    place(buf, wah(chord[1] - 12, wn / SR, sweep), b0 + step * s16, 0.35 if section_b else 0.2)
        # Brass hits at the end of each 4-bar phrase.
        if bar % 4 == 3:
            place(buf, brass([chord[0], chord[1] + 12, chord[2] + 12], beat * 0.4), b0 + 3.0 * beat, 1.0)
            place(buf, brass([chord[0] + 2, chord[1] + 14, chord[2] + 12], beat * 0.9), b0 + 3.5 * beat, 1.0)
    buf = buf[: int(total * SR)]
    # Tail of the loop folds back to the start so it repeats without a click.
    save(name, buf)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    engine("engine_on", 1.0)
    engine("engine_off", 0.25)
    squeal(); wind()
    gunshot("mg_shot", 0.16, 140, 4000, 0.6)
    gunshot("turret_shot", 0.24, 90, 2500, 0.4)
    gunshot("smg_shot", 0.10, 220, 5000, 0.5)
    explosion(); impact(); ping(); clunk(); chime(); squelch(); siren(); beeps(); phone()
    # Oficina (hub): laid-back Em9 - A13 vamp, 96 bpm.
    track("music_oficina", 96, 16, [[64, 67, 71, 74], [57, 64, 66, 71]],
          [(0, 0, 3), (3, 12, 1), (6, 7, 2), (8, 0, 2), (10, 10, 1), (11, 12, 1), (14, 7, 2)], 0.4)
    # Perseguição (runs): driving Dm9 - G7 - Bb - A7, 116 bpm.
    track("music_perseguicao", 116, 16, [[62, 65, 69, 72], [55, 65, 71, 74], [58, 65, 69, 74], [57, 64, 67, 73]],
          [(0, 0, 2), (2, 0, 1), (3, 12, 1), (5, 0, 1), (6, 10, 2), (8, 0, 1), (9, 3, 1), (10, 5, 2), (12, 7, 1), (14, 12, 1), (15, 10, 1)], 0.9)
