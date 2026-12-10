"""
Baut das Sound-Paket für Park Builder Tycoon.

Quellen:
  - samples/: CC0-Aufnahmen von Kenney (www.kenney.nl, Interface/Impact/RPG/Digital Audio) – frei nutzbar
  - alles andere wird hier per Synthese erzeugt (Münzen, Kasse, Fanfare, Schreie, Menschenmenge,
    Vögel, Wasser, Fahrgeschäft-Geräusche, Parkmusik ...)

Ausgabe (tools/sounds/out/):
  Sfx.ogg, Loops.ogg, Music.ogg, Ambient.ogg -> diese Dateien werden als Audio bei Roblox hochgeladen
  preview/*.ogg                   -> jeder Sound einzeln zum Anhören
  ../../src/shared/SoundSheet.lua -> wo jeder Sound im Paket liegt (wird automatisch geschrieben)

Aufruf:  python tools/sounds/build_soundpack.py   (braucht numpy, scipy, soundfile)
"""

import os
import random

import numpy as np
import soundfile as sf
from scipy import signal

HERE = os.path.dirname(os.path.abspath(__file__))
SAMPLES = os.path.join(HERE, "samples")
OUT = os.path.join(HERE, "out")
SHEET_LUA = os.path.join(HERE, "..", "..", "src", "shared", "SoundSheet.lua")
SR = 44100
rng = np.random.default_rng(2026)


# ---------------------------------------------------------------------------
# Grundbausteine
# ---------------------------------------------------------------------------
def write_ogg(path, data):
    """OGG/Vorbis in kleinen Blöcken schreiben (libsndfile stürzt bei großen Einzel-Schreibvorgängen ab)."""
    with sf.SoundFile(path, "w", samplerate=SR, channels=1, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(data), 8192):
            f.write(data[i:i + 8192])


def t_axis(dur):
    return np.arange(int(round(dur * SR))) / SR


def silence(dur):
    return np.zeros(int(round(dur * SR)))


def load(name, gain=1.0):
    d, sr = sf.read(os.path.join(SAMPLES, name + ".ogg"))
    if d.ndim > 1:
        d = d.mean(axis=1)
    if sr != SR:
        d = signal.resample(d, int(len(d) * SR / sr))
    return d * gain


def layer(*xs):
    """Addiert Signale unterschiedlicher Länge."""
    n = max(len(x) for x in xs)
    out = np.zeros(n)
    for x in xs:
        out[: len(x)] += x
    return out


def norm(x, peak=0.9):
    m = np.max(np.abs(x)) + 1e-9
    return x / m * peak


def env_ad(n, attack, decay_tau):
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-np.maximum(t - attack, 0) / decay_tau)


def env_adsr(n, a, d, s, r):
    out = np.ones(n) * s
    na, nd, nr = int(round(a * SR)), int(round(d * SR)), int(round(r * SR))
    na = min(na, n)
    out[:na] = np.linspace(0, 1, na)
    nd = min(nd, n - na)
    out[na:na + nd] = np.linspace(1, s, nd)
    if nr > 0 and nr < n:
        out[-nr:] *= np.linspace(1, 0, nr)
    return out


