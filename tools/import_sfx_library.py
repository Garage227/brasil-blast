#!/usr/bin/env python3
"""Brasil Blast SFX pass from Daniel's recorded libraries (Sonniss #GameAudioGDC bundles on E:\\Dev).

Every game sound listed in RECIPES is rebuilt from recorded sources: each take is cut out of a
library file (by time, or found automatically by onset detection), filtered, optionally stacked
with other layers (a gun = crack + body + mechanism + street slap), faded and level-matched to the
sound it replaces, so the mix calls in code (Sfx.at(..., volume_db)) keep their meaning.
Takes land as name.wav, name_2.wav ... name_N.wav (Sfx plays a random one, never the same twice).

Licence: Sonniss GDC bundles are royalty-free for commercial use; no AI training; never ship the raw
files as they come (we only ship processed cuts inside the game). Log every source in docs/COMPLIANCE.md
(this script prints the list with --sources).

Run:  python3 tools/import_sfx_library.py <library root> [--only mg_shot,glass] [--dry] [--sources]
      (needs ffmpeg, numpy, scipy). The library root is the folder that holds the bundles, e.g.
      "E:/Dev" on Daniel's PC; recipe paths are relative to it."""
import os, sys, subprocess, wave, json
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "audio")
RNG = np.random.default_rng(1974)
B26 = "Sonniss.com-GDC2026-GameAudioBundle/"


# ---------------------------------------------------------------------------------------------
# Building blocks
# ---------------------------------------------------------------------------------------------

_cache = {}
REF = json.load(open(os.path.join(HERE, "sfx_ref_levels.json")))


def load(root, rel, ch=1):
    """Whole file as float32 (n, ch) at 44.1 kHz. Cached: a recipe cuts many takes out of one file."""
    key = (rel, ch)
    if key not in _cache:
        p = os.path.join(root, rel)
        r = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-ac", str(ch), "-ar", str(SR), "-f", "f32le", "-"],
                           capture_output=True, check=True)
        _cache[key] = np.frombuffer(r.stdout, np.float32).reshape(-1, ch).copy()
    return _cache[key]


def env_db(x, hop=256):
    m = np.abs(x).max(1)
    e = np.sqrt(np.convolve(m ** 2, np.ones(hop) / hop, "same"))[::hop]
    return 20 * np.log10(e + 1e-9), hop


def onsets(x, thr_db=-30.0, min_gap=0.25, rise_db=12.0):
    """Start times (s) of distinct hits: a frame that jumps rise_db over the last ~50 ms and sits within
    thr_db of the file's loudest frame. Returns [(t, level_db_rel_to_max)]."""
    db, hop = env_db(x)
    top = db.max()
    out, last = [], -9.0
    back = max(1, int(0.05 * SR / hop))
    for i in range(back, len(db)):
        t = i * hop / SR
        if db[i] > top + thr_db and db[i] - db[i - back] > rise_db and t - last > min_gap:
            seg = db[i:i + int(0.15 * SR / hop)]
            out.append((t, float(seg.max() - top)))
            last = t
    return out


def _sos(kind, f, order=2):
    return butter(order, f, kind, fs=SR, output="sos")


def filt(x, hp=0.0, lp=0.0, order=2):
    if hp > 0:
        x = sosfilt(_sos("highpass", hp, order), x, axis=0)
    if lp > 0:
        x = sosfilt(_sos("lowpass", min(lp, SR * 0.45), order), x, axis=0)
    return x


def fades(x, fin=0.003, fout=0.05):
    n = len(x)
    a = min(n, int(fin * SR))
    b = min(n, int(fout * SR))
    if a > 0:
        x[:a] *= np.linspace(0, 1, a)[:, None]
    if b > 0:
        x[n - b:] *= (np.linspace(1, 0, b) ** 2)[:, None]
    return x


def resample_pitch(x, ratio):
    """Varispeed (tape-style): ratio > 1 = higher and shorter."""
    if abs(ratio - 1.0) < 1e-3:
        return x
    n = int(len(x) / ratio)
    src = np.arange(n) * ratio
    return np.stack([np.interp(src, np.arange(len(x)), x[:, c]) for c in range(x.shape[1])], 1)


