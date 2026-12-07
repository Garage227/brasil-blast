#!/usr/bin/env python3
"""Weather and car-radio sounds cut from Daniel's Sonniss GDC 2026 bundle (royalty-free, commercial
use, no attribution; never ship the raw files on their own, never use them for AI training).

Run:  python3 tools/import_weather_audio.py <bundle dir>      (needs ffmpeg)
Out:  audio/rain_ext.ogg, rain_window.ogg, storm_bed.ogg (loops), thunder*.wav,
      radio_static.ogg (loop), radio_dial.wav, radio_power.wav, tape_in.wav, tape_eject.wav.
Long loops are Ogg so the build stays small; their tail is crossfaded into the head."""
import os, subprocess, sys

B = sys.argv[1] if len(sys.argv) > 1 else "/mnt/user-data/uploads/Sonniss.com-GDC2026-GameAudioBundle"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")

SRC = {
    "rain": "The Noisery - City Rain/RAINConc_Rain Medium Exterior Splatter City Traffic 6_The Noisery_City Rain.wav",
    "window": "Jake Fielding - Interior Wind Rain and Storms/RAINInt_Heavy Rain on Window,  Constant _JF_INT Storm.wav",
    "thunder": "Jake Fielding - Interior Wind Rain and Storms/THUN_Interior Thunder Rumble_JF_INT Storm_01.wav",
    "storm": "Sonic Bat - Stormy Night Ambience/SBsna_City Block Square Storm 003.wav",
    "static": "Epic Stock Media - Fake Advertisements and Radio Sound Effects Audio Construction Kit/COMStatic_Radio Ham Loop Static Hum Active Powered On Garbled Noise 01_ESM_FA.wav",
    "wheel": "Sonic Bat - Vintage Radio/SBvr_Mode Select Wheel 006.wav",
    "power": "Sonic Bat - Vintage Radio/SBvr_Power Button 003.wav",
    "cup": "344 Audio - Car Foley Vol. 1/VEHInt_CUP HOLDER, RELEASE 1_344 Audio_Car Foley Vol 1.wav",
    "dial": "344 Audio - Car Foley Vol. 1/VEHInt_CLIMATE CONTROL SYSTEM, FAN SPEED DIAL, FAST_344 Audio_Car Foley Vol 1.wav",
}


def ff(*args):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *args], check=True)


def loop(src, dst, start, dur, lufs=-20.0, extra=""):
    """A seamless loop: take dur + 2 s, crossfade the last 2 s into the first 2 s."""
    tmp = "/tmp/bbw_loop.wav"
    af = (extra + "," if extra else "") + f"loudnorm=I={lufs}:TP=-2:LRA=7"
    ff("-ss", str(start), "-t", str(dur + 2.0), "-i", os.path.join(B, src), "-af", af, "-ar", "44100", "-ac", "2", tmp)
    # Crossfade the clip's own 2 s tail over its head (equal power), so the loop has no seam.
    import numpy as np
    raw = "/tmp/bbw_loop.f32"
    ff("-i", tmp, "-f", "f32le", "-ar", "44100", "-ac", "2", raw)
    x = np.fromfile(raw, dtype=np.float32).reshape(-1, 2)
    n, x_len = int(2.0 * 44100), int(dur * 44100)
    body, tail = x[:x_len].copy(), x[x_len:x_len + n]
    k = np.linspace(0.0, 1.0, len(tail))[:, None]
    body[:len(tail)] = body[:len(tail)] * np.sin(k * np.pi / 2) + tail * np.cos(k * np.pi / 2)
    body.astype(np.float32).tofile(raw)
    ff("-f", "f32le", "-ar", "44100", "-ac", "2", "-i", raw, "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, dst))
    os.remove(raw)


def shot(src, dst, start, dur, gain_db=0.0, extra="", mono=False):
    af = f"afade=t=in:d=0.005,afade=t=out:st={max(dur - 0.08, 0.0)}:d=0.08,volume={gain_db}dB" + ("," + extra if extra else "")
    ff("-ss", str(start), "-t", str(dur), "-i", os.path.join(B, src), "-af", af, "-ar", "44100",
       "-ac", "1" if mono else "2", "-c:a", "pcm_s16le", os.path.join(OUT, dst))


if __name__ == "__main__":
    loop(SRC["rain"], "rain_ext.ogg", 20.0, 36.0, -19.0)
    loop(SRC["window"], "rain_window.ogg", 2.0, 24.0, -21.0, "lowpass=f=6500")
    loop(SRC["storm"], "storm_bed.ogg", 30.0, 40.0, -20.0)
    # The rumble: the whole take, a darker slowed copy and the tail on its own.
    shot(SRC["thunder"], "thunder.wav", 0.0, 14.0, 2.0)
    shot(SRC["thunder"], "thunder_2.wav", 0.0, 14.0, 2.0, "aresample=44100,asetrate=44100*0.84,aresample=44100")
    shot(SRC["thunder"], "thunder_3.wav", 4.0, 12.0, 4.0)
    # The car radio: hiss between stations, the dial's detents, the power knob, the deck.
    loop(SRC["static"], "radio_static.ogg", 2.0, 12.0, -24.0, "highpass=f=250,lowpass=f=5000")
    shot(SRC["wheel"], "radio_dial.wav", 0.0, 0.5, -4.0, mono=True)
    shot(SRC["power"], "radio_power.wav", 0.0, 0.5, -2.0, mono=True)
    shot(SRC["cup"], "tape_eject.wav", 0.0, 0.9, 0.0)
    shot(SRC["dial"], "tape_in.wav", 0.0, 0.6, 0.0)
    print("weather + radio sounds written to", os.path.normpath(OUT))
