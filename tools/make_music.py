#!/usr/bin/env python3
"""Compose and render original chiptune / retro-synth tracks for Baltic Static.

No copyrighted melodies. Tunes are written in code as note lists + a simple
subtractive/additive synth (numpy), then written as 44.1 kHz stereo WAV and
converted to OGG Vorbis with ffmpeg.

Run from the project root:  python3 tools/make_music.py
Output: assets/audio/music/*.ogg

Tweak BPM, SCALE, patterns or the mix() gains and re-run. Loops are an exact
number of bars and start/end on the tonic so they tile; a short equal-power
crossfade hides the splice.
"""
from __future__ import annotations
import math, os, subprocess, wave
import numpy as np

SR = 44100
OUT = "assets/audio/music"
os.makedirs(OUT, exist_ok=True)
os.makedirs("/tmp/audio", exist_ok=True)

# 12-TET, A4 = 440. midi 69 = A4. midi 60 = C4.
def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12.0)

# Dorian (Latvian folk-adjacent): root, 2, b3, 4, 5, 6, b7
# Numbers are scale degrees 0-6 relative to root midi.
DORIAN = [0, 2, 3, 5, 7, 9, 10]
MINOR  = [0, 2, 3, 5, 7, 8, 10]
PHRYG  = [0, 1, 3, 5, 7, 8, 10]
MAJOR  = [0, 2, 4, 5, 7, 9, 11]

def deg(root, scale, d, oct=0):
    """Scale degree (may be >6) -> midi."""
    o, i = divmod(int(d), len(scale))
    return root + scale[i] + 12 * (o + oct)

def env_adsr(n, a=0.01, d=0.08, s=0.7, r=0.1):
    A, D, R = int(a * SR), int(d * SR), int(r * SR)
    S = max(0, n - A - D - R)
    e = np.zeros(n, dtype=np.float64)
    if A: e[:A] = np.linspace(0, 1, A, endpoint=False)
    if D: e[A:A + D] = np.linspace(1, s, D, endpoint=False)
    if S: e[A + D:A + D + S] = s
    end = A + D + S
    if R and end < n:
        e[end:] = np.linspace(s, 0, n - end)
    return e

def osc(n, freq, kind="sine", phase=0.0):
    """freq may be a scalar or an array of length n (for slides)."""
    t = np.arange(n, dtype=np.float64) / SR
    if np.ndim(freq) == 0:
        ph = phase + 2 * np.pi * freq * t
    else:
        ph = phase + 2 * np.pi * np.cumsum(freq) / SR
    if kind == "sine":
        return np.sin(ph)
    if kind == "square":
        return np.sign(np.sin(ph)) * 0.72
    if kind == "pulse":  # 25% pulse, chiptune-y
        return np.where((ph / (2 * np.pi)) % 1 < 0.25, 0.8, -0.8)
    if kind == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1) - 1
    if kind == "tri":
        return 2 * np.abs(2 * ((ph / (2 * np.pi)) % 1) - 1) - 1
    return np.sin(ph)

def lpf_fft(x, cutoff):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    # gentle 2nd-order-ish slope above cutoff
    slope = np.clip((cutoff / np.maximum(f, 1.0)) ** 2, 0, 1)
    slope[f < cutoff] = 1.0
    return np.fft.irfft(X * slope, n=len(x))

def hpf_fft(x, cutoff):
    return x - lpf_fft(x, cutoff)

def noise(n, seed=0):
    return np.random.default_rng(seed).uniform(-1, 1, n)

def chorus(x, cents=8, delay=0.018):
    """Cheap stereo width: detuned delayed copy."""
    d = int(delay * SR)
    y = np.zeros_like(x)
    y[d:] = x[:-d]
    # slight amplitude as stand-in for detune (phase already delayed)
    return x, np.clip(0.7 * x + 0.5 * y, -1, 1)

# --- song helpers ---------------------------------------------------------------

