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
        # root may list several library folders ("E:/Dev;D:/Downloads/Completed/Sonnis"): first hit wins.
        roots = [r for r in root.split(";") if r]
        p = next((os.path.join(r, rel) for r in roots if os.path.exists(os.path.join(r, rel))), os.path.join(roots[0], rel))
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
    """A layer spec -> audio. Keys: file, at (s) | pick (index into auto onsets) | at list,
    len, pre (s before the onset), hp, lp, gain (dB), pitch (ratio or [lo, hi] random), drive,
    offset (s, where it sits in the take), rev (True = reversed), thr (onset threshold dB)."""
    if L.get("synth") == "whine":
        return whine(L, ch)
    if isinstance(L["file"], list):
        # One source per take (and its own start time when "at" is a matching list).
        k = take_i % len(L["file"])
        L = dict(L, file=L["file"][k])
        if isinstance(L.get("at"), list) and len(L["at"]) > 1:
            L["at"] = L["at"][k]
        take_i = 0 if "pick" not in L else take_i
    x = load(root, L["file"], ch)
    pre = L.get("pre", 0.004)
    key = (L["file"], L.get("thr", -30.0), L.get("gap", 0.25), L.get("rise", 12.0))
    if "at" not in L and key not in _cache:
        _cache[key] = onsets(x, L.get("thr", -30.0), L.get("gap", 0.25), L.get("rise", 12.0))
    if L.get("tail"):
        # Burst files: the last round of each burst is the only one whose tail rings out. Take that
        # tail (from just after the round's crack) to hang under a single round cut from mid-burst.
        hits = [h for h in _cache[key] if h[1] > L.get("loud", -12.0)]
        ends = [h[0] for i, h in enumerate(hits) if i == len(hits) - 1 or hits[i + 1][0] - h[0] > 0.4]
        t0 = ends[(take_i + L.get("first", 0)) % len(ends)] + L.get("skip", 0.05)
        a = int(t0 * SR)
        seg = filt(x[a:a + int(L["len"] * SR)].astype(np.float64), L.get("hp", 0.0), L.get("lp", 0.0))
        seg = fades(seg / (np.abs(seg).max() + 1e-9), L.get("fin", 0.02), L.get("fout", L["len"] * 0.5))
        return seg * 10 ** (L.get("gain", 0.0) / 20), L.get("offset", 0.05)
    if "at" in L:
        ats = L["at"] if isinstance(L["at"], list) else [L["at"]]
        t0 = ats[take_i % len(ats)]
    else:
        hits = [h for h in _cache[key] if h[1] > L.get("loud", -99.0)]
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
        nxt = [h[0] for h in _cache[key] if h[0] > t0 + 0.03]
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
    ref = REF.get(R.get("ref", name)) if R.get("match", True) else None
    target = R.get("rms", ref if ref is not None else -18.0) + R.get("rms_add", 0.0)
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

