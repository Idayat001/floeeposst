"""Synthesises every Floe Post sound from scratch (no samples, no licences):
one WAV per SfxId in lib/audio/sfx.dart plus the 30 s seamless wind_bed.
Soft, wintry, wooden and papery; never harsh (DESIGN_LANGUAGE §8).

Run from the project folder:  python tool/make_sfx.py
Needs numpy and scipy. Writes assets/audio/<id>.wav (44.1 kHz, mono, 16 bit).
Deterministic: fixed seeds, so re-running gives the same files.
"""
import os
import wave

import numpy as np
from scipy.signal import butter, sosfilt

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio')
rng = np.random.default_rng(2026)


def t_(dur):
    return np.arange(int(RATE * dur)) / RATE


def noise(dur):
    return rng.uniform(-1, 1, int(RATE * dur))


def filt(x, kind, f, order=2):
    sos = butter(order, f, btype=kind, fs=RATE, output='sos')
    return sosfilt(sos, x)


def env(n_or_dur, attack, decay, hold=0.0):
    """Attack (s), then exponential decay with time constant `decay` (s)."""
    t = t_(n_or_dur)
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    d = np.exp(-np.clip(t - attack - hold, 0, None) / decay)
    return a * d


def bell(freq, dur, decay=0.25, partials=((1, 1.0), (2.01, 0.3), (3.03, 0.1)), attack=0.004):
    t = t_(dur)
    s = sum(a * np.sin(2 * np.pi * freq * m * t) * np.exp(-t / (decay / m ** 0.5)) for m, a in partials)
    return s * np.clip(t / attack, 0, 1)


def music_box(freq, dur):
    return bell(freq, dur, decay=0.45, partials=((1, 1.0), (2.0, 0.18), (5.4, 0.05)), attack=0.002)


def mix(dur, *parts):
    out = np.zeros(int(RATE * dur))
    for off, s in parts:
        k = int(off * RATE)
        n = min(len(s), len(out) - k)
        out[k:k + n] += s[:n]
    return out


def sweep(f0, f1, dur, curve=1.0):
    t = t_(dur)
    f = f0 + (f1 - f0) * (t / dur) ** curve
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def write(name, x, level=0.7, fade=True):
    x = np.asarray(x, dtype=np.float64)
    if fade:  # loops must not dip at the seam
        k = min(len(x) // 4, int(0.006 * RATE))
        x[:k] *= np.linspace(0, 1, k)
        x[-k:] *= np.linspace(1, 0, k)
    x = x / max(1e-9, np.max(np.abs(x))) * level
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())


# --- the sounds ---------------------------------------------------------
def slide():  # hushed ice hiss
    d = 0.42
    h = filt(filt(noise(d), 'highpass', 2500), 'lowpass', 7000)
    e = env(d, 0.05, 0.16, hold=0.08)
    return h * e * (1 + 0.15 * np.sin(2 * np.pi * 9 * t_(d)))


def bump():  # muffled wooden knock
    d = 0.22
    body = bell(170, d, 0.05, ((1, 1.0), (2.3, 0.45), (3.9, 0.15)), attack=0.002)
    click = filt(noise(d), 'lowpass', 1800) * env(d, 0.001, 0.012)
    return filt(body + 0.6 * click, 'lowpass', 2200)


def snow():  # soft crunch
    d = 0.26
    out = np.zeros(int(RATE * d))
    for k in range(9):
        g = filt(noise(0.03), 'bandpass', [900, 3500]) * env(0.03, 0.002, 0.008)
        i = int((0.015 + k * 0.024 + rng.uniform(0, 0.01)) * RATE)
        out[i:i + len(g)] += g[:len(out) - i] * rng.uniform(0.4, 1.0)
    return filt(out, 'lowpass', 4000) * env(d, 0.01, 0.12)


def crack():  # thin high tick-crackle
    d = 0.34
    out = np.zeros(int(RATE * d))
    for k in range(7):
        i = int((0.01 + k * 0.035 + rng.uniform(0, 0.015)) * RATE)
        tick = filt(noise(0.006), 'highpass', 3000) * env(0.006, 0.0005, 0.0015)
        ping = bell(rng.uniform(3200, 4200), 0.05, 0.012, ((1, 1.0),))
        g = tick + 0.35 * ping[:len(tick)] if k % 2 else tick
        out[i:i + len(g)] += g[:len(out) - i] * (1 - k * 0.09)
    return filt(out, 'lowpass', 9000)


def push():  # low scrape
    d = 0.4
    s = filt(noise(d), 'bandpass', [120, 600])
    grain = 1 + 0.5 * np.sin(2 * np.pi * 23 * t_(d) + 3 * np.sin(2 * np.pi * 5 * t_(d)))
    return s * grain * env(d, 0.04, 0.14, hold=0.12)


def sink():  # gentle plop
    d = 0.4
    t = t_(d)
    f = 260 + 520 * (1 - np.exp(-t / 0.05))
    bub = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t / 0.07)
    thud = bell(95, d, 0.06, ((1, 1.0),))
    return bub + 0.5 * thud + 0.15 * filt(noise(d), 'lowpass', 900) * env(d, 0.002, 0.05)


def rustle(dur):
    s = filt(noise(dur), 'bandpass', [2000, 7000])
    am = np.abs(filt(noise(dur), 'lowpass', 40)) * 4
    return s * np.clip(am, 0, 1)


def pickup():  # paper rustle + tiny bell
    return mix(0.45, (0, rustle(0.16) * env(0.16, 0.01, 0.06) * 0.8),
               (0.07, 0.55 * bell(2637, 0.38, 0.12)))


def deliver():  # warm two-note chime
    return mix(1.0, (0, bell(587, 0.8, 0.32)), (0.13, bell(880, 0.87, 0.36)))