def soft_clip(x, drive=1.0):
    if drive <= 1.0:
        return x
    return np.tanh(x * drive) / np.tanh(drive)


def street(x, amount=0.3):
    """Slap-back off the facades: three early reflections and a short dark tail (same idea as
    make_sfx_hifi.street) so dry library shots sit in a Rio street, not a studio."""
    if amount <= 0:
        return x
    y = np.concatenate([x, np.zeros((int(0.25 * SR), x.shape[1]), np.float32)])
    for d, g in ((0.023, 0.45), (0.041, 0.3), (0.067, 0.22)):
        k = int(d * SR)
        y[k:k + len(x)] += filt(x, lp=3500.0) * g * amount
    return y


def active_rms_db(x):
    """Loudness of the part that sounds (frames within 30 dB of the peak), so a short shot and a
    long tail compare fairly."""
    db, hop = env_db(x)
    keep = db > db.max() - 30
    m = np.abs(x).max(1)
    e = np.sqrt(np.convolve(m ** 2, np.ones(hop) / hop, "same"))[::hop]
    return 20 * np.log10(np.sqrt((e[keep] ** 2).mean()) + 1e-9)


def read_wav(path):
    with wave.open(path) as w:
        ch, n, sw = w.getnchannels(), w.getnframes(), w.getsampwidth()
        raw = w.readframes(n)
    if sw != 2:
        return None
    return np.frombuffer(raw, np.int16).reshape(-1, ch).astype(np.float32) / 32768.0


def save(name, x, peak_db=-1.0):
    x = np.asarray(x, np.float32)
    pk = np.abs(x).max() + 1e-9
    lim = 10 ** (peak_db / 20)
    if pk > lim:
        x = x * (lim / pk)
    p = os.path.join(OUT, name + ".wav")
    with wave.open(p, "wb") as w:
        w.setnchannels(x.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())
    return p


# ---------------------------------------------------------------------------------------------
# One layer / one take
# ---------------------------------------------------------------------------------------------

def whine(L, ch):
    """Ricochet whine (no recorded ricochets in the library yet): a falling, wobbling tone with a
    little noise, the classic movie ricochet shape."""
    n = int(L["len"] * SR)
    t = np.arange(n) / SR
    f0 = float(RNG.uniform(*L.get("f0", (2600, 3600))))
    f1 = f0 * float(RNG.uniform(0.45, 0.6))
    f = f1 + (f0 - f1) * np.exp(-t / (L["len"] * 0.45)) + 40 * np.sin(2 * np.pi * 23 * t)
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = np.sin(ph) + 0.25 * np.sin(2 * ph + 0.3) + 0.06 * RNG.uniform(-1, 1, n)
    y *= np.exp(-t / (L["len"] * 0.35)) * np.minimum(1, t / 0.004)
    y = filt(y[:, None].repeat(ch, 1), hp=900)
    return y / (np.abs(y).max() + 1e-9) * 10 ** (L.get("gain", 0.0) / 20), L.get("offset", 0.0)