# GDC 2020 / 2024 bundles (Daniel's D:/Downloads/Completed/Sonnis): real firearms, cars, explosions.
G20 = "Sonniss.com - GDC 2020 - Game Audio Bundle/"
G24 = "Sonniss.com - GDC 2024 - Game Audio Bundle/"
M1919 = G20 + "Super Thump - Weapons of World War II - Designed/STDSGN_WoWW2_Wep_MG_M1919_Machinegun_Auto-Burst_Shot_X6.wav"
MG42 = G20 + "Pole Position - MG 42 machine gun/MG 42, Firing, t1, Burst, Long, Mountain Top, D100.wav"
THOMPSON = G20 + "Pole Position - Thompson 1928A1 automatic submachine gun/1928A1, Firing, t2, Burst, 1m, Right, Above, MKH8060.wav"
PPSH = G20 + "Pole Position - Tokarev PPSh-41 submachine gun/PPSh41, Firing, t1, Burst, Long, MKH416.wav"
M3_SINGLE = G20 + "Super Thump - M3 Grease Gun Recorded Source/STSRC_WoWW2_Wep_SMG_M3_GreaseGun_Submachine_Gun_Single_Shot_X10_Comp_Full.wav"
LYNX50 = G24 + "Pole Position - Lynx 50 Cal Sniper Rifle/Lynx 50 - FIRING - Take 2 - 4m Left - CSS5.wav"
AK5_PLATE = G24 + "Pole Position - The Warfare 2 Library/Ak 5 - FIRING - Hit Metal Armor Plate - Single Shots 2 - HANDHELD NEAR SHOOTER - MS - 418-S.wav"
HOWITZER = G24 + "Pole Position - The Warfare 2 Library/Haubits FH77 Howitzer - FIRING - Multiple Shots 2 - FRONT - MKH8060.wav"
RPG = G24 + "Pole Position - The Warfare 2 Library/RPG - FIRING AND IMPACT - Through Car Roof Hit Metal - XY - MKH8040.wav"
TANKMINE = G24 + "Pole Position - The Warfare 2 Library/Tank Mine - EXPLOSION - Mounted on Metal Beam - DISTANT - AMBEO BLD.wav"
CAR_EXPL = G24 + "DavidDumais - Explosion SFX Pack/DESTRCrsh_Designed Car Explosion With Metal Breaking And Glass Shattering  06_DDUMAIS_NONE.wav"
MED_EXPL = G24 + "DavidDumais - Explosion SFX Pack/EXPLReal_Medium Realistic Explosion 15_DDUMAIS_NONE.wav"
BIG_EXPL = G20 + "Stefano Cremona - Explosions/BigExplosion02.wav"
DEEP_EXPL = G20 + "Stefano Cremona - Explosions/DeepExplosion02.wav"
BZ_EXPL = G20 + "Bluezone - Tank - Explosion Sound Effects/Bluezone_BC0271_explosion_outdoors_large_005.wav"
BZ_CANNON = G20 + "Bluezone - Tank - Explosion Sound Effects/Bluezone_BC0271_tank_artillery_cannon_shot_012.wav"
BZ_DEBRIS = G20 + "Bluezone - Tank - Explosion Sound Effects/Bluezone_BC0271_debris_falling_rock_dust_002.wav"
DIRT_HIT = G20 + "PMSFX - Bullet Bys &Impacts/PM_BBI_Bullet_Impact_Dirt_3.wav"
GLASS_HIT = G20 + "PMSFX - Bullet Bys &Impacts/PM_BBI_Bullet_Impact_Glass_1.wav"
GLASS_BRK = G24 + "Mechanical Wave - Glass/GLASBrk_Glass Break Hit_04_MWSFX_GL.wav"
CASINGS = G20 + "SculpTunes \u2013 Cartridges & Casings Shell/9 mm x 21  - Casings Shell & Cartdridges - Roll on Concrete Floor - Outdoor.wav"
CHASSIS = G20 + "Pole Position - Car Destruction/Car_Destruction_Chassis_Impact_t36_Ext_Drop_on_Ground_Metal_Crash_Bounce_Various_MKH8060.wav"
CAR_INT = G20 + "Pole Position - Car Destruction/Car_Destruction_Designed_t44_Impacts_Interor.wav"
METAL_DROP = G24 + "Mechanical Wave - Torturing Metal/METLCrsh_Drop Fall Metal Rattle Scrap Debris_06_MWSFX_TM.wav"
METAL_RUB = G24 + "Mechanical Wave - Torturing Metal/METLFric_Screeching Metal Rub-11_MWSFX_TM.wav"
METAL_IMP = G24 + "Mechanical Wave - Torturing Metal/METLImpt_Metal Impact-03_MWSFX_TM.wav"
HUBCAP = G20 + "Pole Position - The Junkyard Metal Library/Metal_Spin_Hub_Cap_Rattle_Many_MKH8060.wav"
SIREN = G20 + "FLYSOUND - Siren/SR2201 Police Siren Type 1 Close.wav"
BMW_SKID = G20 + "FLYSOUND - BMW 520i/BMW1104 BMW 520i Spot A Start Fast Drive with Aggressive Starts and Stops with Skids Stop.wav"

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