class Song:
    def __init__(self, bpm, bars, beats=4):
        self.bpm = bpm
        self.beats = beats
        self.bars = bars
        self.spb = 60.0 / bpm                 # seconds per beat
        self.n = int(round(bars * beats * self.spb * SR))
        self.L = np.zeros(self.n)
        self.R = np.zeros(self.n)

    def at(self, bar, beat=0.0):
        return int(round((bar * self.beats + beat) * self.spb * SR))

    def put(self, i, sig, pan=0.0, gain=1.0):
        if i >= self.n or len(sig) == 0:
            return
        sl = sig[: self.n - i] * gain
        # equal-power pan: -1 left, +1 right
        l = math.cos((pan + 1) * 0.25 * math.pi)
        r = math.sin((pan + 1) * 0.25 * math.pi)
        self.L[i:i + len(sl)] += sl * l
        self.R[i:i + len(sl)] += sl * r

    def note(self, midi, dur_beats, kind="sine", a=0.01, d=0.08, s=0.65, r=0.12,
             slide=None, filt=None):
        n = max(1, int(dur_beats * self.spb * SR))
        if slide is None:
            w = osc(n, hz(midi), kind)
        else:
            f = np.linspace(hz(midi), hz(slide), n)
            w = osc(n, f, kind)
        w *= env_adsr(n, a, d, s, r)
        if filt:
            w = lpf_fft(w, filt)
        return w

    def mix_and_loop(self, peak=0.85, xfade=0.04):
        # soft clip + normalize
        m = max(np.max(np.abs(self.L)), np.max(np.abs(self.R)), 1e-9)
        g = peak / m
        L, R = self.L * g, self.R * g
        # equal-power crossfade of the splice so the loop is seamless
        k = int(xfade * SR)
        if 0 < k < self.n // 4:
            t = np.linspace(0, 1, k)
            fade_in = np.sin(t * 0.5 * math.pi)
            fade_out = np.cos(t * 0.5 * math.pi)
            head_L, head_R = L[:k].copy(), R[:k].copy()
            L[-k:] = L[-k:] * fade_out + head_L * fade_in
            R[-k:] = R[-k:] * fade_out + head_R * fade_in
            L[:k] = L[-k:]
            R[:k] = R[-k:]
        # stereo interleave
        stereo = np.empty(self.n * 2, dtype=np.float64)
        stereo[0::2] = np.clip(L, -1, 1)
        stereo[1::2] = np.clip(R, -1, 1)
        return stereo

def write_wav_stereo(path, interleaved):
    data = (np.clip(interleaved, -1, 1) * 32767).astype(np.int16)
    with wave.open(path, "w") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())

def to_ogg(wav, ogg, q=5):
    subprocess.check_call(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", wav,
         "-c:a", "libvorbis", f"-q:a", str(q), ogg]
    )

def to_mp3(wav, mp3, br="160k"):
    subprocess.check_call(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", wav,
         "-c:a", "libmp3lame", "-b:a", br, mp3]
    )

def save_track(name, song, preview_dir=None):
    audio = song.mix_and_loop()
    wav = os.path.join("/tmp/audio", name + ".wav")
    ogg = os.path.join(OUT, name + ".ogg")
    write_wav_stereo(wav, audio)
    to_ogg(wav, ogg)
    if preview_dir:
        to_mp3(wav, os.path.join(preview_dir, name + ".mp3"))
    dur = song.n / SR
    print(f"  {name:16s}  {dur:6.2f}s  {song.bars} bars @ {song.bpm} BPM  {os.path.getsize(ogg):7d} B")
    return dur

# --- patterns --------------------------------------------------------------------

def kick(song):
    n = int(0.22 * song.spb * SR)  # short kick
    t = np.arange(n) / SR
    f = 140 * (1 - 0.7 * np.clip(t / 0.08, 0, 1)) + 40
    w = np.sin(2 * np.pi * np.cumsum(f) / SR)
    w *= env_adsr(n, 0.001, 0.05, 0.3, 0.12)
    click = osc(int(0.01 * SR), 1800, "sine") * env_adsr(int(0.01 * SR), 0.0004, 0.003, 0.2, 0.005) * 0.4
    w[: len(click)] += click
    return w * 1.1

