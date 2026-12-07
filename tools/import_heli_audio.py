#!/usr/bin/env python3
"""Helicopter rotor loop for the Gavião boss (combat/helicopter.gd).

Source: "UH-1 helicopter.wav" by Rmutt, Freesound #156906 (https://freesound.org/s/156906/), CC0 1.0.
Daniel's copy lives at E:\\Dev\\VietnamPOC_Art\\audio_src\\sonniss\\156906__rmutt__uh-1-helicopter.wav.
Usage: python3 tools/import_heli_audio.py /path/to/156906__rmutt__uh-1-helicopter.wav
"""
import os, subprocess, sys
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")


def ff(*args):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *args], check=True)


def loop(src, dst, start, dur, lufs=-18.0):
    tmp = "/tmp/bbh_loop.f32"
    ff("-ss", str(start), "-t", str(dur + 2.0), "-i", src, "-af", f"highpass=f=35,loudnorm=I={lufs}:TP=-2:LRA=5",
       "-f", "f32le", "-ar", "44100", "-ac", "1", tmp)
    x = np.fromfile(tmp, dtype=np.float32)
    n, xl = int(2.0 * 44100), int(dur * 44100)
    body, tail = x[:xl].copy(), x[xl:xl + n]
    k = np.linspace(0.0, 1.0, len(tail))
    body[:len(tail)] = body[:len(tail)] * np.sin(k * np.pi / 2) + tail * np.cos(k * np.pi / 2)
    body.astype(np.float32).tofile(tmp)
    ff("-f", "f32le", "-ar", "44100", "-ac", "1", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, dst))
    os.remove(tmp)


if __name__ == "__main__":
    src = sys.argv[1]
    loop(src, "heli_rotor.ogg", 64.0, 14.0)
    print("ok")
