#!/usr/bin/env python3
"""S9: every sound in The Rescue that is not a voice, synthesised. Needs numpy.
Seeded, so the files do not change between runs."""
import wave
from pathlib import Path
import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "audio/rescue"
rng = np.random.default_rng(11)

def time(s): return np.arange(int(s * RATE)) / RATE
def noise(s, low, high):
    n = int(s * RATE)
    f = np.fft.rfftfreq(n, 1 / RATE)
    spectrum = np.fft.rfft(rng.normal(0, 1, n))
    spectrum[(f < low) | (f > high)] = 0
    x = np.fft.irfft(spectrum, n)
    return x / np.abs(x).max()
def swell(s, cycles, floor=0.3):  # whole cycles, so loops have no seam
    return floor + (1 - floor) * (0.5 - 0.5 * np.cos(2 * np.pi * cycles * time(s) / s))
def ping(freq, decay, s=0.3): return np.sin(2 * np.pi * freq * time(s)) * np.exp(-time(s) * decay)
def burst(low, high, decay, s=0.3): return noise(s, low, high) * np.exp(-time(s) * decay)
def scatter(s, hits):
    x = np.zeros(int(s * RATE))
    for at, sound, gain in hits:
        i = int(at * RATE)
        x[i:i + len(sound)] += sound[:len(x) - i] * gain
    return x

def save(name, x, level=0.6):
    x = x / max(1e-9, np.abs(x).max()) * level
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())

# Outside. (wind, and two of the beds, come from assets/: prepare_sounds.sh)
save("snow_gear", scatter(4, [(rng.uniform(0, 3.9), burst(2500, 8000, 90, 0.05), rng.uniform(0.2, 1)) for _ in range(140)]), 0.35)
save("step_snow", burst(300, 3500, 14, 0.25) * (1 + noise(0.25, 30, 90)), 0.5)
# The areas, one bed each, made to be told apart with your eyes shut.
save("bed_entrance", noise(8, 80, 350) * swell(8, 2), 0.5)
save("bed_hollow", scatter(9, [(t, ping(520, 5, 1.6), g) for t, g in [(1.0, 1), (5.6, .5)]]) + noise(9, 100, 300) * swell(9, 2) * 0.1, 0.55)
save("bed_camp", scatter(5, [(t, burst(150, 900, 16), g) for t, g in [(0.3, 1), (0.55, .7), (2.1, .5), (2.3, .9), (2.5, .4), (4.0, .8)]]) + noise(5, 60, 200) * 0.05, 0.45)
save("bed_source", (np.sin(2 * np.pi * 55 * time(8)) + np.sin(2 * np.pi * 82.5 * time(8)) * 0.5 + np.sin(2 * np.pi * 55.25 * time(8))) * swell(8, 1, 0.5), 0.4)
# Things that happen.
save("drip", ping(1300, 35, 0.2) + burst(2000, 6000, 80, 0.2) * 0.3)
save("scrape", noise(1.4, 500, 2600) * swell(1.4, 1, 0) * (1 + 0.7 * noise(1.4, 8, 40)))
save("creak", np.sign(np.sin(2 * np.pi * np.cumsum(90 + 60 * time(0.5)) / RATE)) * swell(0.5, 1, 0) * (0.5 + noise(0.5, 20, 60)), 0.25)
save("step_ice", burst(800, 5000, 35, 0.2) + ping(190, 40, 0.2) * 0.6, 0.45)
save("clip", scatter(0.4, [(0, ping(2300, 45), 1), (0.11, ping(3100, 60), .8)]))
save("strike", burst(1500, 9000, 3, 1.2) + scatter(1.2, [(0, burst(200, 2000, 30), 1)]))
save("click", scatter(0.3, [(0, burst(900, 4000, 120, .05), 1), (0.08, burst(900, 4000, 120, .05), .6)]))
save("rumble", noise(3, 20, 160) * swell(3, 1, 0) + noise(3, 160, 700) * swell(3, 1, 0) * 0.2, 0.9)
save("thud", ping(75, 11, 0.6) + burst(60, 400, 14, 0.6) * 0.6, 0.8)
save("radio_hiss", noise(3, 900, 4000) + scatter(3, [(rng.uniform(0, 2.9), burst(300, 6000, 60, .06), 2.0) for _ in range(9)]), 0.3)
save("interference", noise(4, 1200, 2400) * swell(4, 7, 0) * np.sin(2 * np.pi * 700 * time(4)), 0.3)
save("mask_breath", noise(3.2, 250, 1100) * np.concatenate([np.sin(np.linspace(0, np.pi, int(1.2 * RATE))), np.zeros(int(0.3 * RATE)),
     np.sin(np.linspace(0, np.pi, int(1.4 * RATE))) * 0.7, np.zeros(int(3.2 * RATE) - int(1.2 * RATE) - int(0.3 * RATE) - int(1.4 * RATE))]), 0.5)
