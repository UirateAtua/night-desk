#!/usr/bin/env python3
"""Placeholder radio voices for The Rescue, from rescue/lines.json.

Needs espeak-ng and numpy. To use real recordings, replace the files in
audio/rescue/ with WAVs of the same names."""
import json, subprocess, tempfile, wave
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
VOICES = {"them": ["-v", "en-gb+f3", "-s", "135", "-p", "62"],
          "you": ["-v", "en-gb+m3", "-s", "150", "-p", "38"]}
rng = np.random.default_rng(7)

for name, line in json.loads((ROOT / "rescue/lines.json").read_text()).items():
    with tempfile.NamedTemporaryFile(suffix=".wav") as raw:
        subprocess.run(["espeak-ng", *VOICES[line["who"]], "-w", raw.name, line["text"]], check=True)
        with wave.open(raw.name) as w:
            rate = w.getframerate()
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768
    # A handheld radio: narrow band, a little overdriven, with hiss.
    spectrum = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / rate)
    spectrum[(f < 350) | (f > 2800)] = 0
    x = np.fft.irfft(spectrum, len(x))
    x = np.tanh(3 * x / max(1e-6, np.abs(x).max())) * 0.7 + rng.normal(0, 0.015, len(x))
    with wave.open(str(ROOT / f"audio/rescue/{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