def snare(song, seed=0):
    n = int(0.22 * song.spb * SR)
    body = osc(n, 180, "tri") * env_adsr(n, 0.001, 0.04, 0.2, 0.1) * 0.35
    noiz = hpf_fft(noise(n, seed), 1200) * env_adsr(n, 0.001, 0.04, 0.25, 0.12)
    return (body + noiz * 0.7) * 0.85

def hat(song, open_=False, seed=0):
    n = int((0.18 if open_ else 0.07) * song.spb * SR)
    w = hpf_fft(noise(n, seed + 9), 6000) * env_adsr(n, 0.0005, 0.015, 0.15 if open_ else 0.05, 0.04 if not open_ else 0.12)
    return w * (0.28 if open_ else 0.22)

def tom(song, midi=50):
    n = int(0.28 * song.spb * SR)
    return osc(n, hz(midi), "sine", 0) * env_adsr(n, 0.002, 0.06, 0.3, 0.15) * 0.7

# --- arrangements ----------------------------------------------------------------

def drums_four(s: Song, kick_on=(0, 2), snare_on=(1, 3), hat_every=0.5, start_bar=0, end_bar=None, swing=0.0, open_hats=()):
    end_bar = end_bar or s.bars
    k, sn = kick(s), snare(s)
    for bar in range(start_bar, end_bar):
        for b in kick_on:
            s.put(s.at(bar, b), k, 0, 0.95)
        for b in snare_on:
            s.put(s.at(bar, b), sn, 0, 0.8)
        t = 0.0
        while t < s.beats - 1e-9:
            off = swing if int(round(t / hat_every)) % 2 else 0.0
            open_ = any(abs((t % s.beats) - h) < 1e-6 for h in open_hats)
            s.put(s.at(bar, t + off), hat(s, open_, seed=int(bar * 8 + t * 10)), 0.15, 1.0)
            t += hat_every


def place_bass(s, root, scale, pattern, start_bar, end_bar, kind="pulse", gain=0.45, filt=280):
    """pattern: list of (beat, degree, dur_beats, oct)."""
    for bar in range(start_bar, end_bar):
        for beat, d, dur, oct_ in pattern:
            midi = deg(root, scale, d, oct_)
            w = s.note(midi, dur, kind, a=0.005, d=0.05, s=0.7, r=0.06, filt=filt)
            s.put(s.at(bar, beat), w, 0, gain)


def place_arp(s, root, scale, degrees, start_bar, end_bar, step=0.25, oct=1, kind="tri", gain=0.18, pan=0.35, filt=1800):
    i = 0
    for bar in range(start_bar, end_bar):
        t = 0.0
        while t < s.beats - 1e-9:
            midi = deg(root, scale, degrees[i % len(degrees)], oct)
            w = s.note(midi, step * 0.95, kind, a=0.004, d=0.04, s=0.4, r=0.06, filt=filt)
            s.put(s.at(bar, t), w, pan if (i % 2 == 0) else -pan, gain)
            i += 1
            t += step


def place_pad(s, midis, start_bar, end_bar, gain=0.12, kind="saw", filt=900):
    dur = (end_bar - start_bar) * s.beats
    n = int(dur * s.spb * SR)
    acc = np.zeros(n)
    for m in midis:
        acc += osc(n, hz(m), kind) * 0.4
        acc += osc(n, hz(m) * 1.003, kind) * 0.25  # slight detune
    acc = lpf_fft(acc, filt) * env_adsr(n, 0.4, 0.6, 0.85, 0.8)
    s.put(s.at(start_bar, 0), acc, -0.2, gain)
    s.put(s.at(start_bar, 0), acc, 0.2, gain * 0.9)


