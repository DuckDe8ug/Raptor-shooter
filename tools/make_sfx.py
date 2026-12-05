#!/usr/bin/env python3
"""Synthesize game SFX as 16-bit 44.1 kHz WAV, then convert to OGG Vorbis.
Run from the project root:  python3 tools/make_sfx.py
Output: assets/audio/sfx/*.ogg
Tweak numbers in the *fn() functions and re-run."""
from __future__ import annotations
import math, os, struct, subprocess, wave
import numpy as np

SR = 44100
OUT = "assets/audio/sfx"
os.makedirs(OUT, exist_ok=True)

def clamp(x):
    return np.clip(x, -1.0, 1.0).astype(np.float64)

def env(n, a=0.005, d=0.05, s=0.6, r=0.08):
    """ADSR envelope, lengths in seconds."""
    A, D, R = int(a * SR), int(d * SR), int(r * SR)
    S = max(0, n - A - D - R)
    e = np.zeros(n)
    if A: e[:A] = np.linspace(0, 1, A)
    if D: e[A:A+D] = np.linspace(1, s, D)
    if S: e[A+D:A+D+S] = s
    if R: e[A+D+S:A+D+S+R] = np.linspace(s, 0, min(R, n - (A+D+S)))
    return e

def tone(n, f0, f1=None, kind="sine"):
    t = np.arange(n) / SR
    f = f0 if f1 is None else np.linspace(f0, f1, n)
    ph = 2 * np.pi * np.cumsum(np.atleast_1d(f)) / SR
    if kind == "sine":
        return np.sin(ph)
    if kind == "square":
        return np.sign(np.sin(ph)) * 0.7
    if kind == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1) - 1
    if kind == "tri":
        return 2 * np.abs(2 * ((ph / (2 * np.pi)) % 1) - 1) - 1
    if kind == "noise":
        return np.random.default_rng(1).uniform(-1, 1, n)
    return np.sin(ph)

def noise(n, seed=0):
    return np.random.default_rng(seed).uniform(-1, 1, n)

def lpf(x, cutoff=800.0):
    """One-pole low-pass."""
    a = math.exp(-2 * math.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y

def hpf(x, cutoff=800.0):
    return x - lpf(x, cutoff)

def write_wav(path, x):
    x = clamp(x)
    data = (x * 32767).astype(np.int16)
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())

def to_ogg(wav, ogg):
    subprocess.check_call(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", ogg]
    )

def save(name, x):
    wav = os.path.join("/tmp/audio", name + ".wav")
    ogg = os.path.join(OUT, name + ".ogg")
    write_wav(wav, x)
    to_ogg(wav, ogg)
    dur = len(x) / SR
    print(f"  {name:16s}  {dur:5.2f}s  {os.path.getsize(ogg):6d} B")

# --- individual sounds -----------------------------------------------------------

def player_shot():
    n = int(0.09 * SR)
    a = tone(n, 1400, 420, "square") * env(n, 0.001, 0.02, 0.3, 0.06) * 0.28
    b = tone(n, 2800, 900, "sine") * env(n, 0.001, 0.015, 0.2, 0.05) * 0.18
    click = tone(int(0.012 * SR), 4000, 2000, "sine") * env(int(0.012 * SR), 0.0005, 0.004, 0.2, 0.006) * 0.2
    out = a + b
    out[: len(click)] += click
    return out

def missile_launch():
    n = int(0.45 * SR)
    whoosh = hpf(lpf(noise(n, 7), 2400), 200) * env(n, 0.01, 0.08, 0.5, 0.25) * 0.45
    rumble = tone(n, 180, 80, "saw") * env(n, 0.02, 0.1, 0.4, 0.2) * 0.2
    ping = tone(int(0.08 * SR), 900, 1600, "sine") * env(int(0.08 * SR), 0.002, 0.03, 0.3, 0.04) * 0.25
    out = whoosh + rumble
    out[: len(ping)] += ping
    return out

def laser_hum():
    n = int(0.22 * SR)
    a = tone(n, 620, 620, "saw") * 0.18
    b = tone(n, 1240, 1240, "sine") * 0.12
    c = tone(n, 1860, 900, "sine") * 0.08
    return (a + b + c) * env(n, 0.01, 0.04, 0.7, 0.1)

def enemy_shot():
    n = int(0.12 * SR)
    a = tone(n, 280, 90, "saw") * env(n, 0.002, 0.03, 0.35, 0.07) * 0.32
    b = tone(n, 520, 160, "square") * env(n, 0.002, 0.02, 0.25, 0.06) * 0.12
    return a + b

def hit():
    n = int(0.08 * SR)
    a = tone(n, 420, 90, "square") * env(n, 0.001, 0.015, 0.2, 0.05) * 0.3
    b = hpf(noise(n, 3), 600) * env(n, 0.001, 0.01, 0.2, 0.05) * 0.25
    return a + b

