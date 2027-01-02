#!/usr/bin/env python3
"""Process the owner's three voice takes of "เรียกข้างั้นเหรอ".

Source files: scripts/vendor/voice/take{1,2,3}.m4a
Outputs: Resources/Sounds/cutscene/voice_take{1,2,3}.wav

Each take is trimmed, gently denoised, given a light low-end lift and a short
room tail, then loudness-normalised so the line sits over the ranad solo.
The voice stays recognisable; this is not a character impression.
"""
from __future__ import annotations

import os
import subprocess
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "scripts", "vendor", "voice")
OUT = os.path.join(ROOT, "Resources", "Sounds", "cutscene")
SR = 48000
TARGET_LUFS = -16.0
PEAK_CEILING = 0.89  # about -1 dBFS


def decode_m4a(path: str) -> np.ndarray:
    raw = subprocess.check_output(
        ["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    )
    return np.frombuffer(raw, dtype="<f4").astype(np.float64)


def write_wav(path: str, samples: np.ndarray) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = np.clip(np.round(samples * 32767.0), -32767, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def trim_silence(x: np.ndarray, pad_ms: float = 40.0) -> np.ndarray:
    hop = int(0.01 * SR)
    env = np.array([np.sqrt(np.mean(x[i : i + hop] ** 2) + 1e-12) for i in range(0, max(1, len(x) - hop), hop)])
    thresh = max(np.percentile(env, 20) * 3.2, 0.008)
    voiced = np.where(env > thresh)[0]
    if len(voiced) == 0:
        return x
    pad = int(pad_ms / 10.0)
    start = max(0, voiced[0] - pad) * hop
    end = min(len(x), (voiced[-1] + pad + 2) * hop)
    y = x[start:end].copy()
    fade = int(0.012 * SR)
    if len(y) > fade * 2:
        y[:fade] *= np.linspace(0, 1, fade)
        y[-fade:] *= np.linspace(1, 0, fade)
    return y


def gentle_denoise(x: np.ndarray) -> np.ndarray:
    """Spectral gate using the quietest frames as the noise profile."""
    nfft = 1024
    hop = 256
    window = np.hanning(nfft)
    if len(x) < nfft:
        return x
    frames = []
    for i in range(0, len(x) - nfft, hop):
        frames.append(x[i : i + nfft] * window)
    spec = np.fft.rfft(np.stack(frames), axis=1)
    mag = np.abs(spec)
    energy = mag.mean(axis=1)
    noise = mag[energy <= np.percentile(energy, 18)].mean(axis=0) + 1e-8
    gain = np.clip(1.0 - 1.15 * (noise / (mag + 1e-8)), 0.18, 1.0)
    # Smooth the mask so consonants stay intact.
    kernel = np.array([0.15, 0.7, 0.15])
    gain = np.apply_along_axis(lambda row: np.convolve(row, kernel, mode="same"), 1, gain)
    cleaned = np.fft.irfft(spec * gain, n=nfft, axis=1)
    out = np.zeros(len(x))
    norm = np.zeros(len(x))
    for i, frame in enumerate(cleaned):
        start = i * hop
        out[start : start + nfft] += frame * window
        norm[start : start + nfft] += window ** 2
    nz = norm > 1e-6
    out[nz] /= norm[nz]
    return out


def fft_filter(x: np.ndarray, gain_fn) -> np.ndarray:
    n = len(x)
    nfft = 1 << int(np.ceil(np.log2(max(n * 2, 16))))
    X = np.fft.rfft(x, nfft)
    f = np.fft.rfftfreq(nfft, 1.0 / SR)
    return np.fft.irfft(X * gain_fn(f), nfft)[:n]


def epic_touch(x: np.ndarray) -> np.ndarray:
    # Light low-end body and a short, quiet room. Speech stays intelligible.
    y = fft_filter(x, lambda f: 1.0 + 0.28 * np.exp(-0.5 * (np.log2(np.maximum(f, 20) / 160.0) / 0.7) ** 2))
    y = fft_filter(y, lambda f: 1.0 / np.sqrt(1.0 + (70.0 / np.maximum(f, 1.0)) ** 4))
    ir_len = int(0.18 * SR)
    t = np.arange(ir_len) / SR
    rng = np.random.default_rng(32)
    ir = rng.standard_normal(ir_len) * np.exp(-t / 0.055)
    ir[: int(0.008 * SR)] = 0
    ir[0] = 0
    wet = np.convolve(y, ir, mode="full")[: len(y)]
    wet /= np.max(np.abs(wet)) + 1e-9
    wet *= np.max(np.abs(y)) + 1e-9
    return y * 0.88 + wet * 0.12


def lufs_approx(x: np.ndarray) -> float:
    # K-weighting approximation: high-pass then high shelf, then mean square.
    y = fft_filter(x, lambda f: (f ** 2) / (f ** 2 + 38.0 ** 2))
    y = fft_filter(y, lambda f: 1.0 + 0.6 * (f / (f + 1500.0)))
    ms = float(np.mean(y * y) + 1e-12)
    return -0.691 + 10.0 * np.log10(ms)


def normalize(x: np.ndarray) -> np.ndarray:
    current = lufs_approx(x)
    gain = 10.0 ** ((TARGET_LUFS - current) / 20.0)
    y = x * gain
    peak = float(np.max(np.abs(y)) or 1.0)
    if peak > PEAK_CEILING:
        y *= PEAK_CEILING / peak
    return y


def process_take(name: str) -> dict:
    src = os.path.join(SRC, name + ".m4a")
    samples = decode_m4a(src)
    trimmed = trim_silence(samples)
    cleaned = gentle_denoise(trimmed)
    coloured = epic_touch(cleaned)
    mastered = normalize(coloured)
    dest = os.path.join(OUT, "voice_" + name + ".wav")
    write_wav(dest, mastered)
    return {
        "take": name,
        "seconds": round(len(mastered) / SR, 3),
        "lufs": round(lufs_approx(mastered), 2),
        "peak_dbfs": round(20.0 * np.log10(float(np.max(np.abs(mastered))) + 1e-12), 2),
        "path": dest,
    }


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    for name in ("take1", "take2", "take3"):
        info = process_take(name)
        print(f"{info['take']}: {info['seconds']}s  LUFS {info['lufs']}  peak {info['peak_dbfs']} dBFS  -> {info['path']}")


if __name__ == "__main__":
    main()
