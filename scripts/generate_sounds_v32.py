#!/usr/bin/env python3
"""Generate Klaw v3.2 sound packs.

Does not overwrite the v3 library. New packs only:
  gaming mice, instrument mice, premium keyboards, upright piano,
  nylon guitar, ranad ek, and the cutscene note map.

Sources:
  - CC0 ArahKarya/thock files already in scripts/vendor/arah
  - Optional CC0 one-shots in KLAW_SAMPLE_DIR (piano, guitar, kalimba, marimba, glock)
  - Original synthesis in this file

Outputs 48 kHz mono WAV, then ALAC in CAF for the new packs.
"""
from __future__ import annotations

import json
import os
import subprocess
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Resources", "Sounds")
VENDOR = os.path.join(ROOT, "scripts", "vendor", "arah")
SAMPLE_DIR = os.environ.get("KLAW_SAMPLE_DIR", "/tmp/klaw-src")
SR = 48000
TAU = 2 * np.pi
CEILING = 0.89


def rng(seed: int):
    return np.random.default_rng(seed)


def read_wav_any(path: str) -> np.ndarray:
    raw = subprocess.check_output(
        ["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    )
    return np.frombuffer(raw, dtype="<f4").astype(np.float64)


def write_wav(path: str, samples: np.ndarray) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = np.clip(np.round(np.asarray(samples) * 32767.0), -32767, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def fade(x, inn=0.0006, out=0.012):
    x = np.array(x, dtype=np.float64, copy=True)
    ni = min(len(x) // 2, max(1, int(inn * SR)))
    no = min(len(x) // 2, max(1, int(out * SR)))
    x[:ni] *= np.linspace(0, 1, ni)
    x[-no:] *= np.linspace(1, 0, no) ** 1.4
    return x


def trim(x, floor=0.0018, keep=0.02):
    idx = np.where(np.abs(x) > max(np.max(np.abs(x)) * floor, 1e-4))[0]
    if len(idx) == 0:
        return x
    return x[: max(idx[-1] + 1, int(keep * SR))]


def peak_norm(x, peak):
    m = np.max(np.abs(x)) or 1.0
    return x * (peak / m)


def rms(x):
    return float(np.sqrt(np.mean(np.square(x))) or 1e-9)


def limit(samples, ceiling=CEILING, lookahead=48):
    peak = np.abs(samples)
    env = peak.copy()
    for shift in range(1, lookahead + 1):
        env[:-shift] = np.maximum(env[:-shift], peak[shift:])
        env[shift:] = np.maximum(env[shift:], peak[:-shift])
    gain = np.ones_like(samples)
    over = env > ceiling
    gain[over] = ceiling / env[over]
    kernel = np.hanning(31)
    kernel /= kernel.sum()
    smooth = np.minimum(np.convolve(gain, kernel, mode="same"), gain)
    return samples * smooth


def master(x, target_rms, peak=0.86):
    x = fade(trim(np.asarray(x, dtype=np.float64)))
    x = x - np.mean(x)
    gained = x * (target_rms / rms(x))
    limited = limit(gained)
    return peak_norm(limited, min(peak, CEILING)) if np.max(np.abs(limited)) > peak else limited


def save(pack, name, samples, target_rms, peak=0.86):
    write_wav(os.path.join(OUT, pack, name + ".wav"), master(samples, target_rms, peak))


def fft_filter(x, gain_fn):
    n = len(x)
    nfft = 1 << int(np.ceil(np.log2(max(n * 2, 16))))
    X = np.fft.rfft(x, nfft)
    f = np.fft.rfftfreq(nfft, 1.0 / SR)
    return np.fft.irfft(X * gain_fn(f), nfft)[:n]


def lowpass(x, fc, order=2):
    return fft_filter(x, lambda f: 1.0 / np.sqrt(1.0 + (f / max(fc, 1.0)) ** (2 * order)))


def highpass(x, fc, order=2):
    return fft_filter(x, lambda f: 1.0 / np.sqrt(1.0 + (max(fc, 1.0) / np.maximum(f, 1e-6)) ** (2 * order)))


def bandpass(x, lo, hi):
    return highpass(lowpass(x, hi), lo)


def resample_pitch(x, semitones):
    ratio = 2.0 ** (semitones / 12.0)
    m = max(16, int(round(len(x) / ratio)))
    idx = np.linspace(0, len(x) - 1, m)
    return np.interp(idx, np.arange(len(x)), x)


def fit(x, n):
    x = np.asarray(x, dtype=np.float64)
    return x[:n] if len(x) >= n else np.pad(x, (0, n - len(x)))


def noise(n, gen):
    return gen.standard_normal(n)


def env_exp(n, decay):
    t = np.arange(n) / SR
    return np.exp(-t / max(decay, 1e-4))


def click_from(src, gen, semis=0.0, lo=180, hi=9000, body=0.0, body_f=180):
    s = resample_pitch(src, semis)
    s = bandpass(s, lo, hi)
    n = max(len(s), int(0.07 * SR))
    s = fit(s, n)
    if body:
        t = np.arange(n) / SR
        s = s + body * np.sin(TAU * body_f * t) * np.exp(-t / 0.028)
    s = s + 0.04 * bandpass(noise(n, gen), 2000, 8000) * env_exp(n, 0.004)
    return s


RAW = {}
for pack in ["clicky", "tactile", "heavy", "silent", "thock"]:
    RAW[pack] = {}
    for name in ["mouse_press", "mouse_release", "key_press", "key_release", "space_press", "space_release", "enter_press", "enter_release", "backspace_press", "modifier_press"]:
        fp = os.path.join(VENDOR, f"{pack}__{name}.wav")
        if os.path.exists(fp):
            RAW[pack][name] = read_wav_any(fp)


def raw(pack, name):
    table = RAW[pack]
    if name in table:
        return table[name]
    return table["key_press" if name.endswith("press") else "key_release"]


def load_optional(path):
    return read_wav_any(path) if os.path.exists(path) else None


def nearest_sample(folder, wanted_names):
    found = []
    if not os.path.isdir(folder):
        return found
    files = {fn: os.path.join(folder, fn) for fn in os.listdir(folder)}
    for name in wanted_names:
        if name in files:
            found.append(read_wav_any(files[name]))
    if not found:
        for fn, path in sorted(files.items()):
            if fn.lower().endswith((".wav", ".flac", ".aif", ".aiff")):
                found.append(read_wav_any(path))
    return found


# --------------------------------------------------------------------------- mice
MOUSE_RMS = {"press": 0.118, "release": 0.07, "wheel": 0.078}


def gaming_mouse(pack, press_src, release_src, colour):
    gen = rng(abs(hash(pack)) % 100000)
    for side, shift, body_f in (("left", 0.0, 190), ("right", -1.4, 150)):
        for i in range(1, 5):
            src = press_src
            s = click_from(src, rng(1000 + i * 9 + len(side)), semis=shift + (i - 2.5) * 0.18, body=colour["body"], body_f=body_f)
            s = colour["press"](s, side, i)
            save(pack, f"mouse_{side}_press_{i}", s, MOUSE_RMS["press"])
        for i in range(1, 3):
            s = click_from(release_src, rng(2000 + i), semis=shift + 0.4, lo=300, hi=8000, body=colour["body"] * 0.4, body_f=body_f)
            s = colour["release"](s, side, i)
            save(pack, f"mouse_{side}_release_{i}", s, MOUSE_RMS["release"], peak=0.62)
    for direction, sign in (("up", 1), ("down", -1)):
        count = 3
        for i in range(1, count + 1):
            n = int(0.045 * SR)
            t = np.arange(n) / SR
            tick = bandpass(noise(n, rng(3000 + i + sign)), 1800, 7000) * np.exp(-t / 0.008)
            tick += 0.25 * np.sin(TAU * (1400 + sign * 180 + i * 40) * t) * np.exp(-t / 0.012)
            tick = colour["wheel"](tick, direction, i)
            save(pack, f"mouse_wheel_{direction}_{i}", tick, MOUSE_RMS["wheel"], peak=0.7)


def instrument_mouse(pack, notes_left, notes_right, wheel_maker):
    for i, note in enumerate(notes_left, 1):
        save(pack, f"mouse_left_press_{i}", note, 0.11)
        save(pack, f"mouse_left_release_{i}", note[: int(0.05 * SR)] * 0.45, 0.06, peak=0.5)
    for i, note in enumerate(notes_right, 1):
        save(pack, f"mouse_right_press_{i}", note, 0.105)
        save(pack, f"mouse_right_release_{i}", note[: int(0.05 * SR)] * 0.4, 0.055, peak=0.48)
    for direction in ("up", "down"):
        for i in range(1, 3):
            save(pack, f"mouse_wheel_{direction}_{i}", wheel_maker(direction, i), 0.07, peak=0.62)


def synth_mallet(freq, dur, gen, hardness=0.6, decay=0.22):
    n = int(dur * SR)
    t = np.arange(n) / SR
    partials = [1.0, 2.76, 5.40, 8.93]
    amps = [1.0, 0.42 * hardness, 0.18 * hardness, 0.08]
    y = np.zeros(n)
    for p, a in zip(partials, amps):
        y += a * np.sin(TAU * freq * p * t + gen.uniform(0, 0.4)) * np.exp(-t / (decay / (0.55 + 0.2 * p)))
    y += 0.08 * bandpass(noise(n, gen), 1500, 6000) * np.exp(-t / 0.008)
    return y


def synth_kalimba(freq, gen):
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    y = np.sin(TAU * freq * t) * np.exp(-t / 0.28)
    y += 0.35 * np.sin(TAU * freq * 2.01 * t) * np.exp(-t / 0.12)
    y += 0.12 * np.sin(TAU * freq * 3.9 * t) * np.exp(-t / 0.05)
    y += 0.05 * bandpass(noise(n, gen), 2000, 7000) * np.exp(-t / 0.006)
    return y


def synth_bell(freq, gen):
    n = int(0.55 * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for p, a, d in ((1, 1, 0.4), (2.32, 0.45, 0.22), (3.86, 0.22, 0.12), (5.1, 0.1, 0.08)):
        y += a * np.sin(TAU * freq * p * t) * np.exp(-t / d)
    y += 0.04 * highpass(noise(n, gen), 4000) * np.exp(-t / 0.01)
    return y


def pitch_to(sample, src_hz, dst_hz):
    return resample_pitch(sample, 12.0 * np.log2(dst_hz / src_hz))


def build_mice():
    thock_p, thock_r = raw("thock", "mouse_press"), raw("thock", "mouse_release")
    click_p, click_r = raw("clicky", "mouse_press"), raw("clicky", "mouse_release")
    silent_p, silent_r = raw("silent", "mouse_press"), raw("silent", "mouse_release")
    heavy_p, heavy_r = raw("heavy", "mouse_press"), raw("heavy", "mouse_release")

    def optical_press(s, side, i):
        s = highpass(s, 700)
        s = lowpass(s, 11000)
        return s * (1.05 if side == "left" else 0.92)

    gaming_mouse("optical_snap", click_p, click_r, {
        "body": 0.08, "press": optical_press,
        "release": lambda s, side, i: highpass(s, 900) * 0.8,
        "wheel": lambda s, d, i: highpass(s, 2200) * 0.7,
    })

    def mech_press(s, side, i):
        n = len(s)
        t = np.arange(n) / SR
        second = np.zeros(n)
        delay = int(0.012 * SR)
        burst = bandpass(noise(n, rng(40 + i)), 1200, 5000) * np.exp(-t / 0.006)
        if delay < n:
            second[delay:] = burst[: n - delay] * 0.35
        return lowpass(s + second, 9000) * (1.0 if side == "left" else 0.9)

    gaming_mouse("mechanical_crisp", thock_p, thock_r, {
        "body": 0.12, "press": mech_press,
        "release": lambda s, side, i: s * 0.9,
        "wheel": lambda s, d, i: lowpass(s, 5000),
    })

    def alloy_press(s, side, i):
        n = max(len(s), int(0.11 * SR))
        s = fit(s, n)
        t = np.arange(n) / SR
        metal = np.sin(TAU * (620 if side == "left" else 510) * t) * np.exp(-t / 0.05) * 0.22
        metal += np.sin(TAU * 1480 * t) * np.exp(-t / 0.03) * 0.08
        return lowpass(s, 6500) * 1.05 + metal

    gaming_mouse("heavy_alloy", heavy_p, heavy_r, {
        "body": 0.28, "press": alloy_press,
        "release": lambda s, side, i: lowpass(s, 4000) * 0.85,
        "wheel": lambda s, d, i: lowpass(s, 2800) * 1.1,
    })

    def stealth_press(s, side, i):
        return lowpass(s, 3200) * (0.72 if side == "left" else 0.64)

    gaming_mouse("night_stealth", silent_p, silent_r, {
        "body": 0.16, "press": stealth_press,
        "release": lambda s, side, i: lowpass(s, 2400) * 0.55,
        "wheel": lambda s, d, i: lowpass(bandpass(s, 400, 1800), 1600) * 0.45,
    })

    def arcade_press(s, side, i):
        n = int(0.08 * SR)
        t = np.arange(n) / SR
        f = 980 if side == "left" else 620
        y = np.sign(np.sin(TAU * f * t)) * np.exp(-t / 0.03) * 0.55
        y += 0.25 * np.sin(TAU * f * 2 * t) * np.exp(-t / 0.02)
        y += 0.15 * fit(highpass(s, 800), n)
        return y

    def arcade_wheel(s, direction, i):
        n = int(0.05 * SR)
        t = np.arange(n) / SR
        f = 700 + i * 90 + (80 if direction == "up" else -60)
        return np.sign(np.sin(TAU * f * t)) * np.exp(-t / 0.018) * 0.4

    gaming_mouse("arcade_pulse", click_p, click_r, {
        "body": 0.0, "press": arcade_press,
        "release": lambda s, side, i: arcade_press(s, side, i) * 0.45,
        "wheel": arcade_wheel,
    })

    kalimba_files = nearest_sample(os.path.join(SAMPLE_DIR, "kalimba"), [
        "Mbira6_Normal_MainSpirit_A4_k1_vl3_rr2.wav",
        "Mbira6_Normal_MainSpirit_B4_k15_vl3_rr2.wav",
        "Mbira6_Normal_MainSpirit_C#4_k2_vl3_rr2.wav",
        "Mbira6_Normal_MainSpirit_B3_k3_vl3_rr2.wav",
        "Mbira6_Normal_MainSpirit_G#3_k4_vl3_rr2.wav",
        "Mbira6_Normal_MainSpirit_F#3_k5_vl3_rr2.wav",
    ])
    if len(kalimba_files) >= 6:
        left = [kalimba_files[i][: int(0.38 * SR)] for i in range(3)]
        right = [kalimba_files[i + 3][: int(0.42 * SR)] for i in range(3)]
    else:
        left = [synth_kalimba(f, rng(10 + i)) for i, f in enumerate((880, 988, 1046))]
        right = [synth_kalimba(f, rng(20 + i)) for i, f in enumerate((587, 659, 698))]

    def kalimba_wheel(direction, i):
        base = left[i % len(left)]
        return base[: int(0.09 * SR)] * (0.7 if direction == "up" else 0.6)

    instrument_mouse("kalimba_tap", left, right, kalimba_wheel)

    marimba_files = nearest_sample(os.path.join(SAMPLE_DIR, "marimba"), [
        "Marimba_hit_Outrigger_C4_loud_01.wav",
        "Marimba_hit_Outrigger_G4_loud_01.wav",
        "Marimba_hit_Outrigger_B4_loud_01.wav",
        "Marimba_hit_Outrigger_F3_loud_01.wav",
        "Marimba_hit_Outrigger_C4_loud_01.wav",
        "Marimba_hit_Outrigger_F3_loud_01.wav",
    ])
    if len(marimba_files) >= 4:
        left = [marimba_files[i][: int(0.4 * SR)] for i in range(3)]
        right = [pitch_to(marimba_files[3], 174.6, f)[: int(0.42 * SR)] for f in (174.6, 196.0, 220.0)]
    else:
        left = [synth_mallet(f, 0.38, rng(30 + i), 0.7, 0.2) for i, f in enumerate((523, 659, 784))]
        right = [synth_mallet(f, 0.42, rng(40 + i), 0.55, 0.26) for i, f in enumerate((262, 294, 330))]

    def marimba_wheel(direction, i):
        return synth_mallet(392 + i * 40 + (30 if direction == "up" else -20), 0.12, rng(50 + i), 0.8, 0.06)

    instrument_mouse("marimba_pop", left, right, marimba_wheel)

    glock_files = nearest_sample(os.path.join(SAMPLE_DIR, "glock"), [
        "glock_medium_C5.wav", "glock_medium_G5.wav", "glock_medium_C6.wav",
        "glock_medium_G4.wav", "glock_medium_C5.wav", "glock_medium_G4.wav",
    ])
    if len(glock_files) >= 4:
        left = [glock_files[i][: int(0.45 * SR)] for i in range(3)]
        right = [pitch_to(glock_files[3], 392.0, f)[: int(0.5 * SR)] for f in (392.0, 440.0, 494.0)]
    else:
        left = [synth_bell(f, rng(60 + i)) for i, f in enumerate((1046, 1318, 1568))]
        right = [synth_bell(f, rng(70 + i)) for i, f in enumerate((784, 880, 988))]

    def glock_wheel(direction, i):
        return synth_bell(1760 + i * 120, rng(80 + i))[: int(0.12 * SR)]

    instrument_mouse("glass_harp_bells", left, right, glock_wheel)


# --------------------------------------------------------------------------- keyboards
KEY_KINDS = ["letter", "space", "enter", "backspace", "modifier", "punct"]


def keyboard_pack(pack, press_fn, release_fn):
    for kind in KEY_KINDS:
        variants = 6 if kind == "letter" else 1
        rel_variants = 4 if kind == "letter" else 1
        for i in range(1, variants + 1):
            name = f"{kind}_press_{i}" if kind == "letter" else f"{kind}_press"
            save(pack, name, press_fn(kind, i), 0.09 if kind != "space" else 0.1)
        for i in range(1, rel_variants + 1):
            name = f"{kind}_release_{i}" if kind == "letter" else f"{kind}_release"
            save(pack, name, release_fn(kind, i), 0.05, peak=0.55)


def shaped_key(src_pack, kind, i, semis, lo, hi, body_f, body, click=0.0):
    base = {"letter": "key_press", "space": "space_press", "enter": "enter_press", "backspace": "backspace_press", "modifier": "modifier_press", "punct": "key_press"}[kind]
    s = resample_pitch(raw(src_pack, base), semis + (i - 3.5) * 0.16)
    s = bandpass(s, lo, hi)
    n = max(len(s), int({"letter": 0.11, "space": 0.15, "enter": 0.15, "backspace": 0.1, "modifier": 0.09, "punct": 0.08}[kind] * SR))
    s = fit(s, n)
    t = np.arange(n) / SR
    s = s + body * np.sin(TAU * body_f * t) * np.exp(-t / 0.04)
    if click:
        s = s + click * bandpass(noise(n, rng(90 + i)), 2500, 9000) * np.exp(-t / 0.004)
    return s


def shaped_release(src_pack, kind, i, semis, hi):
    base = "key_release" if kind != "space" else "space_release"
    if kind == "enter":
        base = "enter_release"
    s = resample_pitch(raw(src_pack, base), semis)
    return lowpass(s, hi)


def build_keyboards():
    keyboard_pack(
        "walnut_tactile",
        lambda kind, i: shaped_key("tactile", kind, i, -1.2, 80, 5200, 140, 0.28),
        lambda kind, i: shaped_release("thock", kind, i, -0.6, 3800),
    )
    keyboard_pack(
        "ivory_marbly",
        lambda kind, i: lowpass(shaped_key("heavy", kind, i, 1.6, 120, 7000, 210, 0.12, 0.05), 6400),
        lambda kind, i: shaped_release("heavy", kind, i, 1.2, 4200),
    )
    keyboard_pack(
        "aluminium_clack",
        lambda kind, i: shaped_key("clicky", kind, i, 3.4, 400, 12000, 880, 0.08, 0.16),
        lambda kind, i: highpass(shaped_release("clicky", kind, i, 2.8, 9000), 500),
    )
    keyboard_pack(
        "gasket_velvet",
        lambda kind, i: lowpass(shaped_key("silent", kind, i, -2.0, 60, 3400, 110, 0.34), 3000),
        lambda kind, i: lowpass(shaped_release("silent", kind, i, -1.4, 2600), 2400),
    )

    def hall_press(kind, i):
        s = shaped_key("tactile", kind, i, 2.2, 200, 8000, 260, 0.06, 0.03)
        n = len(s)
        t = np.arange(n) / SR
        s = s + 0.03 * np.sin(TAU * 2400 * t) * np.exp(-t / 0.01)
        return highpass(s, 140)

    keyboard_pack("hall_effect", hall_press, lambda kind, i: highpass(shaped_release("silent", kind, i, 1.8, 6000), 300))


# --------------------------------------------------------------------------- pitched instruments
NOTE_HZ = [261.63, 293.66, 329.63, 349.23, 392.00, 440.00, 493.88, 523.25, 587.33, 659.25, 698.46, 783.99]


def piano_note(freq, dur=1.15):
    folder = os.path.join(SAMPLE_DIR, "piano")
    # VSCO upright mapping: file index N -> MIDI 21 + 2*N. We downloaded even files 012..026.
    candidates = []
    if os.path.isdir(folder):
        for fn in sorted(os.listdir(folder)):
            if fn.endswith(".wav"):
                candidates.append(os.path.join(folder, fn))
    if candidates:
        # Use middle file as C4-ish (file 020 ~= MIDI 61) and pitch.
        src = read_wav_any(candidates[min(4, len(candidates) - 1)])
        src_hz = 277.18  # C#4, close to the downloaded mid sample
        y = pitch_to(src, src_hz, freq)
        return y[: int(dur * SR)]
    # Fallback additive piano
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for h, a in ((1, 1), (2, 0.45), (3, 0.22), (4, 0.12), (5, 0.06)):
        y += a * np.sin(TAU * freq * h * t) * np.exp(-t / (0.7 / h))
    y += 0.04 * bandpass(noise(n, rng(int(freq))), 800, 4000) * np.exp(-t / 0.01)
    return y


def guitar_note(freq, dur=0.9):
    folder = os.path.join(SAMPLE_DIR, "guitar")
    names = [("C3", 130.81), ("D3", 146.83), ("E3", 164.81), ("F3", 174.61), ("G3", 196.00), ("A3", 220.00), ("B3", 246.94),
             ("C4", 261.63), ("D4", 293.66), ("E4", 329.63), ("F4", 349.23), ("G4", 392.00), ("A4", 440.00), ("B4", 493.88),
             ("C5", 523.25), ("D5", 587.33), ("E5", 659.25)]
    best = None
    if os.path.isdir(folder):
        best_dist = 1e9
        for name, hz in names:
            path = os.path.join(folder, name + ".flac")
            if os.path.exists(path) and abs(hz - freq) < best_dist:
                best = (path, hz)
                best_dist = abs(hz - freq)
    if best:
        y = pitch_to(read_wav_any(best[0]), best[1], freq)
        return y[: int(dur * SR)]
    # Karplus-Strong fallback
    n = int(dur * SR)
    period = max(2, int(SR / freq))
    buf = rng(int(freq * 10)).uniform(-1, 1, period)
    y = np.zeros(n)
    for i in range(n):
        y[i] = buf[i % period]
        buf[i % period] = 0.996 * 0.5 * (buf[i % period] + buf[(i + 1) % period])
    return y


def chord(maker, freqs, dur):
    parts = [np.asarray(maker(f, dur), dtype=np.float64) for f in freqs]
    n = int(dur * SR) + int(0.02 * SR)
    y = np.zeros(n)
    for i, p in enumerate(parts):
        delay = int(0.012 * i * SR)
        take = min(len(p), n - delay)
        if take > 0:
            y[delay : delay + take] += p[:take] * (0.72 if i else 1.0)
    return y


def build_piano_guitar():
    for i, hz in enumerate(NOTE_HZ, 1):
        save("upright_piano", f"letter_press_{i}", piano_note(hz, 1.15), 0.08, peak=0.8)
        save("upright_piano", f"letter_release_{i}", piano_note(hz, 0.18) * 0.25, 0.03, peak=0.4)
        save("nylon_guitar", f"letter_press_{i}", guitar_note(hz, 0.9), 0.08, peak=0.8)
        save("nylon_guitar", f"letter_release_{i}", guitar_note(hz, 0.12) * 0.2, 0.025, peak=0.35)
    save("upright_piano", "space_press", chord(piano_note, (130.81, 164.81, 196.00), 1.2), 0.09)
    save("upright_piano", "enter_press", chord(piano_note, (261.63, 329.63, 392.00, 523.25), 1.25), 0.09)
    save("upright_piano", "backspace_press", piano_note(196.00, 0.7), 0.07)
    save("upright_piano", "modifier_press", piano_note(329.63, 0.45), 0.06)
    save("upright_piano", "punct_press", piano_note(587.33, 0.4), 0.06)
    for kind in ("space", "enter", "backspace", "modifier", "punct"):
        save("upright_piano", f"{kind}_release", piano_note(261.63, 0.12) * 0.2, 0.025, peak=0.35)
    save("nylon_guitar", "space_press", chord(guitar_note, (196.00, 246.94, 293.66, 392.00), 0.95), 0.09)
    save("nylon_guitar", "enter_press", chord(guitar_note, (164.81, 207.65, 246.94, 329.63), 1.05), 0.09)
    save("nylon_guitar", "backspace_press", guitar_note(146.83, 0.55), 0.07)
    save("nylon_guitar", "modifier_press", guitar_note(220.00, 0.4), 0.06)
    save("nylon_guitar", "punct_press", guitar_note(392.00, 0.35), 0.06)
    for kind in ("space", "enter", "backspace", "modifier", "punct"):
        save("nylon_guitar", f"{kind}_release", guitar_note(196.00, 0.1) * 0.18, 0.02, peak=0.32)


# --------------------------------------------------------------------------- ranad
# Approximate 7-tone equal temperament, 171.43 cents per step. Tonic near G3.
RANAD_TONIC = 196.00
RANAD_STEPS = 14


def ranad_freq(index):
    return RANAD_TONIC * (2.0 ** (index / 7.0))


def ranad_hit(freq, hard=False):
    n = int((0.42 if hard else 0.36) * SR)
    t = np.arange(n) / SR
    # Wooden bar modes, slightly inharmonic.
    modes = [(1.00, 1.00, 0.22), (2.76, 0.38, 0.09), (5.40, 0.16, 0.045), (8.93, 0.07, 0.025)]
    y = np.zeros(n)
    strike = 1.0 if hard else 0.62
    for ratio, amp, decay in modes:
        y += amp * strike * np.sin(TAU * freq * ratio * t) * np.exp(-t / decay)
    gen = rng(int(freq * 10) + (3 if hard else 1))
    y += (0.12 if hard else 0.06) * bandpass(noise(n, gen), 1800, 7000) * np.exp(-t / 0.006)
    return y


def build_ranad():
    for i in range(RANAD_STEPS):
        hz = ranad_freq(i)
        save("ranad_ek", f"note_{i+1:02d}_soft", ranad_hit(hz, False), 0.085, peak=0.78)
        save("ranad_ek", f"note_{i+1:02d}_hard", ranad_hit(hz, True), 0.11, peak=0.86)
    # Keyboard aliases: 12 letter notes map onto the middle of the 14-bar range.
    for i in range(12):
        save("ranad_ek", f"letter_press_{i+1}", ranad_hit(ranad_freq(i + 1), False), 0.085, peak=0.78)
        save("ranad_ek", f"letter_release_{i+1}", ranad_hit(ranad_freq(i + 1), False)[: int(0.08 * SR)] * 0.2, 0.02, peak=0.3)
    save("ranad_ek", "space_press", ranad_hit(ranad_freq(0), True) + fit(ranad_hit(ranad_freq(7), True), int(0.42 * SR)) * 0.7, 0.1)
    save("ranad_ek", "enter_press", ranad_hit(ranad_freq(4), True) + fit(ranad_hit(ranad_freq(11), False), int(0.42 * SR)) * 0.6, 0.1)
    save("ranad_ek", "backspace_press", ranad_hit(ranad_freq(2), False), 0.08)
    save("ranad_ek", "modifier_press", ranad_hit(ranad_freq(9), False) * 0.7, 0.06)
    save("ranad_ek", "punct_press", ranad_hit(ranad_freq(12), False), 0.07)
    for kind in ("space", "enter", "backspace", "modifier", "punct"):
        save("ranad_ek", f"{kind}_release", ranad_hit(ranad_freq(3), False)[: int(0.07 * SR)] * 0.18, 0.02, peak=0.28)


def choed_solo():
    """Original ranad solo in a Choed idiom. Not a transcription of any film cue."""
    # Each event: time seconds, bar index 1-14, hard flag.
    events = []
    t = 0.0
    # Opening call, spacious.
    for bar in (8, 10, 12, 10, 8, 7):
        events.append((round(t, 3), bar, False))
        t += 0.28
    # Rising Choed-like figure, newly composed.
    figure = [5, 6, 8, 7, 9, 8, 10, 9, 11, 10, 12, 11, 13, 12]
    for bar in figure:
        events.append((round(t, 3), bar, False))
        t += 0.16
    # Faster return.
    for bar in [12, 11, 10, 9, 8, 7, 6, 5, 7, 8]:
        events.append((round(t, 3), bar, True))
        t += 0.11
    # กรอ: rapid alternating strokes.
    a, b = 9, 10
    for i in range(18):
        events.append((round(t, 3), a if i % 2 == 0 else b, i % 3 == 0))
        t += 0.055
    # Octave doubles and a climb.
    for bar in (4, 11, 5, 12, 6, 13, 7, 14):
        events.append((round(t, 3), bar, True))
        t += 0.09
    # Closing pair.
    events.append((round(t, 3), 8, True))
    events.append((round(t + 0.02, 3), 1, True))
    t += 0.45
    return {"title": "Klaw Choed-idiom ranad solo", "tuning": "7-tone equal, 171.43 cents", "tonic_hz": RANAD_TONIC, "duration": round(t, 3), "events": [{"t": e[0], "bar": e[1], "hard": e[2]} for e in events]}


def write_cutscene_json():
    path = os.path.join(OUT, "cutscene", "ranad_choed_solo.json")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(choed_solo(), f, ensure_ascii=False, indent=2)
        f.write("\n")


def compress_pack(pack):
    folder = os.path.join(OUT, pack)
    if not os.path.isdir(folder):
        return
    for fn in list(os.listdir(folder)):
        if not fn.endswith(".wav"):
            continue
        src = os.path.join(folder, fn)
        dst = os.path.join(folder, fn[:-4] + ".caf")
        subprocess.check_call(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", src, "-c:a", "alac", dst])
        os.remove(src)


def rebuild_manifest():
    manifest = {}
    for pack in sorted(os.listdir(OUT)):
        folder = os.path.join(OUT, pack)
        if not os.path.isdir(folder):
            continue
        groups = {}
        for fn in sorted(os.listdir(folder)):
            if not fn.endswith((".wav", ".caf", ".m4a")):
                continue
            stem = os.path.splitext(fn)[0]
            parts = stem.split("_")
            key = "_".join(parts[:-1]) if parts[-1].isdigit() else stem
            groups.setdefault(key, []).append(fn)
        manifest[pack] = groups
    with open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
        f.write("\n")


NEW_PACKS = [
    "optical_snap", "mechanical_crisp", "heavy_alloy", "night_stealth", "arcade_pulse",
    "kalimba_tap", "marimba_pop", "glass_harp_bells",
    "walnut_tactile", "ivory_marbly", "aluminium_clack", "gasket_velvet", "hall_effect",
    "upright_piano", "nylon_guitar", "ranad_ek",
]


def main():
    build_mice()
    build_keyboards()
    build_piano_guitar()
    build_ranad()
    write_cutscene_json()
    for pack in NEW_PACKS:
        compress_pack(pack)
    # Voice stays WAV so the owner can replace a take without a CAF toolchain.
    rebuild_manifest()
    print("generated", ", ".join(NEW_PACKS))


if __name__ == "__main__":
    main()
