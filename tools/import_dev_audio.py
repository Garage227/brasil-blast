#!/usr/bin/env python3
"""Cuts the recorded sounds the game uses out of Daniel's Sonniss #GameAudioGDC bundle (royalty-free,
commercial use without attribution; no AI training; never ship the raw files as they come).
Run:  python3 tools/import_dev_audio.py "E:/Dev/Sonniss.com-GDC2026-GameAudioBundle"   (needs ffmpeg)
Everything lands in audio/ as 44.1 kHz 16-bit wav, trimmed, faded and level-matched."""
import os, subprocess, sys

SRC = sys.argv[1] if len(sys.argv) > 1 else "E:/Dev/Sonniss.com-GDC2026-GameAudioBundle"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")

# out name: (file under the bundle, start s, length s, fade-out s, mono, extra filter)
CUTS = {
    "explosion":     ("Federico Soler - Effective Trailer Booms Vol. 2/EffectiveTrailer_Booms_Vol2_011.wav", 0.0, 3.2, 1.4, True, ""),
    "explosion_2":   ("Federico Soler - Effective Trailer Booms Vol. 2/EffectiveTrailer_Booms_Vol2_075.wav", 0.0, 3.2, 1.4, True, ""),
    "explosion_3":   ("Federico Soler - Effective Trailer Booms Vol. 2/EffectiveTrailer_Booms_Vol2_214.wav", 0.0, 3.2, 1.4, True, ""),
    "crash_heavy_2": ("The Noisery - Moaning Metal/DSGNImpt_Metal Hit Thud Thump Low Ring Geofon 1_The Noisery_Moaning Metal.wav", 0.0, 1.8, 0.8, True, ""),
    "scrape_2":      ("The Noisery - Moaning Metal/DSGNTonl_Metal Scrape Low Tonal LFE 4_The Noisery_Moaning Metal.wav", 0.3, 1.4, 0.5, True, "highpass=f=90"),
    "debris":        ("Cinematic Sound Design - Colossal Impacts/Woosh Debris.wav", 0.0, 2.0, 0.6, True, ""),
    "car_door":      ("SoundBits - Cars - Mad Mustang Mercury/VEHDoor_Car Foley Car Door Open and Close Exterior 04 Perspective A_SNDBTS_CRS-MMM.wav", 0.0, 2.9, 0.2, True, ""),
    "skid_gravel":   ("SoundBits - Cars - Mad Mustang Mercury/VEHSkid_Tire Skids on Gravel 15 06_SNDBTS_CRS-MMM.wav", 0.0, 4.0, 0.6, True, ""),
    "truck_pass":    ("SoundBits - Pass-By - Trains, Trucks & Cars 2/VEHFrght_Freight Truck Pass By 22_SNDBTS_PB-TTC2.wav", 0.0, 5.2, 0.8, True, ""),
    "traffic_bed":   ("SoundBits - Pass-By - Trains, Trucks & Cars 2/AMBTraf_Traffic Multiple Cars Passing By 25_SNDBTS_PB-TTC2.wav", 0.5, 17.0, 0.0, False, ""),
    "city_day":      ("Sonik Sound Library - Urban Life/AMBTown_Ambience, Big Town, Streets, Valdemoro, Spain, Daytime, Brush Cutter, Far Traffica, Airplanes, People Activity, Spanish Voices-Stereo_KSL_KS016.wav", 20.0, 60.0, 0.0, False, ""),
    "radio_tune":    ("Sonic Bat - Vintage Radio/SBvr_AM EQ Sweeping 002.wav", 10.0, 4.0, 0.8, True, ""),
    "cabin_road":    ("InMotionAudio - Car Interior Driving Ambience/VEHCar_TownDrivingAmbience06_InMotionAudio_CarInteriorDrivingAmbience.wav", 34.0, 12.25, 0.0, False, "lowpass=f=700,highpass=f=28"),
    "tram_pass":     ("SoundBits - Pass-By - Trains, Trucks & Cars 2/TRNTram_Generic Tram Pass Py 13_SNDBTS_PB-TTC2.wav", 0.0, 14.0, 2.0, True, ""),
    "firework":      ("Ivo Vicic - Fireworks FX/13 Fireworks_powerful explosions_multiples in a row_near.wav", 2.45, 1.7, 0.9, True, ""),
    "firework_2":    ("Ivo Vicic - Fireworks FX/13 Fireworks_powerful explosions_multiples in a row_near.wav", 7.95, 1.0, 0.5, True, ""),
    "firework_3":    ("Ivo Vicic - Fireworks FX/13 Fireworks_powerful explosions_multiples in a row_near.wav", 18.2, 2.6, 1.4, True, ""),
    "fireworks_far": ("Sonic Bat - Fireworks Ambience/SBfa_Fireworks 001.wav", 5.0, 30.0, 0.0, False, "lowpass=f=3500"),
    "crowd":         ("Sonik Sound Library - Spanish Crowds/CRWDCheer_Small Club, 50 People, Crowd, Spanish, Cheering and Applause-Surround_KSL_KS015.wav", 1.0, 24.5, 0.0, True, "highpass=f=120"),
    "radio_on":      ("Sonic Bat - Vintage Radio/SBvr_Power Button 003.wav", 0.0, 0.78, 0.1, True, ""),
}
LOOPED = {"traffic_bed", "city_day", "cabin_road", "fireworks_far", "crowd"}       # loop seam crossfaded below


def run(name, spec):
    f, start, length, fade, mono, extra = spec
    src = os.path.join(SRC, f)
    filt = [extra] if extra else []
    if fade > 0:
        filt.append("afade=t=out:st=%.3f:d=%.3f" % (max(0.0, length - fade), fade))
    filt.append("afade=t=in:d=0.004")
    filt.append("loudnorm=I=-16:TP=-1.5:LRA=11" if name not in LOOPED else "loudnorm=I=-24:TP=-3:LRA=8")
    dst = os.path.join(OUT, name + ".wav")
    cmd = ["ffmpeg", "-v", "error", "-y", "-ss", str(start), "-t", str(length), "-i", src,
           "-af", ",".join(filt), "-ar", "44100", "-ac", "1" if mono else "2", "-c:a", "pcm_s16le", dst]
    subprocess.run(cmd, check=True)
    if name in LOOPED:
        # Crossfade the tail into the head so the loop has no seam.
        import wave, numpy as np
        with wave.open(dst) as w:
            ch, sr = w.getnchannels(), w.getframerate()
            x = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, ch).astype(np.float32)
        n = int(sr * 1.5)
        r = np.linspace(0, 1, n)[:, None]
        body = x[n:].copy()
        body[-n:] = body[-n:] * (1 - r) + x[:n] * r
        with wave.open(dst, "wb") as w:
            w.setnchannels(ch); w.setsampwidth(2); w.setframerate(sr)
            w.writeframes(np.clip(body, -32768, 32767).astype(np.int16).tobytes())
    print("ok", name)


if __name__ == "__main__":
    for n, s in CUTS.items():
        run(n, s)
