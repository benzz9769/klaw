#!/usr/bin/env python3
"""Raise Kumo Click loudness without hard clipping.

Mouse presses were peak-normalised near -3 dBFS but their RMS sat well below
the keyboard packs, so the short clicks sounded quiet. This applies makeup
gain and a lookahead peak limiter with a -1 dBFS ceiling.
"""
from __future__ import annotations

import os
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACK = os.path.join(ROOT, "Resources", "Sounds", "kumo_click")
CEILING = 0.89  # about -1 dBFS
TARGETS = {
    "mouse_press": 0.118,
    "mouse_wheel": 0.108,
}


def read_wav(path: str) -> tuple[np.ndarray, int]:
    with wave.open(path, "rb") as w:
        assert w.getsampwidth() == 2 and w.getnchannels() == 1
        sr = w.getframerate()
        raw = w.readframes(w.getnframes())
    samples = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
    return samples, sr


def write_wav(path: str, samples: np.ndarray, sr: int) -> None:
    data = np.clip(np.round(samples * 32767.0), -32767, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())


def limit(samples: np.ndarray, ceiling: float, lookahead: int = 48) -> np.ndarray:
    peak = np.abs(samples)
    # Sliding maximum over a short lookahead window.
    env = peak.copy()
    for shift in range(1, lookahead + 1):
        env[:-shift] = np.maximum(env[:-shift], peak[shift:])
        env[shift:] = np.maximum(env[shift:], peak[:-shift])
    gain = np.ones_like(samples)
    over = env > ceiling
    gain[over] = ceiling / env[over]
    # Smooth gain so the limiter does not crackle.
    kernel = np.hanning(31)
    kernel /= kernel.sum()
    smooth = np.convolve(gain, kernel, mode="same")
    smooth = np.minimum(smooth, gain)
    return samples * smooth


def process(path: str, target_rms: float) -> None:
    samples, sr = read_wav(path)
    rms = float(np.sqrt(np.mean(samples * samples))) or 1e-9
    gained = samples * (target_rms / rms)
    limited = limit(gained, CEILING)
    peak = float(np.max(np.abs(limited))) or 1.0
    if peak > CEILING:
        limited *= CEILING / peak
    write_wav(path, limited, sr)
    new_rms = float(np.sqrt(np.mean(limited * limited)))
    new_peak = float(np.max(np.abs(limited)))
    print(f"{os.path.basename(path):22} rms {rms:.4f}->{new_rms:.4f}  peak {float(np.max(np.abs(samples))):.3f}->{new_peak:.3f}")


def main() -> None:
    for name in sorted(os.listdir(PACK)):
        if not name.endswith(".wav"):
            continue
        key = "mouse_press" if name.startswith("mouse_press") else "mouse_wheel" if name.startswith("mouse_wheel") else None
        if key is None:
            continue
        process(os.path.join(PACK, name), TARGETS[key])


if __name__ == "__main__":
    main()