def cut(root, L, take_i, ch):
    if L.get("synth") == "whine":
        return whine(L, ch)
    """A layer spec -> audio. Keys: file, at (s) | pick (index into auto onsets) | at list,
    len, pre (s before the onset), hp, lp, gain (dB), pitch (ratio or [lo, hi] random), drive,
    offset (s, where it sits in the take), rev (True = reversed), thr (onset threshold dB)."""
    x = load(root, L["file"], ch)
    pre = L.get("pre", 0.004)
    if "at" in L:
        ats = L["at"] if isinstance(L["at"], list) else [L["at"]]
        t0 = ats[take_i % len(ats)]
    else:
        key = (L["file"], L.get("thr", -30.0), L.get("gap", 0.25))
        if key not in _cache:
            _cache[key] = onsets(x, L.get("thr", -30.0), L.get("gap", 0.25))
        hits = _cache[key]
        if not hits:
            raise RuntimeError("no onsets in " + L["file"])
        picks = L.get("pick")
        idx = picks[take_i % len(picks)] if isinstance(picks, list) else (take_i * L.get("step", 1) + L.get("first", 0))
        t0 = hits[idx % len(hits)][0]
    if L.get("align", "at" if "at" in L else "peak") == "peak":
        # Onsets catch the swing or scuff before a hit; line the take up on the hit itself.
        w = np.abs(x[int(t0 * SR):int((t0 + L.get("search", 0.6)) * SR)]).max(1)
        if len(w):
            t0 += int(np.argmax(w)) / SR
        pre = L.get("pre", 0.006)
    a = max(0, int((t0 - pre) * SR))
    ln = L["len"]
    if L.get("cut_next") and "at" not in L:
        # Files with hits in a row (trailer booms): stop just before the next hit.
        nxt = [h[0] for h in _cache[key] if h[0] > t0 + 0.05]
        if nxt:
            ln = min(ln, nxt[0] - (t0 - pre) - 0.01)
    seg = x[a:a + int(ln * SR)].astype(np.float64)
    if L.get("rev"):
        seg = seg[::-1].copy()
    seg = filt(seg, L.get("hp", 0.0), L.get("lp", 0.0), L.get("order", 2))
    p = L.get("pitch", 1.0)
    if isinstance(p, (list, tuple)):
        p = float(RNG.uniform(p[0], p[1]))
    seg = resample_pitch(seg, p)
    seg = soft_clip(seg / (np.abs(seg).max() + 1e-9), L.get("drive", 1.0))
    seg = fades(seg, L.get("fin", 0.002), L.get("fout", min(0.08, L["len"] * 0.4)))
    return seg * 10 ** (L.get("gain", 0.0) / 20), L.get("offset", 0.0)


def build_take(root, R, i):
    ch = 2 if R.get("stereo") else 1
    parts = [cut(root, L, i, ch) for L in R["layers"]]
    n = max(int(off * SR) + len(s) for s, off in parts)
    y = np.zeros((n, ch))
    for s, off in parts:
        k = int(off * SR)
        y[k:k + len(s)] += s
    # Start on the sound: drop leading near-silence (keep 2 ms). Not for loops/beds.
    m = np.abs(y).max(1) if not R.get("loop") else np.ones(1)
    lead = int(np.argmax(m > m.max() * 0.03))
    y = y[max(0, lead - int(0.002 * SR)):]
    y = street(y, R.get("street", 0.0)) if not R.get("loop") else y
    if "len" in R:
        y = y[:int(R["len"] * SR)]
    if R.get("loop"):
        # Crossfade the tail into the head so the loop has no seam (equal power).
        n = int(R["loop"] * SR)
        r = np.linspace(0, 1, n)[:, None]
        body = y[n:].copy()
        body[-n:] = body[-n:] * np.sqrt(1 - r) + y[:n] * np.sqrt(r)
        return body
    y = fades(y, 0.0015, R.get("fout", 0.06))
    return y


def run(root, name, R, dry=False):
    # Level of the sound this replaces, measured once from the pre-pass files (sfx_ref_levels.json),
    # so re-running never drifts and the volume_db numbers in code keep their meaning.
    ref = REF.get(name) if R.get("match", True) else None
    target = R.get("rms", ref if ref is not None else -18.0)
    takes = R.get("takes", 1)
    for i in range(takes):
        y = build_take(root, R, i)
        y *= 10 ** ((target - active_rms_db(y)) / 20)
        nm = name if i == 0 else "%s_%d" % (name, i + 1)
        if dry:
            print("  would write", nm, "%.2fs" % (len(y) / SR))
        else:
            save(nm, y, R.get("peak", -1.0))
    # Drop leftover numbered takes from an older, larger set.
    for j in range(takes + 1, 9):
        p = os.path.join(OUT, "%s_%d.wav" % (name, j))
        if os.path.exists(p) and not dry:
            os.remove(p)
            if os.path.exists(p + ".import"):
                os.remove(p + ".import")
    print("ok %-16s %d take(s)  target %.1f dB" % (name, takes, target))