def place_lead(s, root, scale, melody, start_bar, kind="square", gain=0.28, pan=-0.15, filt=2400):
    """melody: list of (beat_from_start (in beats, not bars), degree, dur, oct)."""
    for beat, d, dur, oct_ in melody:
        if d is None:
            continue
        midi = deg(root, scale, d, oct_)
        w = s.note(midi, dur, kind, a=0.008, d=0.07, s=0.6, r=0.14, filt=filt)
        # tiny vibrato
        t = np.arange(len(w)) / SR
        w *= 1 + 0.012 * np.sin(2 * np.pi * 5.2 * t)
        s.put(s.at(0, start_bar * s.beats + beat), w, pan, gain)


# =============================================================================
# TRACKS
# =============================================================================

def track_menu():
    """Calm, slightly melancholic, D Dorian. Soft drone, sparse drums, folk-ish lead."""
    bpm, bars, root, scale = 88, 28, 62, DORIAN  # D4
    s = Song(bpm, bars)
    # soft heartbeat kick on 1, light hat on 3
    k = kick(s) * 0.55
    for bar in range(bars):
        s.put(s.at(bar, 0), k, 0, 0.7)
        if bar % 2 == 1:
            s.put(s.at(bar, 2), k * 0.5, 0, 0.5)
        s.put(s.at(bar, 2), hat(s, True, bar), 0.2, 0.7)
        s.put(s.at(bar, 0.5), hat(s, False, bar + 3), 0.25, 0.45)
        s.put(s.at(bar, 1.5), hat(s, False, bar + 5), -0.25, 0.4)
        s.put(s.at(bar, 3), hat(s, False, bar + 7), 0.1, 0.5)

    # drone (D and A)
    place_pad(s, [root - 12, root, root + 7], 0, bars, gain=0.16, kind="sine", filt=700)
    place_pad(s, [root + 3, root + 7, root + 10], 8, 20, gain=0.09, kind="saw", filt=600)

    # walking bass, slow
    bass = [
        (0, 0, 2, -1), (2, 4, 2, -1),
    ]
    bass_b = [
        (0, 3, 2, -1), (2, 5, 1, -1), (3, 4, 1, -1),
    ]
    for bar in range(bars):
        pat = bass_b if (bar % 4) >= 2 else bass
        place_bass(s, root, scale, pat, bar, bar + 1, kind="tri", gain=0.38, filt=320)

    # gentle arp
    place_arp(s, root, scale, [0, 2, 4, 2, 3, 4, 6, 4], 4, bars, step=0.5, oct=1,
              kind="sine", gain=0.14, pan=0.4, filt=2200)

    # lead: two 8-bar folk phrases, then a higher answer, then a return
    # phrase A (bars 4-11)
    A = [
        (0, 4, 1.0, 1), (1, 5, 0.5, 1), (1.5, 4, 0.5, 1),
        (2, 2, 1.5, 1), (3.5, 0, 0.5, 1),
        (4, 3, 1.0, 1), (5, 4, 1.0, 1),
        (6, 2, 1.0, 1), (7, 0, 1.0, 1),
        (8, 4, 0.5, 1), (8.5, 6, 0.5, 1), (9, 7, 1.0, 1),
        (10, 6, 0.5, 1), (10.5, 4, 0.5, 1), (11, 2, 1.0, 1),
        (12, 3, 1.5, 1), (13.5, 2, 0.5, 1),
        (14, 0, 2.0, 1),
    ]
    place_lead(s, root, scale, A, 4, kind="tri", gain=0.26, pan=-0.2, filt=2600)
    # phrase B, slightly varied, higher (bars 16-23)
    B = [
        (0, 4, 0.5, 1), (0.5, 6, 0.5, 1), (1, 7, 1.0, 1),
        (2, 6, 0.5, 1), (2.5, 4, 0.5, 1), (3, 2, 1.0, 1),
        (4, 3, 1.0, 1), (5, 4, 0.5, 1), (5.5, 5, 0.5, 1),
        (6, 4, 1.0, 1), (7, 2, 1.0, 1),
        (8, 0, 1.0, 1), (9, 2, 1.0, 1),
        (10, 3, 1.5, 1), (11.5, 2, 0.5, 1),
        (12, 0, 2.0, 1),
        (14, 4, 1.0, 0), (15, 0, 1.0, 1),
    ]
    place_lead(s, root, scale, B, 16, kind="tri", gain=0.28, pan=0.15, filt=2600)
    # echo of the opening hook in the last 4 bars so the loop lands
    C = [
        (0, 4, 1.0, 1), (1, 5, 0.5, 1), (1.5, 4, 0.5, 1),
        (2, 2, 1.5, 1), (3.5, 0, 0.5, 1),
        (4, 0, 2.0, 1),
        (6, 4, 1.0, 0), (7, 0, 1.0, 0),
    ]
    place_lead(s, root, scale, C, 24, kind="tri", gain=0.24, pan=-0.1, filt=2400)
    return s