# Real guns (GDC 2020/2024 bundles). A burst round is cut from the crack up to the next round, and the
# ring-out of a burst's last round hangs under it, so every shot has a clean attack and a real tail.
# Levels follow sfx_ref_levels.json + a little extra: feel review D2, guns are the main event.
_R = {"thr": -24, "gap": 0.045, "rise": 6, "loud": -6, "search": 0.02, "cut_next": True, "fout": 0.015}
RECIPES.update({
    # Hood MG (11 rounds/s): M1919 .30 cal, mid-burst rounds + burst tails. 6 takes.
    "mg_shot": {"takes": 6, "len": 0.55, "street": 0.25, "rms_add": 2.0, "fout": 0.2, "layers": [
        dict(_R, file=M1919, pick=[1, 3, 6, 9, 12, 15], len=0.085, hp=60),
        {"file": M1919, "tail": True, "thr": -24, "gap": 0.045, "rise": 6, "skip": 0.085, "len": 0.5, "hp": 80, "gain": -6, "offset": 0.08},
    ]},
    # Roof turret (6/s): the same M1919 pitched down for a bigger gun, with a .50 cal crack under it.
    # (The MG 42 recording in the 2020 bundle clips hard, so it is not used.) 6 takes.
    "turret_shot": {"takes": 6, "len": 0.7, "street": 0.3, "rms_add": 2.0, "fout": 0.25, "layers": [
        dict(_R, file=M1919, pick=[2, 5, 8, 11, 14, 17], len=0.1, hp=45, pitch=[0.8, 0.86]),
        {"file": M1919, "tail": True, "thr": -24, "gap": 0.045, "rise": 6, "first": 2, "skip": 0.085, "len": 0.6, "hp": 50, "gain": -5, "offset": 0.095},
        {"file": LYNX50, "thr": -20, "gap": 1.0, "pick": [5, 4, 3, 2, 1, 0], "search": 0.05, "len": 0.12, "hp": 300, "gain": -9, "fout": 0.06},
    ]},
    # Ponto 50 (5.5/s): Lynx .50 cal singles, full tails. 6 takes.
    "ponto50_shot": {"ref": "turret_shot", "takes": 6, "len": 0.9, "street": 0.2, "rms_add": 2.5, "fout": 0.35, "layers": [
        {"file": LYNX50, "thr": -20, "gap": 1.0, "pick": [0, 1, 2, 3, 4, 5], "search": 0.05, "len": 0.9, "hp": 35, "fout": 0.35},
    ]},
    # Passenger SMG (7/s): M3 grease gun single-shot crack (the file's bolt clatter cut off), with a
    # short Thompson ring-out. 8 takes.
    "smg_shot": {"takes": 8, "len": 0.4, "street": 0.3, "rms_add": 1.0, "fout": 0.18, "layers": [
        {"file": M3_SINGLE, "thr": -20, "gap": 0.5, "pick": [0, 1, 2, 3, 4, 5, 6, 7], "search": 0.05, "pre": 0.01, "len": 0.075, "hp": 70, "fout": 0.02},
        {"file": THOMPSON, "tail": True, "thr": -20, "gap": 0.04, "rise": 6, "loud": -3, "skip": 0.08, "len": 0.35, "hp": 120, "gain": -7, "offset": 0.07},
    ]},
    # Pickup-bed gun (7/s): Thompson rounds + Thompson burst tails, PPSh for grit. 6 takes.
    "bedgun_shot": {"ref": "mg_shot", "takes": 6, "len": 0.5, "street": 0.3, "rms_add": 1.0, "fout": 0.2, "layers": [
        dict(_R, file=THOMPSON, thr=-20, gap=0.04, loud=-3, pick=[1, 4, 7, 10, 13, 16], len=0.1, hp=60),
        {"file": THOMPSON, "tail": True, "thr": -20, "gap": 0.04, "rise": 6, "loud": -3, "len": 0.45, "hp": 70, "gain": -4, "offset": 0.05},
        dict(_R, file=PPSH, gap=0.04, pick=[3, 9, 15, 21, 27, 33], len=0.06, hp=400, gain=-9),
    ]},
})