def bp(x, lo, hi, order=2):
    sos = signal.butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lp(x, f, order=2):
    sos = signal.butter(order, f, btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def hp(x, f, order=2):
    sos = signal.butter(order, f, btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def noise(dur):
    return rng.standard_normal(int(round(dur * SR)))


def brown(dur):
    x = np.cumsum(rng.standard_normal(int(round(dur * SR))))
    x = hp(x, 20)
    return x / (np.max(np.abs(x)) + 1e-9)


def mix(dst, src, at, gain=1.0):
    i = int(round(at * SR))
    if i >= len(dst):
        return dst
    n = min(len(src), len(dst) - i)
    dst[i:i + n] += src[:n] * gain
    return dst


def mix_wrap(dst, src, at, gain=1.0):
    """Für nahtlose Schleifen: was hinten übersteht, kommt vorne wieder rein."""
    i = int(round(at * SR)) % len(dst)
    for k in range(0, len(src), len(dst)):
        chunk = src[k:k + len(dst)]
        idx = (np.arange(len(chunk)) + i) % len(dst)
        np.add.at(dst, idx, chunk * gain)
    return dst


def fm_bell(freq, dur, ratio=3.5, index=3.0, decay=0.6, amp=1.0):
    t = t_axis(dur)
    modenv = np.exp(-t / (decay * 0.5))
    mod = np.sin(2 * np.pi * freq * ratio * t) * index * modenv
    return np.sin(2 * np.pi * freq * t + mod) * np.exp(-t / decay) * amp


def sine(freq, dur, amp=1.0):
    t = t_axis(dur)
    return np.sin(2 * np.pi * freq * t) * amp


def saw(freq, dur):
    t = t_axis(dur)
    return signal.sawtooth(2 * np.pi * freq * t)


def chirp(f0, f1, dur, method="logarithmic"):
    t = t_axis(dur)
    return signal.chirp(t, f0=f0, f1=f1, t1=dur, method=method)


def reverb(x, size=0.6, wet=0.25, decay=0.35):
    n = int(round(size * SR))
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR / decay)
    ir = lp(ir, 5000)
    ir[0] = 0
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    wetsig = signal.fftconvolve(x, ir)[:len(x)]
    return x * (1 - wet) + wetsig * wet * 2.0


def fade(x, fin=0.005, fout=0.02):
    n = len(x)
    a, b = int(round(fin * SR)), int(round(fout * SR))
    if a > 0:
        x[:a] *= np.linspace(0, 1, a)
    if b > 0:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def seamless(x, xfade=0.25):
    """Macht eine Schleife nahtlos: Ende wird weich in den Anfang geblendet."""
    n = int(round(xfade * SR))
    out = x[:-n].copy()
    ramp = np.linspace(0, 1, n)
    out[:n] = out[:n] * ramp + x[-n:] * (1 - ramp)
    return out


# ---------------------------------------------------------------------------
# Stimmen (Formant-Synthese) für Schreie und Menschenmenge
# ---------------------------------------------------------------------------
VOWELS = {
    "a": [(800, 80), (1150, 90), (2900, 120)],
    "e": [(400, 60), (2000, 100), (2550, 120)],
    "i": [(300, 50), (2300, 100), (3000, 120)],
    "o": [(450, 70), (800, 80), (2830, 100)],
    "u": [(325, 50), (700, 60), (2530, 100)],
}


def glottal(f0_curve):
    phase = np.cumsum(f0_curve / SR)
    src = signal.sawtooth(2 * np.pi * phase, 0.85)
    return src + rng.standard_normal(len(src)) * 0.08


def formant(src, vowel, shift=1.0):
    out = np.zeros_like(src)
    for i, (f, bw) in enumerate(VOWELS[vowel]):
        f = min(f * shift, SR / 2 - 500)
        out += bp(src, max(f - bw, 50), f + bw, order=2) * (1.0 / (i + 1))
    return out


def scream(dur=2.2, f0=420, vowel="a", glide=1.3, seed=0):
    r = np.random.default_rng(seed)
    n = int(round(dur * SR))
    t = np.arange(n) / SR
    vib = 1 + 0.03 * np.sin(2 * np.pi * r.uniform(5, 7) * t)
    curve = f0 * (1 + (glide - 1) * np.sin(np.pi * t / dur) ** 0.7) * vib
    src = glottal(curve)
    v = formant(src, vowel, shift=1.15) + formant(src, "o", shift=1.1) * 0.3
    v = v * env_adsr(n, 0.08, 0.3, 0.8, 0.6)
    return norm(v, 0.8)


def crowd_scream(dur=3.0, voices=6, seed=1):
    out = silence(dur + 0.5)
    r = np.random.default_rng(seed)
    for k in range(voices):
        s = scream(dur * r.uniform(0.6, 1.0), f0=r.uniform(330, 620), vowel=r.choice(["a", "a", "o", "u", "e"]), glide=r.uniform(1.1, 1.45), seed=seed * 10 + k)
        mix(out, s, r.uniform(0, 0.4), r.uniform(0.5, 1.0))
    return norm(reverb(out, 0.8, 0.2), 0.85)


def babble(dur, voices=24, seed=3):
    """Gemurmel einer Menschenmenge (nahtlos)."""
    n = int(round(dur * SR))
    out = np.zeros(n)
    r = np.random.default_rng(seed)
    for k in range(voices):
        f0 = r.uniform(95, 260)
        t = np.arange(n) / SR
        curve = f0 * (1 + 0.12 * np.sin(2 * np.pi * r.uniform(0.2, 0.6) * t + r.uniform(0, 6)))
        src = glottal(curve)
        voice = np.zeros(n)
        pos = 0
        while pos < n:
            syl = int(r.uniform(0.12, 0.3) * SR)
            seg = src[pos:pos + syl]
            if len(seg) == 0:
                break
            vw = r.choice(list(VOWELS.keys()))
            e = np.hanning(len(seg)) ** 0.7
            if r.random() < 0.12:
                e *= 0  # Pause
            voice[pos:pos + len(seg)] = formant(seg, vw, shift=r.uniform(0.9, 1.2)) * e
            pos += syl
        out += voice * r.uniform(0.3, 1.0)
    out = lp(out, 2800) + lp(noise(dur), 900) * 0.02
    return norm(seamless(np.concatenate([out, out[: int(round(0.3 * SR))]]), 0.3), 0.7)


# ---------------------------------------------------------------------------
# Einzel-Effekte
# ---------------------------------------------------------------------------
def coin(pitch=1.0):
    a = fm_bell(1568 * pitch, 0.12, ratio=2.01, index=1.5, decay=0.08)
    b = fm_bell(2093 * pitch, 0.45, ratio=2.01, index=1.2, decay=0.18)
    out = silence(0.55)
    mix(out, a, 0)
    mix(out, b, 0.07)
    mix(out, hp(noise(0.03), 4000) * env_ad(int(round(0.03 * SR)), 0.001, 0.008), 0, 0.15)
    return norm(out, 0.7)


def coins_many():
    out = silence(1.1)
    for k in range(6):
        mix(out, coin(rng.uniform(0.92, 1.12)), k * 0.07 + rng.uniform(0, 0.02), rng.uniform(0.5, 0.9))
    mix(out, load("handle_coins"), 0.05, 0.7)
    return norm(out, 0.8)


def cash_register():
    out = silence(1.6)
    drawer = bp(noise(0.25), 300, 2500) * env_adsr(int(round(0.25 * SR)), 0.01, 0.05, 0.6, 0.1)
    mix(out, drawer, 0.0, 0.35)
    mix(out, load("metal_latch"), 0.0, 0.6)
    mix(out, fm_bell(2093, 1.2, ratio=2.0, index=1.2, decay=0.45), 0.12, 0.55)
    mix(out, fm_bell(2637, 1.0, ratio=2.0, index=1.0, decay=0.4), 0.2, 0.35)
    mix(out, load("handle_coins_2"), 0.25, 0.6)
    return norm(reverb(out, 0.4, 0.15), 0.85)


def sparkle(up=True, dur=0.9):
    out = silence(dur + 0.5)
    notes = [1047, 1319, 1568, 2093, 2637, 3136]
    if not up:
        notes = notes[::-1]
    for i, f in enumerate(notes):
        mix(out, fm_bell(f, 0.6, ratio=2.0, index=1.0, decay=0.25), i * dur / len(notes), 0.6)
    mix(out, hp(noise(dur), 6000) * np.linspace(0.0, 1, int(round(dur * SR))) * 0.05, 0)
    return norm(reverb(out, 0.6, 0.3), 0.75)


def brass(freq, dur):
    n = int(round(dur * SR))
    t = np.arange(n) / SR
    x = signal.sawtooth(2 * np.pi * freq * t * (1 + 0.004 * np.sin(2 * np.pi * 5.5 * t)))
    cutoff_env = 600 + 4000 * env_adsr(n, 0.04, 0.2, 0.5, 0.15)
    # zeitvariabler Tiefpass in Blöcken
    out = np.zeros(n)
    block = 512
    zi = None
    for i in range(0, n, block):
        c = cutoff_env[min(i, n - 1)]
        b, a = signal.butter(2, min(c, SR / 2 - 100), fs=SR)
        if zi is None:
            zi = signal.lfilter_zi(b, a) * 0
        out[i:i + block], zi = signal.lfilter(b, a, x[i:i + block], zi=zi)
    return out * env_adsr(n, 0.03, 0.1, 0.8, 0.12)


def fanfare():
    out = silence(2.6)
    seq = [(523, 0.0, 0.16), (659, 0.16, 0.16), (784, 0.32, 0.16), (1047, 0.48, 1.2)]
    for f, at, d in seq:
        mix(out, brass(f, d), at, 0.5)
        mix(out, brass(f / 2, d), at, 0.25)
    for f in (523, 659, 784):
        mix(out, brass(f, 1.2), 0.48, 0.25)
    mix(out, sparkle(True, 0.8), 0.5, 0.4)
    mix(out, lp(noise(1.2), 6000) * env_ad(int(round(1.2 * SR)), 0.005, 0.4) * 0.15, 0.48)  # Becken
    return norm(reverb(out, 0.9, 0.3, 0.5), 0.85)


def build_done():
    out = silence(1.4)
    for i, f in enumerate([784, 1047, 1319, 1568]):
        mix(out, fm_bell(f, 0.9, ratio=3.0, index=1.5, decay=0.35), i * 0.09, 0.55)
    mix(out, load("confirmation_002"), 0.0, 0.5)
    return norm(reverb(out, 0.6, 0.25), 0.8)


def hammer_hits(dur=1.2, count=3):
    out = silence(dur)
    names = ["impactWood_medium_001", "impactWood_medium_003", "impactPlank_medium_002"]
    for k in range(count):
        mix(out, load(names[k % 3]), k * dur / count, 0.9)
    return norm(out, 0.85)


def place():
    out = silence(0.8)
    mix(out, load("impactPlank_medium_000"), 0)
    mix(out, lp(noise(0.25), 300) * env_ad(int(round(0.25 * SR)), 0.002, 0.06), 0, 0.6)
    mix(out, load("cloth_2"), 0.05, 0.3)
    return norm(out, 0.85)


def demolish():
    out = silence(1.8)
    mix(out, load("impactWood_heavy_001"), 0)
    mix(out, load("impactMining_001"), 0.12, 0.8)
    mix(out, load("impactPlank_medium_002"), 0.25, 0.8)
    rubble = lp(noise(1.2), 1800) * env_ad(int(round(1.2 * SR)), 0.01, 0.35)
    gr = np.zeros_like(rubble)
    idx = rng.integers(0, len(gr), 160)
    gr[idx] = rng.uniform(-1, 1, 160)
    gr = bp(gr, 800, 5000) * env_ad(len(gr), 0.01, 0.4) * 4
    mix(out, rubble, 0.15, 0.5)
    mix(out, gr, 0.15, 0.5)
    return norm(out, 0.9)


def crunch(count=3):
    out = silence(0.25 * count + 0.2)
    for k in range(count):
        n = int(rng.uniform(0.09, 0.14) * SR)
        g = np.zeros(n)
        idx = rng.integers(0, n, 90)
        g[idx] = rng.uniform(-1, 1, 90)
        g = bp(g, 1200, 7000) * 3 + bp(noise((n + 2) / SR)[:n], 300, 2500) * 0.4
        g *= env_ad(n, 0.003, 0.05)
        mix(out, g, k * 0.22 + rng.uniform(0, 0.03), rng.uniform(0.7, 1.0))
    return norm(out, 0.75)


def slurp(dur=1.1):
    n = int(round(dur * SR))
    t = np.arange(n) / SR
    x = noise(dur)
    out = np.zeros(n)
    block = 1024
    for i in range(0, n, block):
        tt = t[i]
        fc = 500 + 1600 * (tt / dur) ** 1.4 + 300 * np.sin(2 * np.pi * 9 * tt)
        out[i:i + block] = bp(x[i:i + block], fc * 0.8, fc * 1.25)
    gurgle = 0.5 + 0.5 * np.sin(2 * np.pi * 14 * t) ** 2
    return norm(out * gurgle * env_adsr(n, 0.05, 0.2, 0.8, 0.2), 0.6)


def flush():
    dur = 2.6
    n = int(round(dur * SR))
    t = np.arange(n) / SR
    x = noise(dur)
    out = np.zeros(n)
    block = 2048
    for i in range(0, n, block):
        fc = 700 + 500 * np.sin(2 * np.pi * 1.7 * t[i]) + 300 * (1 - t[i] / dur)
        out[i:i + block] = bp(x[i:i + block], fc * 0.5, fc * 1.6)
    out *= env_adsr(n, 0.05, 0.5, 0.7, 1.2)
    lever = load("metal_click")
    res = silence(dur + 0.3)
    mix(res, lever, 0, 0.7)
    mix(res, out, 0.15, 1.0)
    for k in range(10):
        mix(res, chirp(rng.uniform(250, 500), rng.uniform(800, 1400), 0.04) * env_ad(int(round(0.04 * SR)), 0.002, 0.012), 1.6 + k * 0.08, 0.25)
    return norm(reverb(res, 0.4, 0.3), 0.8)


def ding_dong():
    out = silence(1.8)
    mix(out, fm_bell(1319, 1.4, ratio=1.0, index=0.8, decay=0.6), 0, 0.6)
    mix(out, fm_bell(1047, 1.4, ratio=1.0, index=0.8, decay=0.6), 0.35, 0.6)
    return norm(reverb(out, 0.6, 0.25), 0.75)


def ride_bell():
    out = silence(1.8)
    # sanftes Abfahrts-Signal: G-C-E-G (C-Dur, passt zur Musik)
    for k, f in enumerate((784, 1047, 1319, 1568)):
        mix(out, fm_bell(f, 1.0, ratio=2.0, index=0.9, decay=0.4), k * 0.16, 0.55)
    return norm(reverb(out, 0.5, 0.2), 0.8)


def air_horn():
    dur = 1.1
    out = np.zeros(int(round(dur * SR)))
    for f in (262, 330, 392):  # C-Dur-Dreiklang statt schiefem Hupton
        out += saw(f, dur) * 0.33
    out = lp(out, 1600) * env_adsr(len(out), 0.03, 0.1, 0.85, 0.2)
    return norm(reverb(out, 0.5, 0.2), 0.8)


def brake_hiss(dur=1.4):
    n = int(round(dur * SR))
    return norm(hp(noise(dur), 2500) * env_ad(n, 0.01, 0.45), 0.6)


def whoosh(dur=1.1, down=True):
    n = int(round(dur * SR))
    t = np.arange(n) / SR
    x = noise(dur)
    out = np.zeros(n)
    for i in range(0, n, 1024):
        k = t[i] / dur
        fc = (2500 - 2000 * k) if down else (400 + 2000 * k)
        out[i:i + 1024] = bp(x[i:i + 1024], fc * 0.6, fc * 1.5)
    e = np.sin(np.pi * t / dur) ** 1.5
    return norm(out * e, 0.7)


def splash():
    out = silence(1.2)
    body = lp(noise(0.8), 2500) * env_ad(int(round(0.8 * SR)), 0.005, 0.18)
    mix(out, body, 0, 0.8)
    for k in range(18):
        f0 = rng.uniform(600, 1800)
        d = chirp(f0, f0 * 1.8, 0.03) * env_ad(int(round(0.03 * SR)), 0.001, 0.01)
        mix(out, d, rng.uniform(0.1, 0.9), rng.uniform(0.1, 0.3))
    return norm(out, 0.8)


def bump():
    out = silence(0.7)
    mix(out, load("impactPunch_heavy_001"), 0, 0.8)
    mix(out, load("impactSoft_heavy_002"), 0.0, 0.6)
    mix(out, load("impactMetal_light_001"), 0.02, 0.3)
    return norm(out, 0.85)


def drop_release():
    out = silence(1.6)
    mix(out, load("impactMetal_heavy_002"), 0, 0.9)
    mix(out, brake_hiss(0.8), 0.02, 0.5)
    mix(out, whoosh(1.4, down=True), 0.1, 0.8)
    return norm(out, 0.85)


def purchase():
    out = np.concatenate([cash_register(), silence(0.4)])
    mix(out, sparkle(True, 0.6), 0.25, 0.5)
    return norm(out, 0.85)


def guest_happy():
    out = silence(0.4)
    mix(out, load("pluck_002"), 0, 0.8)
    mix(out, fm_bell(1568, 0.3, ratio=2, index=0.6, decay=0.12), 0.05, 0.3)
    return norm(out, 0.6)


def eat_finish():
    out = silence(0.6)
    mix(out, load("cloth_2"), 0, 0.6)
    mix(out, load("pluck_002"), 0.1, 0.5)
    return norm(out, 0.6)


# ---------------------------------------------------------------------------
# Schleifen (alle nahtlos)
# ---------------------------------------------------------------------------
def hum(dur, f0, harmonics=(1, 0.5, 0.25, 0.12), wobble=0.3):
    t = t_axis(dur)
    out = np.zeros_like(t)
    for k, a in enumerate(harmonics):
        out += np.sin(2 * np.pi * f0 * (k + 1) * t + wobble * np.sin(2 * np.pi * 0.5 * t)) * a
    return out


def loop_motor(dur=6.0, f0=50, whine=310):
    x = hum(dur + 0.3, f0) * 0.5 + sine(whine, dur + 0.3) * 0.04 + lp(brown(dur + 0.3), 300) * 0.3
    return norm(seamless(x, 0.3), 0.6)


def loop_chain(dur=4.0, rate=7.0):
    out = lp(brown(dur), 250) * 0.25
    click = load("metal_click") if os.path.exists(os.path.join(SAMPLES, "metal_click.ogg")) else hp(noise(0.03), 2000)
    click = click[: int(round(0.08 * SR))]
    k = 0
    while k / rate < dur:
        mix_wrap(out, click, k / rate, 0.45 + 0.1 * (k % 2))
        k += 1
    out += hum(dur, 60) * 0.12
    return norm(out, 0.7)


def loop_roll(dur=4.0):
    x = lp(brown(dur + 0.3), 500) * 0.8 + bp(noise(dur + 0.3), 150, 900) * 0.15
    t = t_axis(dur + 0.3)
    x *= 1 + 0.25 * np.sin(2 * np.pi * 3.1 * t)
    rattle = np.zeros_like(x)
    idx = rng.integers(0, len(x), 220)
    rattle[idx] = rng.uniform(-1, 1, 220)
    rattle = bp(rattle, 600, 3500) * 3
    return norm(seamless(x + rattle, 0.3), 0.8)


def loop_bumper(dur=5.0):
    t = t_axis(dur)
    buzz = signal.square(2 * np.pi * 120 * t) * 0.15 + hum(dur, 60) * 0.25
    buzz = lp(buzz, 1500)
    sparks = np.zeros_like(t)
    for k in range(14):
        at = rng.uniform(0, dur)
        n = int(rng.uniform(0.02, 0.07) * SR)
        burst = hp(noise(n / SR), 3000) * env_ad(n, 0.001, 0.01)
        mix_wrap(sparks, burst, at, rng.uniform(0.3, 0.8))
    music_like = lp(brown(dur), 120) * 0.3
    return norm(buzz + sparks + music_like, 0.6)


def loop_creak(dur=8.0):
    out = loop_motor(dur, 45, 200) * 0.6
    for k, name in enumerate(["creak_1", "creak_2", "creak_3"]):
        mix_wrap(out, load(name), 1.0 + k * 2.6 + rng.uniform(0, 0.5), 0.35)
    return norm(out, 0.6)


def loop_construction(dur=8.0):
    out = lp(brown(dur), 200) * 0.05
    names = ["impactWood_medium_001", "impactWood_medium_003", "impactPlank_medium_002", "impactWood_light_002", "impactMetal_light_001"]
    at = 0.2
    while at < dur - 0.2:
        mix_wrap(out, load(rng.choice(names)), at, rng.uniform(0.4, 0.9))
        at += rng.choice([0.35, 0.4, 0.45, 1.2, 1.6])
    # Säge
    saw_n = int(round(1.6 * SR))
    t = np.arange(saw_n) / SR
    sawsig = bp(noise(1.6), 1500, 5000) * (0.5 + 0.5 * np.sin(2 * np.pi * 3 * t) ** 2) * env_adsr(saw_n, 0.1, 0.1, 0.9, 0.2)
    mix_wrap(out, sawsig, 4.5, 0.25)
    return norm(out, 0.7)


def loop_water(dur=6.0):
    out = lp(noise(dur + 0.3), 800) * 0.05 + bp(noise(dur + 0.3), 2000, 6000) * 0.01
    out = seamless(out, 0.3)
    for k in range(120):
        f0 = rng.uniform(300, 1200)
        d = rng.uniform(0.015, 0.05)
        b = chirp(f0, f0 * rng.uniform(1.4, 2.2), d) * env_ad(int(round(d * SR)), 0.002, d / 3)
        mix_wrap(out, b, rng.uniform(0, dur), rng.uniform(0.05, 0.2))
    return norm(out, 0.6)


def loop_fountain(dur=5.0):
    x = hp(noise(dur + 0.3), 900) * 0.4 + lp(noise(dur + 0.3), 1200) * 0.4
    t = t_axis(dur + 0.3)
    x *= 1 + 0.15 * np.sin(2 * np.pi * 0.8 * t)
    out = seamless(x, 0.3)
    for k in range(60):
        f0 = rng.uniform(800, 2500)
        b = chirp(f0, f0 * 1.6, 0.02) * env_ad(int(round(0.02 * SR)), 0.001, 0.006)
        mix_wrap(out, b, rng.uniform(0, dur), 0.15)
    return norm(out, 0.6)


def bird_call(kind):
    if kind == 0:  # Zwitschern
        out = silence(0.5)
        for k in range(rng.integers(3, 7)):
            f = rng.uniform(3000, 5200)
            d = rng.uniform(0.03, 0.07)
            c = chirp(f, f * rng.uniform(0.7, 1.35), d) * np.hanning(int(round(d * SR)))
            mix(out, c, k * 0.07, 0.6)
        return out
    if kind == 1:  # Triller
        d = 0.6
        t = t_axis(d)
        f = 3800 + 600 * np.sin(2 * np.pi * 28 * t)
        return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.hanning(len(t)) * 0.5
    d = 0.35  # Pfiff
    return chirp(2200, 3400, d) * np.hanning(int(round(d * SR))) * 0.5


def loop_birds(dur=10.0):
    out = lp(noise(dur), 300) * 0.004
    at = 0.3
    while at < dur:
        mix_wrap(out, bird_call(int(rng.integers(0, 3))), at, rng.uniform(0.3, 1.0))
        at += rng.uniform(0.4, 1.6)
    return norm(reverb(out, 0.5, 0.2), 0.5)


def loop_fryer(dur=5.0):
    out = hp(noise(dur + 0.3), 3000) * 0.08
    out = seamless(out, 0.3)
    idx = rng.integers(0, len(out), 900)
    pops = np.zeros_like(out)
    pops[idx] = rng.uniform(-1, 1, 900)
    pops = bp(pops, 2000, 9000) * 2.5
    return norm(out + pops, 0.55)


def loop_lava(dur=6.0):
    rumble = lp(brown(dur + 0.3), 120)
    out = seamless(rumble, 0.3) * 0.7
    idx = rng.integers(0, len(out), 140)
    pops = np.zeros_like(out)
    pops[idx] = rng.uniform(-1, 1, 140)
    out += bp(pops, 300, 3000) * 2
    return norm(out, 0.7)


def loop_lift(dur=4.0):
    t = t_axis(dur)
    x = hum(dur, 98, (1, 0.6, 0.4, 0.3)) * 0.4 + sine(784, dur) * 0.03
    return norm(x + loop_chain(dur, 10) * 0.4, 0.6)


# ---------------------------------------------------------------------------
# Motoren (Weltautos, Karts): exakt periodisch -> nahtlose Schleife ohne Überblendung.
# Das Spiel ändert PlaybackSpeed nach Tempo (0.8 Leerlauf ... 1.6 Vollgas).
# ---------------------------------------------------------------------------
def circular_noise(n, lo, hi, seed):
    r = np.random.default_rng(seed)
    spec = np.fft.rfft(r.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    x = np.fft.irfft(spec, n)
    return x / (np.max(np.abs(x)) + 1e-9)


def engine(f0, res=420, res_bw=1.6, rough=0.25, noise_amt=0.18, cutoff=1400, dur=4.0, seed=1):
    """f0 = Zündfrequenz (Hz, Vielfaches von 0.25). res = Karosserie-Resonanz, rough = Unruhe."""
    n = int(round(dur * SR))
    t = np.arange(n) / SR
    r = random.Random(seed)
    out = np.zeros(n)
    half = f0 / 2  # 4-Takt: halbe Ordnungen
    for k in range(1, 40):
        fk = half * k
        if fk > cutoff * 1.6:
            break
        reson = 1.0 / (1.0 + ((np.log2(fk / res)) / (res_bw / 2)) ** 2)
        base = (1.0 if k % 2 == 0 else rough) * reson / np.sqrt(k)
        # langsame, periodische Unruhe (Vielfache von 1/dur -> Schleife bleibt exakt)
        am = 1 + 0.15 * np.sin(2 * np.pi * (r.randint(1, 3) / dur) * t + r.random() * 6.28)
        ph = 0.3 * np.sin(2 * np.pi * (1 / dur) * t + r.random() * 6.28)
        out += base * am * np.sin(2 * np.pi * fk * t + ph + r.random() * 6.28)
    firing = 0.6 + 0.4 * np.sin(2 * np.pi * f0 * t) ** 2
    out += circular_noise(n, 150, cutoff, seed) * firing * noise_amt * np.max(np.abs(out))
    out = np.fft.irfft(np.fft.rfft(out) / np.sqrt(1 + (np.fft.rfftfreq(n, 1 / SR) / cutoff) ** 4), n)  # weicher, zirkulärer Tiefpass
    return norm(out, 0.6)


def engine_hatch():
    return engine(98.0, res=480, rough=0.35, noise_amt=0.15, cutoff=1500, seed=11)   # kleiner 3-Zylinder


def engine_sedan():
    return engine(82.5, res=380, rough=0.15, noise_amt=0.1, cutoff=1100, seed=12)    # ruhiger 4-Zylinder


def engine_van():
    return engine(73.5, res=300, rough=0.45, noise_amt=0.22, cutoff=1000, seed=13)   # Diesel, tiefer und rauer


def engine_suv():
    return engine(65.5, res=330, rough=0.25, noise_amt=0.14, cutoff=1000, seed=14)   # großer V6, satt


def loop_kart():
    return engine(131.0, res=650, rough=0.6, noise_amt=0.2, cutoff=2200, seed=15)    # Kart: kleiner Einzylinder, sportlich


# ---------------------------------------------------------------------------
# Musik (Drehorgel/Spieluhr, prozedural komponiert)
# ---------------------------------------------------------------------------
NOTE = {n: i for i, n in enumerate(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"])}


def midi(name, octave):
    return 12 * (octave + 1) + NOTE[name]


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


CHORDS = {
    "C": [0, 4, 7], "F": [5, 9, 12], "G": [7, 11, 14], "Am": [9, 12, 16], "Em": [4, 7, 11], "Dm": [2, 5, 9], "G7": [7, 11, 14, 17],
}


def organ(freq, dur, bright=1.0):
    n = int(round(dur * SR))
    t = np.arange(n) / SR
    vib = 1 + 0.004 * np.sin(2 * np.pi * 6 * t)
    out = np.zeros(n)
    for k, a in enumerate([1.0, 0.6 * bright, 0.35 * bright, 0.25 * bright, 0.12 * bright]):
        out += np.sin(2 * np.pi * freq * (k + 1) * t * vib) * a
    return out * env_adsr(n, 0.015, 0.05, 0.85, min(0.06, dur / 3))


def glock(freq, dur):
    return fm_bell(freq, max(dur, 0.6), ratio=3.5, index=1.2, decay=0.35)


def celesta(freq, dur):
    return fm_bell(freq, max(dur, 1.0), ratio=4.0, index=0.8, decay=0.6)


def tuba(freq, dur):
    n = int(round(dur * SR))
    x = lp(saw(freq, dur), 700) * env_adsr(n, 0.02, 0.08, 0.7, 0.05)
    return x


def kick():
    d = 0.25
    return chirp(120, 45, d) * env_ad(int(round(d * SR)), 0.001, 0.08)


def snare():
    d = 0.18
    return (bp(noise(d), 1500, 7000) * 0.7 + sine(190, d) * 0.3) * env_ad(int(round(d * SR)), 0.001, 0.05)


def compose(bars, beats_per_bar, bpm, progression, seed, lead, bass_fn, chord_fn=None, drums=True, swing=0.0, lead_oct=5, melody_density=0.75):
    beat = 60.0 / bpm
    total = bars * beats_per_bar * beat
    out = np.zeros(int((total + 2) * SR))
    r = random.Random(seed)
    scale = [0, 2, 4, 5, 7, 9, 11]
    prev = midi("E", lead_oct)
    # Motiv (2 Takte) wird mit Variationen wiederholt -> klingt nach Melodie statt Zufall
    motif = []
    for b in range(2):
        for s in range(beats_per_bar * 2):
            motif.append(r.random() < melody_density or s == 0)
    for bar in range(bars):
        chord = progression[bar % len(progression)]
        root = midi("C", 3) + CHORDS[chord][0]
        bar_t = bar * beats_per_bar * beat
        # Bass (Oom) + Begleitakkord (pah)
        for bt in range(beats_per_bar):
            at = bar_t + bt * beat
            if bt == 0 or (beats_per_bar == 4 and bt == 2):
                f = hz(root - 12 if bt == 0 else root - 12 + 7)
                mix(out, bass_fn(f, beat * 0.9), at, 0.55)
                if drums:
                    mix(out, kick(), at, 0.5)
            elif chord_fn:
                for iv in CHORDS[chord]:
                    mix(out, chord_fn(hz(midi("C", 4) + iv), beat * 0.6), at, 0.14)
                if drums and bt % 2 == 1:
                    mix(out, snare(), at, 0.25)
        # Melodie in Achteln
        steps = beats_per_bar * 2
        for s in range(steps):
            idx = (bar % 2) * steps + s
            if not motif[idx]:
                continue
            at = bar_t + s * beat / 2 + (swing * beat / 2 if s % 2 == 1 else 0)
            chord_tones = [midi("C", lead_oct) + iv for iv in CHORDS[chord]] + [midi("C", lead_oct) + iv + 12 for iv in CHORDS[chord]]
            if s % 2 == 0:
                target = min(chord_tones, key=lambda m: abs(m - prev) + r.random() * 3)
            else:
                cand = [midi("C", lead_oct) + o * 12 + sd for o in (0, 1) for sd in scale]
                target = min(cand, key=lambda m: abs(m - (prev + r.choice([-2, -1, 1, 2]))) + r.random())
            target = max(midi("G", lead_oct - 1), min(midi("E", lead_oct + 1), target))
            prev = target
            dur = beat / 2 * (2 if (s == steps - 2 and bar % 4 == 3) else 1)
            mix(out, lead(hz(target), dur * 0.95), at, 0.32)
    loop = out[: int(round(total * SR))].copy()
    tail = out[int(round(total * SR)):]
    loop[: len(tail)] += tail  # Ausklang in den Anfang falten -> nahtlos
    return norm(reverb(loop, 1.2, 0.22, 0.6), 0.8)


def music_box(freq, dur):
    """weiche Spieluhr: Glocke + leiser Sinus-Grundton, keine scharfen Obertöne"""
    return layer(celesta(freq, dur) * 0.7, sine(freq, max(dur, 0.4)) * env_ad(int(max(dur, 0.4) * SR), 0.01, 0.35) * 0.25)


def soft_bass(freq, dur):
    return lp(organ(freq, dur, 0.25), 500)


# Alle Melodien: C-Dur, Tempo-Familie 66 / 132 BPM, ohne Schlagzeug -> überlagern sich harmonisch
def music_park():
    prog = ["C", "Am", "F", "G", "C", "Am", "Dm", "G7", "F", "G", "Em", "Am", "F", "G7", "C", "C"]
    return compose(16, 4, 132, prog, 11, lambda f, d: layer(music_box(f, d) * 0.8, organ(f, d, 0.3) * 0.15), soft_bass,
                   lambda f, d: organ(f, d, 0.25) * 0.6, drums=False, swing=0.08, melody_density=0.6)


def music_carousel():
    prog = ["C", "C", "G7", "G7", "G7", "G7", "C", "C", "F", "F", "C", "C", "G7", "G7", "C", "C"]
    return compose(16, 3, 132, prog, 21, lambda f, d: layer(organ(f, d, 0.55) * 0.7, music_box(f * 2, d) * 0.25), soft_bass,
                   lambda f, d: organ(f, d, 0.3) * 0.6, drums=False)


def music_teacups():
    prog = ["F", "C", "G7", "C", "F", "C", "G7", "C"]
    return compose(16, 3, 132, prog, 31, music_box, lambda f, d: celesta(f, d) * 0.5, None, drums=False, lead_oct=6, melody_density=0.55)


def music_ferris():
    prog = ["C", "Em", "F", "G", "Am", "Em", "F", "G"]
    return compose(16, 4, 66, prog, 41, lambda f, d: layer(celesta(f, d) * 0.8, organ(f, d, 0.3) * 0.2), lambda f, d: organ(f, d * 1.8, 0.3),
                   lambda f, d: organ(f, d, 0.25), drums=False, lead_oct=5, melody_density=0.5)


# ---------------------------------------------------------------------------
# Ruhige Hintergrundmusik (eigene Komposition: weiches Klavier + Flächen, langsam, viel Raum)
# ---------------------------------------------------------------------------
def soft_piano(freq, dur):
    n = int(max(dur, 3.5) * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k, (a, dec) in enumerate([(1.0, 2.6), (0.45, 1.6), (0.22, 1.0), (0.10, 0.7), (0.05, 0.45)]):
        detune = 1 + (0.0007 * (k % 2))
        out += np.sin(2 * np.pi * freq * (k + 1) * detune * t) * a * np.exp(-t / dec)
    att = np.minimum(1.0, t / 0.012)
    return lp(out * att, 2600) * 0.6


def soft_pad(freqs, dur):
    n = int(round(dur * SR))
    t = np.arange(n) / SR
    out = np.zeros(n)
    for f in freqs:
        for det in (-0.6, 0.6):
            out += np.sin(2 * np.pi * (f + det) * t) * 0.5 + np.sin(2 * np.pi * (f * 2 + det) * t) * 0.08
    env = env_adsr(n, min(2.5, dur / 3), 0.5, 0.9, min(2.5, dur / 3))
    return lp(out * env, 1200) / max(1, len(freqs))


def music_calm():
    """~100 s, 66 BPM, Dur-Pentatonik, sparsame Melodie über weichen Akkorden (originale Komposition)."""
    r = random.Random(77)
    bpm = 66
    beat = 60.0 / bpm
    bar = 4 * beat
    # Akkorde als MIDI-Grundtöne + Intervalle (Cmaj7, Am7, Fmaj7, G6, Em7, Fmaj7, Dm7, Gsus)
    prog = [(48, [0, 4, 7, 11]), (45, [0, 3, 7, 10]), (41, [0, 4, 7, 11]), (43, [0, 4, 7, 9]),
            (40, [0, 3, 7, 10]), (41, [0, 4, 7, 11]), (38, [0, 3, 7, 10]), (43, [0, 5, 7, 10])]
    bars = 28
    total = bars * bar
    out = np.zeros(int((total + 6) * SR))
    penta = [0, 2, 4, 7, 9]
    prev = 72
    for b in range(bars):
        root, ivs = prog[b % len(prog)]
        at = b * bar
        # Fläche über den ganzen Takt
        mix(out, soft_pad([hz(root + 12 + iv) for iv in ivs[:3]], bar * 1.15), at, 0.22)
        # Bass sanft auf 1
        mix(out, soft_piano(hz(root), bar), at, 0.35)
        # gebrochener Akkord, leise
        if b % 2 == 0 or r.random() < 0.5:
            for i, iv in enumerate(ivs):
                mix(out, soft_piano(hz(root + 12 + iv), beat * 2), at + beat * (0.5 + i * 0.75), 0.16)
        # Melodie: wenige Töne, viel Pause (Abschnitte mit und ohne Melodie wechseln sich ab)
        section = (b // 4) % 3
        if section == 2:
            continue
        steps = [0, 1.5, 2, 3] if section == 0 else [0, 2, 2.5]
        for st in steps:
            if r.random() < 0.35:
                continue
            chord_pc = [(root + iv) % 12 for iv in ivs]
            cand = [60 + o * 12 + p for o in (1, 2) for p in penta]
            target = min(cand, key=lambda m: abs(m - prev) * 0.6 + (0 if m % 12 in chord_pc else 2.5) + r.random() * 2)
            target = max(67, min(86, target))
            prev = target
            mix(out, soft_piano(hz(target), beat * 2), at + st * beat, 0.30)
    loop = out[: int(round(total * SR))].copy()
    tail = out[int(round(total * SR)):]
    loop[: len(tail)] += tail  # Ausklang in den Anfang falten -> nahtlos
    return norm(reverb(loop, 2.5, 0.35, 1.4), 0.7)


# ---------------------------------------------------------------------------
# Mastering: gleiche Lautheit je Kategorie, weiche Spitzen, gemeinsamer "Park-Raum"
# ---------------------------------------------------------------------------
# Ziel-Lautheit (RMS der hörbaren Teile, dB unter Vollaussteuerung), Tiefpass (Hz), Raumhall ja/nein
def mastering_for(key):
    if key.startswith("ui_") or key == "rename":
        return -26, 9000, False
    if key in ("coin", "special_coin", "guest_happy"):
        return -25, 10000, False
    if key in ("level_up", "purchase", "unlock", "build_done", "coins_many"):
        return -21, 11000, False
    if key.startswith("scream_"):
        return -23, 5000, True
    if key.startswith("engine_") or key == "loop_kart":
        return -27, 3000, False  # dezent, ohne Schärfe
    if key in ("loop_crowd", "loop_birds"):
        return -31, 3500, False
    if key.startswith("loop_"):
        return -28, 5000, False
    if key == "music_calm":
        return -24, 9000, False
    if key.startswith("music_"):
        return -24, 8000, False
    return -22, 9000, True  # Bauen, Essen, Türen, Fahrgeschäft-Effekte


def loudness_db(x):
    a = np.abs(x)
    gate = a > (np.max(a) * 0.03 + 1e-9)
    if not np.any(gate):
        return -120.0
    return 20 * np.log10(np.sqrt(np.mean(x[gate] ** 2)) + 1e-12)


def master(key, x, looped):
    target, lp_hz, room = mastering_for(key)
    if looped:
        # zweimal hintereinander filtern und die zweite Hälfte nehmen -> Schleife bleibt nahtlos
        x = lp(np.concatenate([x, x]), lp_hz)[len(x):]
    else:
        x = lp(x, lp_hz)
    if room:
        x = reverb(x, 0.5, 0.1, 0.3)  # gleicher kleiner Raum für alle Welt-Geräusche -> klingt nach einem Ort
    x = x * 10 ** ((target + 5 - loudness_db(x)) / 20)  # +5 dB Grundpegel, Abstände zwischen den Kategorien bleiben
    # weicher Begrenzer statt hartem Clipping
    return np.tanh(x / 0.8) * 0.8


# ---------------------------------------------------------------------------
# Paket zusammenstellen
# ---------------------------------------------------------------------------
def build(only=None):
    sfx = [
        ("ui_click", lambda: load("click_001") * 0.8),
        ("ui_open", lambda: load("maximize_003")),
        ("ui_close", lambda: load("minimize_003")),
        ("ui_error", lambda: load("error_004")),
        ("ui_confirm", lambda: load("confirmation_002")),
        ("ui_toast", lambda: load("pluck_002") * 0.7),
        ("ui_select", lambda: load("select_002")),
        ("place", place),
        ("build_hammer", hammer_hits),
        ("build_done", build_done),
        ("demolish", demolish),
        ("coin", coin),
        ("coins_many", coins_many),
        ("cash_register", cash_register),
        ("special_coin", lambda: sparkle(True, 0.7)),
        ("level_up", fanfare),
        ("purchase", purchase),
        ("unlock", lambda: load("powerUp3")),
        ("eat_bite", crunch),
        ("eat_finish", eat_finish),
        ("drink_slurp", slurp),
        ("door_open", lambda: load("door_open_1")),
        ("door_close", lambda: load("door_close_2")),
        ("toilet_flush", flush),
        ("elevator_ding", ding_dong),
        ("ride_bell", ride_bell),
        ("ride_horn", air_horn),
        ("ride_brake", brake_hiss),
        ("ride_whoosh", whoosh),
        ("scream_coaster", lambda: crowd_scream(3.0, 7, 1)),
        ("scream_coaster2", lambda: crowd_scream(2.6, 6, 2)),
        ("scream_drop", lambda: crowd_scream(2.2, 8, 3)),
        ("drop_release", drop_release),
        ("bump", bump),
        ("splash", splash),
        ("guest_happy", guest_happy),
        ("rename", lambda: load("switch_002")),
    ]
    loops = [
        ("loop_carousel", lambda: loop_motor(6.0, 65.4, 261.6)),
        ("loop_teacups", lambda: loop_motor(6.0, 49, 392)),
        ("loop_ferris", loop_creak),
        ("loop_bumper", loop_bumper),
        ("loop_coaster_chain", loop_chain),
        ("loop_coaster_roll", loop_roll),
        ("loop_drop_lift", loop_lift),
        ("loop_lava", loop_lava),
        ("loop_construction", loop_construction),
        ("loop_water", loop_water),
        ("loop_fountain", loop_fountain),
        ("loop_birds", loop_birds),
        ("loop_crowd", lambda: babble(10.0)),
        ("loop_fryer", loop_fryer),
        ("engine_hatch", engine_hatch),
        ("engine_sedan", engine_sedan),
        ("engine_van", engine_van),
        ("engine_suv", engine_suv),
        ("loop_kart", loop_kart),
    ]
    music = [
        ("music_calm", music_calm),
        ("music_park", music_park),
        ("music_carousel", music_carousel),
        ("music_teacups", music_teacups),
        ("music_ferris", music_ferris),
    ]
    os.makedirs(os.path.join(OUT, "preview"), exist_ok=True)
    sheet_entries = []
    # Version 2 (harmonisches Klangkonzept): neue Paketnamen, damit bis zum Hochladen die alten Pakete weiterlaufen
    sheets = (("Sfx2", sfx, 0.3, False), ("Loops2", loops, 0.5, True), ("Music2", music, 0.5, True))
    if only:
        # nur ein Paket neu bauen, die Einträge der anderen bleiben wie sie sind
        sheet_entries = [e for e in read_lua() if e[1] != only]
        sheets = tuple(x for x in sheets if x[0] == only)
    for sheet_name, items, gap, looped in sheets:
        parts = []
        pos = 0.25
        parts.append(silence(0.25))
        for key, fn in items:
            x = master(key, np.asarray(fn(), dtype=np.float64), looped)
            if not looped:
                x = fade(x.copy(), 0.002, 0.02)
            x = np.clip(x, -0.99, 0.99)
            write_ogg(os.path.join(OUT, "preview", key + ".ogg"), x)
            length = len(x) / SR
            sheet_entries.append((key, sheet_name, round(pos, 4), round(length, 4), looped))
            parts.append(x)
            parts.append(silence(gap))
            pos += length + gap
            print("  %-20s %-6s %6.2fs" % (key, sheet_name, length))
        data = np.concatenate(parts)
        path = os.path.join(OUT, sheet_name + ".ogg")
        write_ogg(path, data)
        print("%s: %.1f s, %.1f MB" % (path, len(data) / SR, os.path.getsize(path) / 1e6))
    write_lua(sheet_entries)


def read_lua():
    import re
    entries = []
    if not os.path.exists(SHEET_LUA):
        return entries
    pat = re.compile(r'\t(\w+) = \{ sheet = "(\w+)", start = ([\d.]+), length = ([\d.]+), loop = (true|false) \},')
    with open(SHEET_LUA, encoding="utf-8") as f:
        for line in f:
            m = pat.match(line)
            if m:
                entries.append((m.group(1), m.group(2), float(m.group(3)), float(m.group(4)), m.group(5) == "true"))
    return entries


def write_lua(entries):
    lines = [
        "--[[",
        "\tAUTOMATISCH ERZEUGT von tools/sounds/build_soundpack.py - nicht von Hand ändern.",
        "\tWo jeder Sound in den Sound-Paketen (Sfx2, Loops2, Music2) liegt: Startzeit und Länge in Sekunden.",
        "\tFehlt eine Paket-ID noch, nimmt Audio.lua die alten Pakete aus SoundSheetV1.lua.",
        "\tDie Asset-IDs der Pakete stehen in AssetIds.lua, Lautstärken usw. in SoundConfig.lua.",
        "]]",
        "",
        "return {",
    ]
    for key, sheet, start, length, looped in entries:
        lines.append('\t%s = { sheet = "%s", start = %s, length = %s, loop = %s },' % (key, sheet, start, length, "true" if looped else "false"))
    lines.append("}")
    with open(SHEET_LUA, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("geschrieben:", SHEET_LUA)


if __name__ == "__main__":
    import sys
    # python build_soundpack.py            -> alle Pakete
    # python build_soundpack.py Ambient    -> nur die ruhige Hintergrundmusik
    build(sys.argv[1] if len(sys.argv) > 1 else None)