def track_level_a():
    """Driving daytime combat theme in E minor. Punchy bass + off-beat stabs."""
    bpm, bars, root, scale = 132, 36, 64, MINOR  # E4
    s = Song(bpm, bars)
    drums_four(s, kick_on=(0, 2, 2.5), snare_on=(1, 3), hat_every=0.5,
               open_hats=(1.5, 3.5), swing=0.0)
    # extra 16th hats in the chorus-like sections
    for bar in list(range(8, 16)) + list(range(24, 32)):
        for t in (0.25, 0.75, 1.25, 1.75):
            s.put(s.at(bar, t), hat(s, False, bar * 4 + int(t * 8)), 0.3, 0.45)

    # bass: root-root-fifth-root with a walk every 4th bar
    bass_a = [(0, 0, 0.5, -2), (0.5, 0, 0.5, -2), (1, 0, 0.5, -2), (1.5, 4, 0.5, -2),
              (2, 0, 0.5, -2), (2.5, 0, 0.5, -2), (3, 3, 0.5, -2), (3.5, 4, 0.5, -2)]
    bass_b = [(0, 5, 0.5, -2), (0.5, 5, 0.5, -2), (1, 5, 0.5, -2), (1.5, 7, 0.5, -2),
              (2, 4, 0.5, -2), (2.5, 4, 0.5, -2), (3, 3, 0.5, -2), (3.5, 2, 0.5, -2)]
    for bar in range(bars):
        pat = bass_b if (bar % 8) >= 4 else bass_a
        place_bass(s, root, scale, pat, bar, bar + 1, kind="pulse", gain=0.42, filt=340)

    place_pad(s, [root - 12, root, root + 7], 0, bars, gain=0.08, kind="saw", filt=500)

    # off-beat chord stabs
    stab_chords = [
        [0, 2, 4], [0, 2, 4], [0, 2, 4], [0, 2, 4],
        [5, 7, 9], [5, 7, 9], [3, 5, 7], [4, 6, 8],
    ]
    for bar in range(bars):
        ch = stab_chords[bar % 8]
        for beat in (1, 3):
            acc = np.zeros(int(0.35 * s.spb * SR))
            for d in ch:
                acc += s.note(deg(root, scale, d, 0), 0.35, "square", 0.003, 0.05, 0.3, 0.1, filt=1400)
            s.put(s.at(bar, beat), acc, 0.25 if beat == 1 else -0.25, 0.16)

    # arp in mid sections
    place_arp(s, root, scale, [0, 2, 4, 7, 4, 2, 0, 4], 8, 16, step=0.25, oct=1,
              kind="tri", gain=0.13, pan=0.45, filt=2600)
    place_arp(s, root, scale, [0, 2, 4, 7, 4, 2, 0, 4], 24, 32, step=0.25, oct=1,
              kind="tri", gain=0.13, pan=0.45, filt=2600)

    # lead hook (bars 8-15, returns 24-31)
    hook = [
        (0, 4, 0.5, 1), (0.5, 7, 0.5, 1), (1, 4, 0.5, 1), (1.5, 2, 0.5, 1),
        (2, 0, 1.0, 1), (3, 2, 0.5, 1), (3.5, 4, 0.5, 1),
        (4, 5, 0.5, 1), (4.5, 4, 0.5, 1), (5, 2, 1.0, 1),
        (6, 0, 0.5, 1), (6.5, 2, 0.5, 1), (7, 4, 1.0, 1),
        (8, 7, 0.5, 1), (8.5, 6, 0.5, 1), (9, 4, 1.0, 1),
        (10, 5, 0.5, 1), (10.5, 4, 0.5, 1), (11, 2, 1.0, 1),
        (12, 0, 0.5, 1), (12.5, 2, 0.5, 1), (13, 3, 0.5, 1), (13.5, 4, 0.5, 1),
        (14, 2, 1.0, 1), (15, 0, 1.0, 1),
    ]
    place_lead(s, root, scale, hook, 8, kind="square", gain=0.24, pan=-0.1, filt=2800)
    place_lead(s, root, scale, hook, 24, kind="square", gain=0.26, pan=-0.1, filt=3000)
    # bridging riff so the loop meets the intro
    bridge = [
        (0, 4, 0.5, 1), (0.5, 2, 0.5, 1), (1, 0, 1.0, 1),
        (2, 3, 0.5, 1), (2.5, 2, 0.5, 1), (3, 0, 1.0, 1),
        (4, 0, 0.5, 0), (4.5, 2, 0.5, 0), (5, 4, 0.5, 0), (5.5, 7, 0.5, 0),
        (6, 4, 1.0, 1), (7, 0, 1.0, 1),
    ]
    place_lead(s, root, scale, bridge, 32, kind="square", gain=0.22, pan=0.1, filt=2600)
    return s