# ---------------------------------------------------------------------------------------------
# Recipes. Paths relative to the library root. Times in seconds.
# The 2026 bundle on E:\Dev is a sampler with no firearms: guns, ricochets and tyre squeal keep
# their synthesized versions until fuller libraries are in place (Daniel is re-downloading).
# ---------------------------------------------------------------------------------------------

THUD = B26 + "David Dumais Audio - Melee Weapons Sound Effects Pack 2/SWSH_SWING IMPACTS Quick Heavy Weapon Swing To Thud Impact Var 01_DDUMAIS_MWP2.wav"
METHIT = B26 + "David Dumais Audio - Melee Weapons Sound Effects Pack 2/METLImpt_METAL SWING HIT Weapon Swing To Metallic Body Impact And Resonant Tail 01_DDUMAIS_MWP2.wav"
GEOFON = B26 + "The Noisery - Moaning Metal/DSGNImpt_Metal Hit Thud Thump Low Ring Geofon 1_The Noisery_Moaning Metal.wav"
BOXDRAG = B26 + "344 Audio - Extreme Winds Vol. 1/METLFric_Large Metal Box, Drag, Geofon_344 Audio_Extreme Winds Vol 1.wav"
SCRAPE_LFE = B26 + "The Noisery - Moaning Metal/DSGNTonl_Metal Scrape Low Tonal LFE 4_The Noisery_Moaning Metal.wav"
TIREIRON = B26 + "Epic Stock Media - HD Game Materials/METLImpt_Metal Old File Impact Tap Against Tire Iron Metallic Hit 01_ESM_HDGM.wav"
PIPE = B26 + "InMotionAudio - Sinister Textures 5/GOREMisc_Concrete_MetalPipe02_InMotionAudio_SinisterTextures5.wav"
SPRING = B26 + "Epic Stock Media - HD Lock And Mechanism Sound Design Kit/METLTonl_Item Spring Wire Impact Flick Top Clatter Light Tap Roll Handling Short 01_ESM_HDLM.wav"
GLASS_SHARDS = B26 + "Epic Stock Media - Elemental Mutation Whooshes and Impacts/GLASMvmt_Whoosh Glass Crystal Fragments Sharp Shards Dry 05_ESM_EMWI.wav"
ICE_CRUSH = B26 + "Alexander Kopeikin - 100 kHz Designed Ice/ice, block of ice crushed, heavy-015.wav"
ICE_SNAP = B26 + "Alexander Kopeikin - 100 kHz Designed Ice/ice, crack, ice block snapping-001.wav"
ICE_SHATTER = B26 + "Epic Stock Media - Tower Defense Game/ICEBrk_Skill Freeze Whoosh Break Impact Layered Movement Shatter 03_ESM_TDG.wav"
SMASH = B26 + "Epic Stock Media - Halloween Game - Haunted House and Horror Audio Scare Kit/GORESplt_Gore Designed Transient Heavy Impact Smash 01_ESM_HALG.wav"
PUNCH = B26 + "344 Audio - Cinematic Fight Vol. 1/FGHTImpt_4 x Punch, Body 02_344 Audio_Cinematic Fight Vol 1.wav"
FIRE = B26 + "Epic Stock Media - Synthesized Nature Loops and Sounds/FIREBurn_Loop Elements Fire Crackling Crunchy Flame Burn 03_ESM_SNLS.wav"
SPLASH_A = B26 + "Epic Stock Media - Elemental Mutation Whooshes and Impacts/WATRImpt_Impact Water Deep Submerge Bubble Drown Ship Hit 05_ESM_EMWI.wav"
SPLASH_B = B26 + "344 Audio - Elemental Palette Designed Vol. 1/WATRMisc_Water, Liquid Impact, Bubble, Sci Fi, Hit 04_344 Audio_Elemental Palette Designed Vol 1.wav"
COINS = B26 + "Cinematic Sound Design - UI Interaction Elements/Ting Coins.wav"
UICLICK = B26 + "Epic Stock Media - Board Game - Sound Set Kit for Tabletop and Digital Games/UIClick_UI Button Analog Vintage Double Click Neutral Dry Press 11_ESM_BG.wav"
LATCH = B26 + "Epic Stock Media - HD Lock And Mechanism Sound Design Kit/MECHLtch_Click Deep Mechanism Latch Button Nearfield Thunk 02_ESM_HDLM.wav"
WAVES = B26 + "Just Sound Effects - Rocky Coast of Norway/WATRWave_Medium Waves at Pebble Beach_JSE_RCoN_Stereo.wav"
BOAT = B26 + "Epic Stock Media - Public Spaces - Basic Transportation Sounds/BOATMotr_Diesel Engine Boat Idle Steady Rpm Hum Motor Mic One 01_ESM_CPS.wav"