# Explosions, cannon, rockets, hits, glass and crashes from the 2020/2024 bundles (real recordings
# replace the 2026-sampler stand-ins: fireworks, trailer booms, ice for glass).
RECIPES.update({
    # Car / prop blowing up: six different real blasts (car explosion with metal and glass, realistic
    # medium, big, deep, outdoor large, tank mine), a low trailer boom under each, falling debris.
    "explosion": {"takes": 6, "len": 3.0, "rms": -16.0, "street": 0.15, "fout": 1.2, "layers": [
        {"file": [CAR_EXPL, MED_EXPL, BIG_EXPL, DEEP_EXPL, BZ_EXPL, BIG_EXPL], "at": [0.4, 0.0, 0.0, 0.0, 0.0, 1.0],
         "align": "peak", "search": 0.4, "pre": 0.01, "len": 2.9, "hp": 25, "fout": 1.0},
        {"file": BOOM_A, "thr": -12, "pick": [0, 1, 3, 4, 7, 2], "cut_next": True, "len": 2.5, "lp": 220, "gain": -8, "offset": 0.004, "fout": 0.6},
        {"file": BZ_DEBRIS, "at": [0.0], "len": 2.2, "hp": 150, "gain": -12, "offset": 0.35, "pitch": [0.85, 1.05], "fin": 0.15, "fout": 0.8},
    ]},
    # Side cannon: tank artillery and FH77 howitzer reports. 4 takes.
    "cannon_shot": {"takes": 4, "len": 1.4, "rms": -15.0, "street": 0.2, "fout": 0.6, "layers": [
        {"file": [BZ_CANNON, HOWITZER, HOWITZER, HOWITZER], "at": [0.5, 0.0, 81.8, 29.7], "align": "peak", "search": 0.3,
         "len": 1.4, "hp": 30, "pitch": [0.95, 1.08], "fout": 0.6},
    ]},
    # Roof rockets: a real RPG launch (cut before its impact), plus the old fire whoosh for the trail.
    "rocket_launch": {"takes": 3, "len": 0.9, "rms": -16.0, "fout": 0.35, "layers": [
        {"file": RPG, "at": [0.31], "align": "peak", "search": 0.05, "len": 0.3, "hp": 60, "pitch": [0.92, 1.08], "fout": 0.12},
        {"file": FIREWHOOSH, "at": [0.0], "align": "peak", "pre": 0.05, "len": 0.85, "hp": 150, "gain": -6, "pitch": [1.1, 1.3], "offset": 0.03},
    ]},
    # Bullet into street / walls: a real bullet-into-dirt impact, varied by pitch.
    "bullet_world": {"takes": 5, "len": 0.35, "rms": -22.0, "fout": 0.15, "layers": [
        {"file": DIRT_HIT, "at": [0.14], "align": "peak", "search": 0.05, "len": 0.35, "hp": 150, "pitch": [0.85, 1.2]},
        {"file": PIPE, "at": [0.0], "align": "peak", "len": 0.15, "hp": 1200, "pitch": [1.3, 1.8], "gain": -9},
    ]},
    # Bullet into car steel: real metal impact (pitched small) + the tire-iron tick.
    "bullet_hit": {"takes": 5, "len": 0.3, "fout": 0.15, "layers": [
        {"file": METAL_IMP, "at": [0.08], "align": "peak", "search": 0.05, "len": 0.28, "hp": 500, "pitch": [1.6, 2.2]},
        {"file": TIREIRON, "thr": -30, "pick": [0, 1, 2, 3, 4], "len": 0.2, "hp": 900, "pitch": [1.2, 1.6], "gain": -6},
    ]},
    # Window / windscreen: real glass breaks (Mechanical Wave + PMSFX bullet-through-glass).
    "glass": {"takes": 4, "len": 0.9, "fout": 0.35, "layers": [
        {"file": [GLASS_BRK, GLASS_HIT, GLASS_BRK, GLASS_HIT], "at": [0.1, 0.16, 0.1, 0.16], "align": "peak", "search": 0.05,
         "len": 0.9, "hp": 300, "pitch": [0.9, 1.1], "fout": 0.35},
        {"file": GLASS_SHARDS, "at": [0.0, 0.15, 0.3, 0.45], "len": 0.7, "hp": 2000, "gain": -12, "offset": 0.03, "fout": 0.5},
    ]},
    # Big crash: real car chassis slams (Pole Position Car Destruction) under the heavy thud.
    "crash_heavy": {"takes": 5, "len": 1.6, "street": 0.15, "fout": 0.6, "layers": [
        {"file": CHASSIS, "thr": -24, "gap": 0.3, "loud": -7, "pick": [0, 1, 2, 3, 4], "search": 0.1, "cut_next": True, "len": 1.5, "hp": 30, "fout": 0.5},
        {"file": CAR_INT, "thr": -24, "gap": 0.3, "loud": -5, "pick": [0, 1, 2, 3, 4], "search": 0.1, "len": 0.8, "hp": 80, "gain": -6, "fout": 0.4},
        {"file": THUD, "first": 1, "step": 4, "thr": -20, "len": 0.6, "hp": 30, "lp": 900, "gain": -6, "pitch": [0.75, 0.85]},
    ]},
    # Car hits car / wall: real car-body impacts. 6 takes.
    "impact": {"takes": 6, "len": 0.9, "fout": 0.35, "layers": [
        {"file": CAR_INT, "thr": -24, "gap": 0.3, "loud": -9, "pick": [5, 6, 7, 8, 9, 10], "search": 0.1, "cut_next": True, "len": 0.9, "hp": 40, "fout": 0.35},
        {"file": THUD, "first": 0, "step": 3, "thr": -20, "len": 0.5, "hp": 35, "lp": 1200, "gain": -6},
    ]},
    # Wreck crumple: scrap metal collapsing + a low chassis hit.
    "crumple": {"takes": 4, "len": 1.2, "fout": 0.5, "layers": [
        {"file": METAL_DROP, "at": [0.05], "align": "peak", "search": 0.05, "len": 0.7, "hp": 60, "pitch": [0.6, 0.8]},
        {"file": CHASSIS, "thr": -24, "gap": 0.3, "loud": -7, "pick": [5, 6, 7, 8], "search": 0.1, "cut_next": True, "len": 1.1, "hp": 30, "gain": -3, "pitch": [0.8, 0.95]},
    ]},
    # Bodywork scraping along a wall. Daniel 2026-12-09: the screeching rub was "HORRIBLE on the ears".
    # Now a dark, short grind: the metal box drag and the rub's low body only (lowpassed hard, no
    # screech), 0.55 s with soft ends, 6 dB under the old level (it re-fires every 0.35 s while rubbing).
    "scrape": {"takes": 5, "len": 0.55, "rms": -14.0, "fout": 0.2, "layers": [
        {"file": BOXDRAG, "at": [2.0, 9.5, 17.0, 26.0, 13.0], "len": 0.55, "hp": 90, "lp": 3000, "order": 4, "fin": 0.06, "fout": 0.2},
        {"file": METAL_RUB, "at": [0.5, 1.0, 1.6, 2.1, 2.5], "len": 0.55, "hp": 120, "lp": 1400, "order": 4, "gain": -10, "pitch": [0.6, 0.7], "fin": 0.06, "fout": 0.2},
    ]},
    # Hardpoints / loose parts: hub caps rattling on the road + small metal hits.
    "clank": {"takes": 5, "len": 0.5, "fout": 0.2, "layers": [
        {"file": HUBCAP, "thr": -24, "gap": 0.3, "loud": -9, "pick": [0, 2, 4, 6, 8], "search": 0.05, "cut_next": True, "len": 0.45, "hp": 200, "fout": 0.2},
        {"file": TIREIRON, "thr": -30, "pick": [0, 1, 2, 3, 4], "len": 0.2, "hp": 250, "pitch": [0.6, 0.9], "gain": -8},
    ]},
})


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
        srcs = sorted({f for R in RECIPES.values() for L in R["layers"] if "file" in L
                       for f in (L["file"] if isinstance(L["file"], list) else [L["file"]])})
        print("\n".join(srcs))
        return
    for name, R in RECIPES.items():
        if only and name not in only:
            continue
        run(root, name, R, "--dry" in a)


if __name__ == "__main__":
    main()