def track_level_b():
    """Darker night / storm theme in A Phrygian. Lower, more atmosphere."""
    bpm, bars, root, scale = 116, 32, 57, PHRYG  # A3
    s = Song(bpm, bars)
    drums_four(s, kick_on=(0, 2.5), snare_on=(1, 3), hat_every=1.0, swing=0.03)
    # distant thunder-ish tom on 4 of odd bars
    for bar in range(1, bars, 2):
        s.put(s.at(bar, 3.5), tom(s, 41), 0, 0.45)

    place_pad(s, [root - 12, root, root + 7, root + 13], 0, bars, gain=0.18, kind="saw", filt=420)
    place_pad(s, [root + 3, root + 8], 8, 24, gain=0.07, kind="sine", filt=500)

    bass = [(0, 0, 1.5, -1), (1.5, 0, 0.5, -1), (2, 1, 1.0, -1), (3, 0, 1.0, -1)]
    bass2 = [(0, 3, 1.5, -1), (1.5, 4, 0.5, -1), (2, 3, 1.0, -1), (3, 1, 1.0, -1)]
    for bar in range(bars):
        place_bass(s, root, scale, bass2 if (bar % 4) >= 2 else bass, bar, bar + 1,
                   kind="saw", gain=0.4, filt=260)

    place_arp(s, root, scale, [0, 1, 3, 4, 3, 1], 4, 28, step=0.5, oct=1,
              kind="tri", gain=0.12, pan=0.5, filt=1600)

    # minor-second colour in the lead
    hook = [
        (0, 0, 1.0, 1), (1, 1, 0.5, 1), (1.5, 0, 0.5, 1),
        (2, 3, 1.5, 1), (3.5, 4, 0.5, 1),
        (4, 3, 1.0, 1), (5, 1, 1.0, 1),
        (6, 0, 2.0, 1),
        (8, 4, 0.5, 1), (8.5, 5, 0.5, 1), (9, 4, 1.0, 1),
        (10, 3, 0.5, 1), (10.5, 1, 0.5, 1), (11, 0, 1.0, 1),
        (12, 1, 1.5, 1), (13.5, 0, 0.5, 1),
        (14, 0, 2.0, 0),
    ]
    place_lead(s, root, scale, hook, 8, kind="tri", gain=0.24, pan=-0.2, filt=2000)
    place_lead(s, root, scale, hook, 20, kind="tri", gain=0.26, pan=-0.15, filt=2100)
    # last 4 bars: drop the lead, leave bass + pad so the loop is clean
    return s