FIREWORKS = B26 + "Ivo Vicic - Fireworks FX/13 Fireworks_powerful explosions_multiples in a row_near.wav"
BOOM_A = B26 + "Federico Soler - Effective Trailer Booms Vol. 2/EffectiveTrailer_Booms_Vol2_011.wav"
BOOM_B = B26 + "Federico Soler - Effective Trailer Booms Vol. 2/EffectiveTrailer_Booms_Vol2_075.wav"
BOOM_C = B26 + "Federico Soler - Effective Trailer Booms Vol. 2/EffectiveTrailer_Booms_Vol2_214.wav"
DEBRIS = B26 + "Cinematic Sound Design - Colossal Impacts/Woosh Debris.wav"
CRACKER = B26 + "InMotionAudio - Christmas Cracker/OBJMisc_CrackerPull_WithBang_Effected_03_InMotionAudio_ChristmasCracker.wav"
FIREWHOOSH = B26 + "Epic Stock Media - Elemental Mutation Whooshes and Impacts/FIREWhsh_Whoosh Fire Deep Growl Monster Saturated Crisp 03_ESM_EMWI.wav"
SKID = B26 + "SoundBits - Motorcycles - Honda/VEHSkid_Honda CB500F Engine Start Tires Skidding Stop 02_SNDBTS_MCH.wav"
BASSDROP = B26 + "344 Audio - Bass Drops & Downers Vol. 1/DSGNBass_Bass Drop & Downer Fast 16_344 Audio_Bass Drops & Downers.wav"

