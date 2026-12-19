#!/usr/bin/env python3
"""Makes Sounds/pageturn_1.ogg, _2.ogg and _3.ogg: the pop quiz's page turn, a synthesised paper
rustle (band-passed noise bursts, 0.35 s, mono 44.1 kHz) at three loudness levels (peaks of -24,
-16 and -9 dBFS: Soft, Medium, Loud). The settings' "Pop-quiz sound" slider picks one, so the game's
own volume is never changed. The noise is seeded, so the files come out the same every time.

    python3 tools/make_pageturn.py        (needs: pip install numpy soundfile)
"""
import os
import numpy as np
import soundfile as sf

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "Sounds")
RATE = 44100
LENGTH = 0.35
LEVELS = {1: -24.0, 2: -16.0, 3: -9.0}


def band(noise, lo, hi):
    """Keeps the frequencies between lo and hi (Hz), with soft edges."""
    spec = np.fft.rfft(noise)
    f = np.fft.rfftfreq(len(noise), 1 / RATE)
    gain = np.clip((f - lo * 0.7) / (lo * 0.3), 0, 1) * np.clip((hi * 1.3 - f) / (hi * 0.3), 0, 1)
    return np.fft.irfft(spec * gain, len(noise))


def burst(t, start, length, attack=0.004):
    """An envelope: a quick rise at start, then a decay over length seconds."""
    x = t - start
    env = np.where(x < 0, 0.0, np.minimum(1.0, x / attack) * np.exp(-np.maximum(x, 0) / (length / 3)))
    return env


def rustle():
    rng = np.random.default_rng(1950)
    n = int(RATE * LENGTH)
    t = np.arange(n) / RATE
    hiss = band(rng.standard_normal(n), 1800, 9000)       # the paper's edge
    body = band(rng.standard_normal(n), 250, 1600)        # the sheet moving air
    # the page lifts (small crackles), sweeps over (the main swish), and lands (a soft flop)
    env_hiss = 0.35 * burst(t, 0.00, 0.06) + 0.25 * burst(t, 0.045, 0.05) + 1.0 * burst(t, 0.10, 0.16) + 0.4 * burst(t, 0.22, 0.08)
    env_body = 0.5 * burst(t, 0.09, 0.18, 0.02) + 0.8 * burst(t, 0.25, 0.07, 0.006)
    sound = hiss * env_hiss + body * env_body
    fade = np.minimum(1.0, (LENGTH - t) / 0.03)           # no click at the end
    return sound * fade


def main():
    os.makedirs(OUT, exist_ok=True)
    base = rustle()
    base = base / np.max(np.abs(base))
    for level, dbfs in LEVELS.items():
        path = os.path.join(OUT, "pageturn_%d.ogg" % level)
        sf.write(path, (base * 10 ** (dbfs / 20)).astype(np.float32), RATE, format="OGG", subtype="VORBIS")
        print(path)


if __name__ == "__main__":
    main()