def track_boss():
    """Intense boss fight in E Phrygian. Fast drums, aggressive bass, urgent lead."""
    bpm, bars, root, scale = 152, 40, 64, PHRYG  # E4
    s = Song(bpm, bars)
    drums_four(s, kick_on=(0, 0.75, 2, 2.5), snare_on=(1, 3), hat_every=0.25,
               open_hats=(1.5, 3.5))
    # fill every 8th bar
    for bar in range(7, bars, 8):
        for i, m in enumerate((48, 50, 52, 55)):
            s.put(s.at(bar, 3 + i * 0.25), tom(s, m), 0, 0.7)

    place_pad(s, [root - 12, root, root + 7], 0, bars, gain=0.09, kind="saw", filt=450)

    bass = [(0, 0, 0.5, -2), (0.5, 0, 0.25, -2), (0.75, 1, 0.25, -2),
            (1, 0, 0.5, -2), (1.5, 3, 0.5, -2),
            (2, 0, 0.5, -2), (2.5, 0, 0.5, -2),
            (3, 4, 0.25, -2), (3.25, 3, 0.25, -2), (3.5, 1, 0.5, -2)]
    bass2 = [(0, 3, 0.5, -2), (0.5, 3, 0.5, -2), (1, 4, 0.5, -2), (1.5, 3, 0.5, -2),
             (2, 1, 0.5, -2), (2.5, 0, 0.5, -2), (3, 1, 0.5, -2), (3.5, 3, 0.5, -2)]
    for bar in range(bars):
        place_bass(s, root, scale, bass2 if (bar % 8) >= 4 else bass, bar, bar + 1,
                   kind="pulse", gain=0.46, filt=380)

    place_arp(s, root, scale, [0, 1, 3, 5, 3, 1], 8, 32, step=0.25, oct=1,
              kind="square", gain=0.11, pan=0.4, filt=2200)

    hook = [
        (0, 0, 0.5, 1), (0.5, 1, 0.5, 1), (1, 3, 0.5, 1), (1.5, 5, 0.5, 1),
        (2, 4, 0.5, 1), (2.5, 3, 0.5, 1), (3, 1, 1.0, 1),
        (4, 0, 0.5, 1), (4.5, 3, 0.5, 1), (5, 5, 0.5, 1), (5.5, 7, 0.5, 1),
        (6, 5, 0.5, 1), (6.5, 3, 0.5, 1), (7, 1, 1.0, 1),
        (8, 7, 0.5, 1), (8.5, 5, 0.5, 1), (9, 4, 0.5, 1), (9.5, 3, 0.5, 1),
        (10, 1, 1.0, 1), (11, 0, 1.0, 1),
        (12, 1, 0.5, 1), (12.5, 3, 0.5, 1), (13, 5, 1.0, 1),
        (14, 3, 0.5, 1), (14.5, 1, 0.5, 1), (15, 0, 1.0, 1),
    ]
    place_lead(s, root, scale, hook, 8, kind="square", gain=0.25, pan=-0.12, filt=3200)
    place_lead(s, root, scale, hook, 24, kind="square", gain=0.28, pan=-0.08, filt=3400)
    # last 8 bars: hook fragment + drop to bass so the loop hits hard
    frag = [
        (0, 0, 0.5, 1), (0.5, 1, 0.5, 1), (1, 3, 0.5, 1), (1.5, 5, 0.5, 1),
        (2, 4, 0.5, 1), (2.5, 3, 0.5, 1), (3, 1, 1.0, 1),
        (4, 0, 0.5, 1), (4.5, 1, 0.5, 1), (5, 0, 1.0, 1),
        (6, 0, 0.5, 0), (6.5, 1, 0.5, 0), (7, 0, 1.0, 1),
    ]
    place_lead(s, root, scale, frag, 32, kind="square", gain=0.24, pan=0, filt=3000)
    return s