RECIPES = {
    # Car hits car / wall: a real heavy thud under a metal body hit. 6 takes.
    "impact": {"takes": 6, "len": 1.0, "layers": [
        {"file": THUD, "first": 0, "step": 3, "thr": -20, "len": 0.7, "hp": 35, "gain": 0},
        {"file": METHIT, "thr": -24, "first": 0, "len": 0.9, "hp": 120, "gain": -6, "pitch": [0.7, 0.9], "offset": 0.005},
    ]},
    # Big crash: thud + low ringing car-body metal + a glass-free crunch layer.
    "crash_heavy": {"takes": 5, "len": 1.6, "street": 0.2, "layers": [
        {"file": THUD, "first": 1, "step": 4, "thr": -20, "len": 0.8, "hp": 30, "pitch": [0.75, 0.85], "drive": 1.6},
        {"file": GEOFON, "at": [0.0], "align": "peak", "len": 1.5, "hp": 40, "gain": -4, "pitch": [0.85, 1.1]},
        {"file": SMASH, "at": [0.0], "align": "peak", "len": 0.6, "hp": 200, "gain": -8, "pitch": [0.8, 1.0]},
    ]},
    # Bodywork scraping along a wall / car: grinding metal box drag. 4 takes from different spots.
    "scrape": {"takes": 4, "len": 1.1, "layers": [
        {"file": BOXDRAG, "at": [2.0, 9.5, 17.0, 26.0], "len": 1.1, "hp": 180, "lp": 9000, "fin": 0.02, "fout": 0.25},
    ]},
    # Loose parts landing / hardpoints knocked: small metal hits.
    "clank": {"takes": 5, "len": 0.45, "layers": [
        {"file": TIREIRON, "thr": -30, "pick": [0, 1, 2, 3, 4], "len": 0.24, "hp": 250, "pitch": [0.6, 0.9], "fout": 0.1},
        {"file": PIPE, "at": [0.0], "align": "peak", "len": 0.4, "hp": 150, "gain": -6, "pitch": [0.7, 1.1]},
    ]},
    # Windscreen / window glass: shards + ice-crack bite (ice is the classic glass stand-in).
    "glass": {"takes": 4, "len": 0.8, "fout": 0.3, "layers": [
        {"file": ICE_SNAP, "thr": -30, "pick": [0, 1, 2, 3], "len": 0.4, "hp": 900, "pitch": [1.1, 1.4]},
        {"file": GLASS_SHARDS, "at": [0.0, 0.15, 0.3, 0.45], "len": 0.7, "hp": 1500, "gain": -5, "offset": 0.01, "fout": 0.55},
        {"file": ICE_CRUSH, "at": [0.0], "len": 0.5, "hp": 700, "gain": -8, "pitch": [1.2, 1.5]},
    ]},
    # Car / prop blowing up: a near firework blast (real crack + air push) pitched down for mass,
    # a trailer boom for the body, debris settling. Louder than before on purpose (feel review D2:
    # the wreck is the payoff). 6 takes.
    "explosion": {"takes": 6, "len": 3.0, "rms": -16.0, "street": 0.25, "fout": 1.2, "layers": [
        {"file": FIREWORKS, "thr": -6, "pick": [1, 2, 4, 5, 6, 8], "cut_next": True, "len": 1.6, "hp": 30, "pitch": [0.55, 0.7], "drive": 1.4},
        {"file": BOOM_A, "thr": -12, "pick": [0, 1, 3, 4, 7, 2], "cut_next": True, "len": 2.8, "lp": 2500, "gain": -2, "offset": 0.004, "fout": 0.25},
        {"file": BASSDROP, "at": [0.0], "align": "peak", "len": 2.2, "lp": 300, "gain": -6, "pitch": [0.8, 1.0], "fout": 1.2},
        {"file": DEBRIS, "at": [0.0], "len": 2.0, "hp": 200, "gain": -10, "offset": 0.25, "pitch": [0.8, 1.1], "fin": 0.2, "fout": 0.8},
    ]},
    # Side cannon report: blast crack + short boom + a paper-cracker snap on top. 4 takes.
    "cannon_shot": {"takes": 4, "len": 1.2, "rms": -15.0, "street": 0.35, "fout": 0.5, "layers": [
        {"file": FIREWORKS, "thr": -6, "pick": [9, 10, 11, 12], "len": 0.7, "hp": 60, "pitch": [0.8, 0.95], "drive": 1.6},
        {"file": BOOM_B, "thr": -12, "pick": [0, 1, 2, 3], "cut_next": True, "len": 1.1, "lp": 1600, "gain": -4, "fout": 0.3},
        {"file": CRACKER, "at": [0.0], "align": "peak", "len": 0.12, "hp": 1500, "gain": -6},
    ]},
    # Roof rockets leaving the rack: fire whoosh with a sharp ignition snap. 3 takes.
    "rocket_launch": {"takes": 3, "len": 0.9, "rms": -16.0, "fout": 0.4, "layers": [
        {"file": CRACKER, "at": [0.0], "align": "peak", "len": 0.1, "hp": 800, "pitch": [0.6, 0.8]},
        {"file": FIREWHOOSH, "at": [0.0], "align": "peak", "pre": 0.05, "len": 0.85, "hp": 150, "gain": -2, "pitch": [1.1, 1.3]},
    ]},
    # Ricochet off armour / street: a wire flick's ring pitched up into a whine, plus a metal tick.
    "ricochet": {"takes": 5, "len": 0.5, "rms": -20.0, "fout": 0.3, "layers": [
        {"synth": "whine", "len": 0.45, "offset": 0.012, "gain": -2},
        {"file": SPRING, "thr": -14, "pick": [5, 6, 7, 8, 9], "len": 0.3, "hp": 1800, "pitch": [1.5, 1.9], "gain": -6},
        {"file": TIREIRON, "thr": -30, "pick": [1, 2, 3, 0, 4], "len": 0.12, "hp": 1500, "pitch": [1.4, 1.8], "gain": -4},
    ]},
    # Bullet into concrete / asphalt: a chip and a crumble.
    "bullet_world": {"takes": 5, "len": 0.3, "rms": -22.0, "fout": 0.15, "layers": [
        {"file": PIPE, "at": [0.0], "align": "peak", "len": 0.25, "hp": 400, "pitch": [1.3, 1.8]},
        {"file": ICE_SNAP, "thr": -30, "pick": [4, 5, 6, 7, 8], "len": 0.2, "hp": 1200, "pitch": [0.6, 0.8], "gain": -6},
    ]},
    # Bullet into car steel: a hard metal tick with a short ring.
    "bullet_hit": {"takes": 5, "len": 0.3, "fout": 0.15, "layers": [
        {"file": TIREIRON, "thr": -30, "pick": [0, 1, 2, 3, 4], "len": 0.28, "hp": 600, "pitch": [1.2, 1.6], "drive": 1.5},
        {"file": ICE_SNAP, "thr": -30, "pick": [0, 2, 4, 6, 8], "len": 0.12, "hp": 2500, "gain": -8},
    ]},
    # Wreck crumple: steel folding (box drag scrunch) under a low metal hit and a crunch.
    "crumple": {"takes": 4, "len": 1.2, "fout": 0.5, "layers": [
        {"file": METHIT, "thr": -24, "first": 0, "len": 1.0, "hp": 60, "pitch": [0.5, 0.65]},
        {"file": BOXDRAG, "at": [4.0, 12.0, 21.0, 30.0], "len": 0.9, "hp": 120, "gain": -3, "fin": 0.01, "fout": 0.5},
        {"file": ICE_CRUSH, "at": [0.0], "align": "peak", "len": 0.5, "hp": 500, "gain": -8, "pitch": [0.45, 0.6]},
    ]},
    # Mine dropping on the road: a heavy latch thunk on steel.
    "mine_drop": {"takes": 2, "len": 0.5, "fout": 0.2, "layers": [
        {"file": LATCH, "thr": -24, "pick": [0, 1], "len": 0.4, "hp": 60, "pitch": [0.6, 0.75]},
        {"file": TIREIRON, "thr": -30, "pick": [2, 3], "len": 0.3, "hp": 300, "pitch": [0.55, 0.7], "gain": -6},
    ]},
    # Aterro / Porto sea bed: real surf on a pebble beach.
    "sea_bed": {"takes": 1, "stereo": True, "loop": 2.5, "layers": [
        {"file": WAVES, "at": [30.0], "len": 41.0, "hp": 50, "fin": 0.01, "fout": 0.01},
    ]},
    # Burning wreck loop.
    "fire_crackle": {"takes": 1, "loop": 0.8, "layers": [
        {"file": FIRE, "at": [1.0], "len": 8.2, "hp": 120, "fin": 0.01, "fout": 0.01},
    ]},
    # Car into water.
    "splash": {"takes": 2, "len": 1.2, "layers": [
        {"file": SPLASH_A, "at": [0.0], "len": 1.2, "hp": 60},
        {"file": SPLASH_B, "at": [0.0], "len": 0.6, "hp": 300, "gain": -6},
    ]},
    # Cash / pickups: real coins.
    "pickup": {"takes": 1, "len": 0.7, "layers": [{"file": COINS, "at": [0.0], "len": 0.7, "hp": 400}]},
    "ui_click": {"takes": 1, "len": 0.08, "fout": 0.02, "layers": [{"file": UICLICK, "thr": -20, "pick": [0], "len": 0.08, "hp": 200}]},
}


def main():
    a = sys.argv[1:]
    if not a or a[0].startswith("-"):
        print(__doc__)
        return
    root = a[0]
    only = None
    if "--only" in a:
        only = set(a[a.index("--only") + 1].split(","))
    if "--sources" in a:
        srcs = sorted({L["file"] for R in RECIPES.values() for L in R["layers"] if "file" in L})
        print("\n".join(srcs))
        return
    for name, R in RECIPES.items():
        if only and name not in only:
            continue
        run(root, name, R, "--dry" in a)


if __name__ == "__main__":
    main()