def explosion_small():
    n = int(0.45 * SR)
    boom = lpf(noise(n, 11), 700) * env(n, 0.002, 0.05, 0.45, 0.3) * 0.7
    crack = hpf(noise(n, 12), 1500) * env(n, 0.001, 0.02, 0.15, 0.15) * 0.35
    thump = tone(n, 90, 40, "sine") * env(n, 0.002, 0.06, 0.4, 0.25) * 0.45
    return boom + crack + thump

def explosion_big():
    n = int(1.1 * SR)
    boom = lpf(noise(n, 21), 400) * env(n, 0.005, 0.12, 0.5, 0.7) * 0.8
    mid = lpf(noise(n, 22), 1200) * env(n, 0.003, 0.08, 0.35, 0.5) * 0.35
    crack = hpf(noise(n, 23), 2000) * env(n, 0.001, 0.04, 0.2, 0.3) * 0.3
    thump = tone(n, 55, 28, "sine") * env(n, 0.004, 0.15, 0.5, 0.7) * 0.55
    return boom + mid + crack + thump

def emp_blast():
    n = int(0.7 * SR)
    sweep = tone(n, 1600, 80, "sine") * env(n, 0.002, 0.15, 0.4, 0.4) * 0.4
    buzz = tone(n, 90, 40, "square") * env(n, 0.01, 0.2, 0.3, 0.35) * 0.18
    spark = hpf(noise(n, 31), 1800) * env(n, 0.001, 0.05, 0.2, 0.4) * 0.22
    return sweep + buzz + spark

def mega_bomb():
    n = int(1.4 * SR)
    boom = explosion_big()
    # pad boom to n
    if len(boom) < n:
        boom = np.pad(boom, (0, n - len(boom)))
    flash = tone(n, 220, 40, "sine") * env(n, 0.002, 0.2, 0.4, 0.8) * 0.5
    rumble = lpf(noise(n, 41), 180) * env(n, 0.01, 0.3, 0.5, 0.8) * 0.45
    return boom[:n] * 0.85 + flash + rumble

def pickup():
    n = int(0.22 * SR)
    notes = [660, 880, 1320]
    out = np.zeros(n)
    step = int(0.05 * SR)
    for i, f in enumerate(notes):
        sl = int(0.12 * SR)
        s = tone(sl, f, f * 1.02, "sine") * env(sl, 0.002, 0.03, 0.4, 0.07) * 0.32
        start = i * step
        out[start:start + sl] += s[: max(0, n - start)]
    return out

def credits():
    n = int(0.16 * SR)
    a = tone(n, 880, 1320, "sine") * env(n, 0.002, 0.03, 0.4, 0.08) * 0.28
    b = tone(n, 1760, 2200, "sine") * env(n, 0.002, 0.02, 0.3, 0.06) * 0.12
    return a + b

def shield_hit():
    n = int(0.18 * SR)
    ping = tone(n, 1400, 500, "sine") * env(n, 0.001, 0.04, 0.3, 0.1) * 0.3
    clang = tone(n, 420, 180, "tri") * env(n, 0.001, 0.03, 0.25, 0.1) * 0.18
    spark = hpf(noise(n, 51), 2000) * env(n, 0.001, 0.02, 0.15, 0.08) * 0.15
    return ping + clang + spark

def ui_click():
    n = int(0.06 * SR)
    a = tone(n, 1200, 900, "sine") * env(n, 0.001, 0.01, 0.3, 0.03) * 0.28
    b = tone(n, 2400, 1800, "sine") * env(n, 0.001, 0.008, 0.2, 0.02) * 0.12
    return a + b

def ui_purchase():
    n = int(0.35 * SR)
    notes = [523, 659, 784, 1046]
    out = np.zeros(n)
    step = int(0.06 * SR)
    for i, f in enumerate(notes):
        sl = int(0.16 * SR)
        s = tone(sl, f, f, "sine") * env(sl, 0.003, 0.04, 0.45, 0.08) * 0.28
        start = i * step
        out[start:start + sl] += s[: max(0, n - start)]
    return out

SOUNDS = {
    "player_shot": player_shot,
    "missile": missile_launch,
    "laser": laser_hum,
    "enemy_shot": enemy_shot,
    "hit": hit,
    "explode": explosion_small,
    "explode_big": explosion_big,
    "emp": emp_blast,
    "megabomb": mega_bomb,
    "pickup": pickup,
    "credits": credits,
    "shield_hit": shield_hit,
    "ui": ui_click,
    "ui_buy": ui_purchase,
}

def main():
    print("Synthesizing SFX…")
    for name, fn in SOUNDS.items():
        save(name, fn())
    print("done.")

if __name__ == "__main__":
    main()