def track_victory():
    """Short major fanfare stinger in D major (~5 s)."""
    bpm, root, scale = 140, 62, MAJOR
    s = Song(bpm, 6)  # 6 bars * 4 beats / 140 ≈ 10.3s? wait 6*4*60/140=10.3. Use 3 bars = 5.14s
    s = Song(bpm, 3)
    # rising brass-like
    notes = [
        (0, 0, 0.5, 1), (0.5, 2, 0.5, 1), (1, 4, 0.5, 1), (1.5, 7, 0.5, 1),
        (2, 4, 0.5, 1), (2.5, 7, 0.5, 1), (3, 9, 1.0, 1),
        (4, 7, 0.5, 1), (4.5, 9, 0.5, 1), (5, 11, 0.5, 1), (5.5, 12, 0.5, 1),
        (6, 7, 0.75, 1), (6.75, 9, 0.25, 1), (7, 11, 0.5, 1), (7.5, 12, 0.5, 1),
        (8, 12, 4.0, 1),
    ]
    place_lead(s, root, scale, notes, 0, kind="square", gain=0.3, pan=0, filt=3000)
    # harmony under the last hold
    place_pad(s, [root, root + 4, root + 7, root + 12], 2, 3, gain=0.2, kind="saw", filt=1200)
    place_bass(s, root, scale, [(0, 0, 2, -1), (2, 4, 2, -1)], 0, 1, kind="tri", gain=0.3, filt=400)
    place_bass(s, root, scale, [(0, 0, 4, -1)], 2, 3, kind="tri", gain=0.35, filt=400)
    # sparkle
    for i, d in enumerate((12, 16, 19, 24)):
        w = s.note(deg(root, scale, d % 7, 2 + d // 7), 0.35, "sine", 0.002, 0.04, 0.3, 0.2)
        s.put(s.at(2, i * 0.25), w, -0.4 + i * 0.2, 0.16)
    return s


def track_gameover():
    """Falling minor stinger (~5 s)."""
    bpm, root, scale = 80, 62, MINOR  # D minor
    s = Song(bpm, 3)  # 3*4*60/80 = 9s, a bit long; 2 bars = 6s
    s = Song(bpm, 2)
    notes = [
        (0, 4, 1.0, 1), (1, 3, 1.0, 1),
        (2, 2, 1.0, 1), (3, 0, 1.0, 1),
        (4, 0, 4.0, 0),
    ]
    place_lead(s, root, scale, notes, 0, kind="tri", gain=0.28, pan=-0.1, filt=1800)
    place_pad(s, [root - 12, root, root + 3, root + 7], 0, 2, gain=0.18, kind="saw", filt=500)
    place_bass(s, root, scale, [(0, 0, 4, -2)], 0, 1, kind="sine", gain=0.4, filt=200)
    place_bass(s, root, scale, [(0, 0, 4, -2)], 1, 2, kind="sine", gain=0.35, filt=180)
    # distant rumble
    n = s.n
    rum = lpf_fft(noise(n, 77), 120) * env_adsr(n, 0.05, 0.4, 0.4, 1.5) * 0.25
    s.put(0, rum, 0, 1.0)
    return s


TRACKS = {
    "menu": track_menu,
    "level_a": track_level_a,
    "level_b": track_level_b,
    "boss": track_boss,
    "victory": track_victory,
    "gameover": track_gameover,
}


def main():
    preview = "assets/audio/preview_mp3"
    os.makedirs(preview, exist_ok=True)
    print("Composing + rendering music…")
    durs = {}
    for name, fn in TRACKS.items():
        durs[name] = save_track(name, fn(), preview_dir=preview)
    print("done.")
    return durs


if __name__ == "__main__":
    main()
