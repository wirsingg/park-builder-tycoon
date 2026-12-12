"""
Eigene, fröhliche Promo-Musik (120 BPM, C-Dur) + Effekte passend zur Bildfolge von promo.py.
Nutzt die Synth-Bausteine und CC0-Samples aus tools/sounds/build_soundpack.py.

Aufruf: python tools/marketing/music.py pops.json out.wav
"""

import json
import os
import sys

import numpy as np
import soundfile as sf

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sounds"))
import build_soundpack as sp  # noqa: E402
from build_soundpack import SR, env_ad, env_adsr, fm_bell, hp, lp, mix, noise, norm, reverb, silence  # noqa: E402

DUR = 29.0
BEAT = 0.5          # 120 BPM
HIT = 22.65         # Sprung des Avatars
rng = np.random.default_rng(11)


def midi(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def tone(freq, dur, kind="pluck", amp=1.0):
    n = int(round(dur * SR))
    t = np.arange(n) / SR
    if kind == "pluck":
        x = np.sign(np.sin(2 * np.pi * freq * t)) * 0.35 + np.sin(2 * np.pi * freq * t)
        x = lp(x, min(9000, freq * 6))
        e = env_ad(n, 0.004, 0.22)
    elif kind == "bell":
        return fm_bell(freq, dur, ratio=2.0, index=1.2, decay=0.35, amp=amp)
    elif kind == "bass":
        x = np.sin(2 * np.pi * freq * t) + 0.35 * np.sin(4 * np.pi * freq * t) + 0.15 * np.sign(np.sin(2 * np.pi * freq * t))
        x = lp(x, 900)
        e = env_adsr(n, 0.005, 0.08, 0.7, 0.05)
    elif kind == "pad":
        x = sum(np.sin(2 * np.pi * freq * d * t + rng.uniform(0, 6)) for d in (0.997, 1.0, 1.004))
        x += 0.3 * sum(np.sin(4 * np.pi * freq * d * t) for d in (0.998, 1.003))
        x = lp(x, 2500)
        e = env_adsr(n, min(0.4, dur * 0.3), 0.3, 0.8, min(0.6, dur * 0.3))
    elif kind == "lead":
        vib = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t * 4, 0, 1)
        ph = np.cumsum(2 * np.pi * freq * vib / SR)
        x = np.sin(ph) + 0.45 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph)
        e = env_adsr(n, 0.01, 0.1, 0.65, 0.08)
    return x * e * amp


def kick():
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = 50 + 110 * np.exp(-t * 30)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9) * 1.0


def snare():
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    body = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 25) * 0.5
    nz = hp(noise(0.3), 1500)[:n] * np.exp(-t * 14) * 0.6
    return body + nz


def hat(open_=False):
    d = 0.18 if open_ else 0.05
    n = int(d * SR)
    t = np.arange(n) / SR
    return hp(noise(d), 7000)[:n] * np.exp(-t * (12 if open_ else 70)) * 0.35


def crash():
    n = int(2.0 * SR)
    t = np.arange(n) / SR
    return hp(noise(2.0), 4000)[:n] * np.exp(-t * 1.6) * 0.45


# Akkorde (C-Dur): I - V - vi - IV
CHORDS = {
    "C": [48, 52, 55, 60, 64, 67],
    "G": [43, 50, 55, 59, 62, 67],
    "Am": [45, 52, 57, 60, 64, 69],
    "F": [41, 48, 53, 57, 60, 65],
}
PROG = ["C", "G", "Am", "F"]
# Melodie pro 2 Takte (8 Viertel), Halbtoene ueber C5 = 72; None = Pause
MELODY_A = [(0, 72, 1), (1, 76, 0.5), (1.5, 79, 0.5), (2, 84, 1), (3, 79, 1),
            (4, 81, 0.5), (4.5, 79, 0.5), (5, 76, 1), (6, 74, 1.5), (7.5, 76, 0.5),
            (8, 77, 1), (9, 76, 0.5), (9.5, 74, 0.5), (10, 72, 1), (11, 74, 1),
            (12, 76, 1), (13, 79, 1), (14, 77, 0.5), (14.5, 76, 0.5), (15, 74, 1)]


def bar_chord(bar):
    return PROG[bar % 4]