def refuse():  # tiny dry click
    d = 0.05
    return filt(noise(d), 'bandpass', [700, 2200]) * env(d, 0.0008, 0.006)


def paw():  # soft padded press
    d = 0.16
    thump = bell(120, d, 0.035, ((1, 1.0), (1.9, 0.3)), attack=0.006)
    pad = filt(noise(d), 'lowpass', 700) * env(d, 0.004, 0.025)
    return thump + 0.5 * pad


def win():  # rising three-note music-box phrase
    return mix(1.6, (0, music_box(1047, 1.0)), (0.16, music_box(1319, 1.0)), (0.32, music_box(1568, 1.25)))


def unlock():  # a route opening: soft rising sweep
    d = 0.9
    s = sweep(330, 990, d, 0.7) * 0.6 + sweep(495, 1485, d, 0.7) * 0.25
    shimmer = filt(noise(d), 'bandpass', [3000, 6000]) * 0.08
    return (s + shimmer) * env(d, 0.25, 0.25, hold=0.25) + mix(d, (0.62, 0.3 * bell(1319, 0.28, 0.12)))


def menu():  # page tick
    d = 0.06
    return filt(noise(d), 'highpass', 1800) * env(d, 0.001, 0.008) + 0.25 * bell(2200, d, 0.01, ((1, 1.0),))


def buy():  # soft woof made from a filtered pulse
    d = 0.32
    t = t_(d)
    f = 230 * np.exp(-t / 0.4) + 110
    ph = np.cumsum(f) / RATE
    pulse = np.where((ph % 1.0) < 0.3, 1.0, -0.43)
    v = filt(filt(pulse, 'lowpass', 900), 'bandpass', [250, 1100])
    breath = filt(noise(d), 'bandpass', [500, 1600]) * 0.25
    e = np.clip(t / 0.02, 0, 1) * np.exp(-np.clip(t - 0.05, 0, None) / 0.07)
    return (v + breath) * e


def compass():  # glassy shimmer
    notes = [2093, 2637, 3136, 3520, 2794]
    return mix(1.1, *[(i * 0.06, 0.6 * bell(f, 0.85, 0.3, ((1, 1.0), (2.76, 0.12)))) for i, f in enumerate(notes)])


def pennant():  # cloth flap + small bell
    d = 0.32
    flap = filt(noise(d), 'bandpass', [300, 2500]) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 14 * t_(d)))) \
        * env(d, 0.01, 0.1)
    return mix(0.6, (0, filt(flap, 'lowpass', 2500)), (0.12, 0.45 * bell(2349, 0.45, 0.14)))


def select():  # light click with a short rising tone
    click = refuse() * 0.7
    tone = sweep(800, 1250, 0.09) * env(0.09, 0.004, 0.04)
    return mix(0.12, (0, click), (0.012, 0.5 * tone))


def wind_bed():
    """30 s seamless: soft wind whose gusts loop exactly (whole cycles per 30 s)
    and a distant pentatonic chime; the end wraps into the start."""
    L = 30.0
    n = int(RATE * L)
    t = np.arange(n) / RATE
    over = int(RATE * 2.0)
    raw = rng.uniform(-1, 1, n + over)
    w = filt(filt(raw, 'lowpass', 900, 2), 'highpass', 70)
    w2 = filt(filt(rng.uniform(-1, 1, n + over), 'bandpass', [400, 1800]), 'lowpass', 2000)
    # crossfade the extra tail over the head so the noise loops
    def loop(x):
        y = x[:n].copy()
        a = np.linspace(0, 1, over)
        y[:over] = x[:over] * a + x[n:n + over] * (1 - a)
        return y
    w, w2 = loop(w), loop(w2)
    gust = 0.55 + 0.25 * np.sin(2 * np.pi * 2 * t / L) + 0.15 * np.sin(2 * np.pi * 5 * t / L + 1.3) \
        + 0.08 * np.sin(2 * np.pi * 11 * t / L + 0.4)
    whistle = 0.35 + 0.35 * np.sin(2 * np.pi * 3 * t / L + 2.0) ** 2
    bed = w * gust + 0.35 * w2 * whistle
    bed /= np.max(np.abs(bed))
    # distant chimes (circular placement so tails wrap round)
    chime = np.zeros(n)
    notes = [(1.5, 784), (8.0, 659), (9.2, 988), (16.5, 587), (23.0, 880), (24.1, 784)]
    for at_s, f in notes:
        b = bell(f, 4.0, 1.2, ((1, 1.0), (2.0, 0.15), (3.0, 0.05)), attack=0.02)
        idx = (int(at_s * RATE) + np.arange(len(b))) % n
        np.add.at(chime, idx, b)
    chime = filt(chime, 'lowpass', 2500) * 0.12
    return bed * 0.8 + chime


SOUNDS = {
    'slide': (slide, 0.45), 'bump': (bump, 0.75), 'snow': (snow, 0.55), 'crack': (crack, 0.5),
    'push': (push, 0.6), 'sink': (sink, 0.6), 'pickup': (pickup, 0.6), 'deliver': (deliver, 0.65),
    'refuse': (refuse, 0.45), 'paw': (paw, 0.7), 'win': (win, 0.65), 'unlock': (unlock, 0.42),
    'menu': (menu, 0.4), 'buy': (buy, 0.65), 'compass': (compass, 0.5), 'pennant': (pennant, 0.55),
    'select': (select, 0.45),
}

if __name__ == '__main__':
    for name, (fn, level) in SOUNDS.items():
        write(name, fn(), level)
    write('wind_bed', wind_bed(), 0.5, fade=False)
    print('wrote', len(SOUNDS) + 1, 'files to assets/audio')