def build(pops, out_path):
    L = int(DUR * SR) + SR
    music = np.zeros(L)
    drums = np.zeros(L)
    sfx = np.zeros(L)

    def put(buf, x, at, gain=1.0):
        if at < 0 or at >= DUR + 0.5:
            return
        mix(buf, x, at, gain)

    # --- Intro 0-6 s: Pad + Glitzer-Arpeggio, steigend ---
    for bar in range(3):
        ch = CHORDS[PROG[bar % 4]]
        for nn in ch[1:4]:
            put(music, tone(midi(nn + 12), 2.1, "pad"), bar * 2.0, 0.10 + bar * 0.03)
        for k in range(8):
            nn = ch[3 + (k % 3)] + 12
            put(music, tone(midi(nn), 0.4, "bell"), bar * 2.0 + k * 0.25, 0.10 + 0.02 * bar)
    # Riser in den Drop
    n = int(1.6 * SR)
    put(sfx, hp(noise(1.6), 2000)[:n] * np.linspace(0, 1, n) ** 2 * 0.25, 4.4)
    put(sfx, sp.whoosh(1.4, down=True), 3.2, 0.35)

    # --- Groove 6.0-22.0 s ---
    def groove(t0, t1, melody_from=0):
        b = 0
        t = t0
        while t < t1 - 1e-6:
            bar = int(round((t - t0) / 2.0))
            beat = int(round((t - t0) / BEAT))
            # Drums
            if beat % 4 in (0, 2):
                put(drums, kick(), t, 0.9)
            if beat % 4 in (1, 3):
                put(drums, snare(), t, 0.55)
            put(drums, hat(), t + BEAT / 2, 0.8)
            put(drums, hat(), t, 0.35)
            # Bass (Grundton, Achtel)
            ch = CHORDS[bar_chord(bar + melody_from // 4)]
            root = ch[0] - 12 if ch[0] > 44 else ch[0]
            for e in range(2):
                nn = root + (12 if (beat % 2 == 1 and e == 1) else 0)
                put(music, tone(midi(nn), BEAT / 2 * 0.9, "bass"), t + e * BEAT / 2, 0.42)
            # Akkord-Plucks auf Off-Beats
            for nn in ch[3:6]:
                put(music, tone(midi(nn), 0.25, "pluck"), t + BEAT / 2, 0.07)
            t += BEAT
            b += 1
        # Melodie (16 Viertel = 2 Akkordrunden = 8 s), Wiederholung
        span = t1 - t0
        rep = 0
        while rep * 8.0 < span:
            for (pos, nn, d) in MELODY_A:
                at = t0 + rep * 8.0 + pos * BEAT
                if at < t1 - 0.05:
                    put(music, tone(midi(nn), d * BEAT * 0.95, "lead"), at, 0.16)
                    put(music, tone(midi(nn + 12), 0.3, "bell"), at, 0.05)
            rep += 1

    groove(6.0, 20.0)
    # Breakdown 20-22.65: nur Pad + Snare-Wirbel
    for nn in CHORDS["F"][2:5]:
        put(music, tone(midi(nn + 12), 2.0, "pad"), 20.0, 0.16)
    for nn in CHORDS["G"][2:5]:
        put(music, tone(midi(nn + 12), 0.9, "pad"), 21.8, 0.18)
    k = 0
    t = 20.65
    while t < HIT - 0.05:
        step = BEAT / 2 if t < 21.65 else BEAT / 4
        put(drums, snare(), t, 0.15 + 0.4 * (t - 20.65) / 2.0)
        t += step
    n = int(2.0 * SR)
    put(sfx, hp(noise(2.0), 1500)[:n] * np.linspace(0, 1, n) ** 3 * 0.3, HIT - 2.0)
    # Sprung: Hit + Crash + Jubel-Sound
    put(drums, kick(), HIT, 1.2)
    put(drums, crash(), HIT, 1.0)
    put(sfx, sp.sparkle(True, 0.7), HIT + 0.05, 0.35)
    groove(HIT, 26.15, melody_from=0)
    # Logo: Fanfare + Schlussakkord
    put(drums, kick(), 26.15, 1.1)
    put(drums, crash(), 26.15, 0.9)
    put(sfx, sp.fanfare(), 26.15, 0.55)
    for nn in CHORDS["C"]:
        put(music, tone(midi(nn + 12), 2.8, "pad"), 26.15, 0.13)
    put(music, tone(midi(36), 2.0, "bass"), 26.15, 0.5)

    # --- Pops aus der Bildfolge ---
    place = sp.place()
    last_tile = -1
    for (t, kind) in pops:
        if kind == "tile":
            if t - last_tile < 0.07:
                continue
            last_tile = t
            f = 700 + 900 * min(1.0, (t - 6.0) / 1.4)
            put(sfx, tone(f, 0.12, "bell"), t + 0.05, 0.12)
        elif kind == "big":
            put(sfx, place, t, 0.7)
            put(sfx, tone(midi(84), 0.5, "bell"), t + 0.1, 0.25)
            put(sfx, tone(midi(91), 0.5, "bell"), t + 0.18, 0.2)
        elif kind == "mid":
            put(sfx, place, t, 0.5)
            put(sfx, tone(midi(88), 0.4, "bell"), t + 0.1, 0.18)
        elif kind == "small":
            put(sfx, tone(midi(rng.choice([84, 86, 88, 91, 93])), 0.25, "bell"), t + 0.05, 0.08)
        elif kind == "guest":
            put(sfx, tone(midi(rng.choice([96, 98, 100])), 0.18, "bell"), t + 0.05, 0.05)

    music = reverb(music, 0.9, 0.22, 0.6)
    out = music * 1.0 + drums * 0.8 + sfx * 1.0
    out = out[: int(DUR * SR)]
    # Ein- und Ausblenden
    n = len(out)
    out[: int(0.3 * SR)] *= np.linspace(0, 1, int(0.3 * SR))
    fo = int(1.2 * SR)
    out[-fo:] *= np.linspace(1, 0, fo)
    out = np.tanh(out * 1.3) / np.tanh(1.3)
    out = norm(out, 0.89)
    sf.write(out_path, np.stack([out, out], axis=1), SR)
    print("geschrieben:", out_path)


if __name__ == "__main__":
    with open(sys.argv[1]) as fh:
        pops = json.load(fh)
    build(pops, sys.argv[2])
