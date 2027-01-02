#!/usr/bin/env python3
"""Generate Klaw v3 sound library (extra keyboard switches, mouse, nature, instruments, ambience).

Original 5 mechanical packs are kept untouched. New packs are built offline from CC0
ArahKarya/thock sources (scripts/vendor/arah) plus original procedural synthesis.
All outputs are 48 kHz mono 16-bit WAV, except the ambience loops which are stereo.
"""
import os, wave, math
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Resources", "Sounds")
VENDOR = os.path.join(ROOT, "scripts", "vendor", "arah")
SR = 48000
TAU = 2 * np.pi


# ----------------------------------------------------------------------------- basics
def read_wav(path):
    with wave.open(path, "rb") as w:
        ch, sr, sw, nf = w.getnchannels(), w.getframerate(), w.getsampwidth(), w.getnframes()
        raw = w.readframes(nf)
    if sw == 2:
        s = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
    elif sw == 1:
        s = (np.frombuffer(raw, dtype=np.uint8).astype(np.float64) - 128.0) / 128.0
    else:
        raise ValueError("unsupported sample width: %s" % sw)
    if ch > 1:
        s = s.reshape(-1, ch).mean(axis=1)
    if sr != SR and len(s) > 1:
        idx = np.linspace(0, len(s) - 1, int(round(len(s) * SR / sr)))
        s = np.interp(idx, np.arange(len(s)), s)
    return s.astype(np.float64)


def write_wav(path, s, channels=1):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    s = np.asarray(s, dtype=np.float64)
    s = s - np.mean(s, axis=0, keepdims=True)
    peak = np.max(np.abs(s)) or 1.0
    if peak > 0.999:
        s = s / peak * 0.98
    data = (np.clip(s, -1, 1) * 32767.0).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(channels)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


def fade(x, in_ms=0.8, out_ms=8.0):
    x = np.array(x, dtype=np.float64, copy=True)
    n = len(x)
    ni = min(n // 2, max(1, int(SR * in_ms / 1000.0)))
    no = min(n // 2, max(1, int(SR * out_ms / 1000.0)))
    x[:ni] *= np.linspace(0, 1, ni) ** 1.4
    x[-no:] *= np.linspace(1, 0, no) ** 1.6
    return x


def save(pack, name, x, peak=0.82, out_ms=8.0, trim=True):
    x = np.asarray(x, dtype=np.float64)
    if trim:
        # cut near-silent tail, keep at least 20 ms
        th = max(np.max(np.abs(x)) * 0.0015, 1e-4)
        idx = np.where(np.abs(x) > th)[0]
        if len(idx):
            x = x[: max(idx[-1] + 1, int(0.02 * SR))]
    x = fade(x, 0.5, out_ms)
    m = np.max(np.abs(x)) or 1.0
    x = x * (peak / m)
    write_wav(os.path.join(OUT, pack, name + ".wav"), x)
    return len(x) / SR


def unit(x):
    m = np.max(np.abs(x)) or 1.0
    return np.asarray(x, dtype=np.float64) / m


def rng(seed):
    return np.random.default_rng(seed)


def noise(n, gen):
    return gen.standard_normal(n)


def smooth_attack(t, attack):
    return 1.0 - np.exp(-t / max(attack, 1e-5))


# ----------------------------------------------------------------------------- filters (zero-phase FFT)
def fft_filter(x, gain_fn):
    x = np.asarray(x, dtype=np.float64)
    n = len(x)
    nfft = 1 << int(np.ceil(np.log2(max(n * 2, 16))))
    X = np.fft.rfft(x, nfft)
    f = np.fft.rfftfreq(nfft, 1.0 / SR)
    y = np.fft.irfft(X * gain_fn(f), nfft)[:n]
    return y


def lowpass(x, fc, order=2):
    return fft_filter(x, lambda f: 1.0 / np.sqrt(1.0 + (f / max(fc, 1.0)) ** (2 * order)))


def highpass(x, fc, order=2):
    return fft_filter(x, lambda f: 1.0 / np.sqrt(1.0 + (max(fc, 1.0) / np.maximum(f, 1e-6)) ** (2 * order)))


def bandpass(x, lo, hi, order=2):
    return highpass(lowpass(x, hi, order), lo, order)


def peaking(x, f0, gain_db, sigma_oct=0.6):
    g = 10.0 ** (gain_db / 20.0)
    def fn(f):
        ff = np.maximum(f, 1e-6)
        return 1.0 + (g - 1.0) * np.exp(-0.5 * (np.log2(ff / f0) / sigma_oct) ** 2)
    return fft_filter(x, fn)


def band_noise(n, lo, hi, gen, order=2):
    return bandpass(noise(n, gen), lo, hi, order)


def resample_pitch(x, semitones):
    ratio = 2.0 ** (semitones / 12.0)
    m = max(16, int(round(len(x) / ratio)))
    idx = np.linspace(0, len(x) - 1, m)
    return np.interp(idx, np.arange(len(x)), x)


def fit(x, n):
    x = np.asarray(x, dtype=np.float64)
    if len(x) >= n:
        return x[:n]
    return np.pad(x, (0, n - len(x)))


def add_at(dst, src, start, gain=1.0):
    end = min(len(dst), start + len(src))
    if end > start:
        dst[start:end] += src[: end - start] * gain
    return dst


def body_sine(n, freq, decay, gen_phase=0.0):
    t = np.arange(n) / SR
    return np.sin(TAU * freq * t + gen_phase) * np.exp(-t / decay)

# ----------------------------------------------------------------------------- vendored raw
RAW_PACKS = ["clicky", "typewriter", "tactile", "heavy", "silent", "thock"]
RAW = {p: {} for p in RAW_PACKS}
for p in RAW_PACKS:
    for n in ["key_press", "key_release", "space_press", "space_release", "enter_press",
              "enter_release", "backspace_press", "modifier_press", "mouse_press", "mouse_release"]:
        fp = os.path.join(VENDOR, "%s__%s.wav" % (p, n))
        if os.path.exists(fp):
            RAW[p][n] = read_wav(fp)


def raw(pack, base):
    table = {"letter": "key", "punct": "key"}
    key = base
    if key not in RAW[pack]:
        key = "key_press" if base.endswith("_press") else "key_release"
    return RAW[pack][key]


def synth_burst(n, gen, lo, hi, decay):
    t = np.arange(n) / SR
    return band_noise(n, lo, hi, gen) * np.exp(-t / decay)

# ============================================================================= KEYBOARDS
def build_keyboard(pack, make_press, make_release):
    for kind in ["letter", "space", "enter", "backspace", "modifier", "punct"]:
        variants = 6 if kind == "letter" else 1
        for i in range(1, variants + 1):
            base = {"letter": "key_press", "space": "space_press", "enter": "enter_press",
                    "backspace": "backspace_press", "modifier": "modifier_press", "punct": "key_press"}[kind]
            s = make_press(kind, base, i)
            save(pack, "%s_press_%d" % (kind, i) if kind == "letter" else "%s_press" % kind, s)
        rbase = {"letter": "key_release", "space": "space_release", "enter": "enter_release",
                 "backspace": "key_release", "modifier": "key_release", "punct": "key_release"}[kind]
        rv = 6 if kind == "letter" else 1
        for i in range(1, rv + 1):
            s = make_release(kind, rbase, i)
            save(pack, "%s_release_%d" % (kind, i) if kind == "letter" else "%s_release" % kind, s, peak=0.55)


# ---- 6. Matcha Linear  (muted, smooth green tea thock)
def matcha_press(kind, base, i):
    gen = rng(1600 + i * 17 + len(kind))
    semis = 2.0 + (i - 3.5) * 0.22
    if kind == "space":
        semis = 0.8
    elif kind == "enter":
        semis = 1.4
    elif kind == "punct":
        semis = 5.5
    elif kind == "modifier":
        semis = 1.0
    s = unit(resample_pitch(raw("tactile", base), semis))
    s = lowpass(s, 7600 if kind == "letter" else 6800, 2)
    s = peaking(s, 420, 3.2, 0.8)
    dur = {"letter": 0.095, "space": 0.13, "enter": 0.14, "backspace": 0.085, "modifier": 0.08, "punct": 0.07}[kind]
    n = max(len(s), int(dur * SR))
    s = fit(s, n)
    t = np.arange(n) / SR
    body_f = {"letter": 168 - (i - 3.5) * 5, "space": 118, "enter": 132, "backspace": 190, "modifier": 150, "punct": 250}[kind]
    th = np.sin(TAU * body_f * t + gen.uniform(0, 0.3)) * np.exp(-t / 0.038) * smooth_attack(t, 0.0015)
    if kind in ("space", "enter"):
        th = th * 1.25
    if kind == "modifier":
        s = s * 0.75
    if kind == "punct":
        s = s * 0.85
    out = s + th * 0.27
    out = peaking(out, 180, 2.0, 0.85)
    return out * (1.0 if kind != "modifier" else 0.8)


def matcha_release(kind, base, i):
    semis = 2.2 + (i - 3.5) * 0.2
    if kind in ("space", "enter"):
        semis = 1.2
    s = unit(resample_pitch(raw("tactile", base), semis))
    s = lowpass(s, 5200, 2)
    if kind == "modifier":
        s *= 0.7
    return s


# ---- 7. Sakura Clicky  (light, bright, spring-pink click)
def sakura_press(kind, base, i):
    gen = rng(2700 + i * 13 + len(kind))
    semis = {"letter": 4.6 + (i - 3.5) * 0.28, "space": 3.3, "enter": 4.2, "backspace": 5.2, "modifier": 3.2, "punct": 7.4}[kind]
    s = unit(resample_pitch(raw("clicky", base), semis))
    s = highpass(s, 350, 2)
    s = lowpass(s, 12000, 2)
    n = max(len(s), int({"letter": 0.06, "space": 0.085, "enter": 0.09, "backspace": 0.06, "modifier": 0.05, "punct": 0.055}[kind] * SR))
    s = fit(s, n)
    t = np.arange(n) / SR
    # glassy click ping, different per variant
    ping_f = {"letter": 2500 + (i - 3.5) * 150, "space": 1500, "enter": 1900, "backspace": 3100, "modifier": 1400, "punct": 3800}[kind]
    ping = np.sin(TAU * ping_f * t) * np.exp(-t / 0.018) * 0.14
    ping += np.sin(TAU * ping_f * 1.52 * t + 0.6) * np.exp(-t / 0.010) * 0.07
    spark = band_noise(n, 3200, 10000, gen) * np.exp(-t / 0.0035) * 0.16
    if kind == "modifier":
        ping *= 0.5
        spark *= 0.5
    out = s + ping + spark
    out = peaking(out, 3200, 1.8, 0.7)
    return out


def sakura_release(kind, base, i):
    gen = rng(3100 + i)
    s = unit(resample_pitch(raw("clicky", base), 4.4 + (i - 3.5) * 0.2))
    s = highpass(s, 500, 2)
    n = max(len(s), int(0.035 * SR))
    s = fit(s, n)
    t = np.arange(n) / SR
    s = s + band_noise(n, 4000, 11000, gen) * np.exp(-t / 0.002) * 0.05
    return s


# ---- 8. Sumi Ink  (deep, dark, inky thock)
def sumi_press(kind, base, i):
    semis1 = {"letter": -3.2 + (i - 3.5) * 0.16, "space": -4.0, "enter": -3.6, "backspace": -2.5, "modifier": -4.0, "punct": -0.5}[kind]
    semis2 = {"letter": 1.4, "space": 0.5, "enter": 0.8, "backspace": 2.0, "modifier": 0.2, "punct": 3.0}[kind]
    a = unit(resample_pitch(raw("thock", base), semis1)) * 0.85
    b = unit(resample_pitch(raw("heavy", base), semis2)) * 0.4
    n = max(len(a), len(b), int({"letter": 0.11, "space": 0.16, "enter": 0.16, "backspace": 0.11, "modifier": 0.1, "punct": 0.085}[kind] * SR))
    out = fit(a, n) + fit(b, n)
    t = np.arange(n) / SR
    sub_f = {"letter": 78 - (i - 3.5) * 2.2, "space": 56, "enter": 64, "backspace": 92, "modifier": 72, "punct": 120}[kind]
    sub = np.sin(TAU * sub_f * t) * np.exp(-t / (0.06 if kind in ("space", "enter") else 0.045)) * smooth_attack(t, 0.002)
    out = out + sub * 0.3
    if kind == "modifier":
        out *= 0.75
    out = lowpass(out, 2600 if kind in ("letter", "modifier") else 3200, 2)
    out = peaking(out, 150, 3.0, 0.75)
    out = peaking(out, 900, -1.5, 0.8)
    return out


def sumi_release(kind, base, i):
    s = unit(resample_pitch(raw("thock", base), -3.0 + (i - 3.5) * 0.15))
    s = lowpass(s, 1900, 2)
    return s * 0.85


# ---- 9. Take Bamboo  (hollow woody clack like a bamboo chopstick on a stand)
def take_press(kind, base, i):
    gen = rng(4900 + i * 11 + len(kind))
    semis = {"letter": 1.3 + (i - 3.5) * 0.22, "space": -0.8, "enter": -0.2, "backspace": 2.0, "modifier": -1.6, "punct": 4.4}[kind]
    s = unit(resample_pitch(raw("typewriter", base), semis))
    s = bandpass(s, 360, 5200, 2)
    n = max(len(s), int({"letter": 0.075, "space": 0.11, "enter": 0.105, "backspace": 0.07, "modifier": 0.065, "punct": 0.065}[kind] * SR))
    s = fit(s, n)
    t = np.arange(n) / SR
    f_body = {"letter": 680 - (i - 3.5) * 34, "space": 430, "enter": 510, "backspace": 790, "modifier": 390, "punct": 990}[kind]
    hollow = np.sin(TAU * f_body * t) * np.exp(-t / 0.034) * 0.34
    hollow += np.sin(TAU * f_body * 2.03 * t + 0.4) * np.exp(-t / 0.019) * 0.15
    hollow += np.sin(TAU * f_body * 2.9 * t + 1.1) * np.exp(-t / 0.011) * 0.06
    air = band_noise(n, 1900, 6200, gen) * np.exp(-t / 0.005) * 0.16
    if kind == "modifier":
        hollow *= 0.7
        air *= 0.6
    out = s + hollow + air
    out = peaking(out, 1250, 2.4, 0.7)
    out = peaking(out, 340, 1.4, 0.6)
    return out


def take_release(kind, base, i):
    s = unit(resample_pitch(raw("typewriter", base), 1.4 + (i - 3.5) * 0.2))
    s = bandpass(s, 400, 4300, 2)
    n = max(len(s), int(0.055 * SR))
    s = fit(s, n)
    t = np.arange(n) / SR
    s = s + np.sin(TAU * 560 * t) * np.exp(-t / 0.018) * 0.1
    return s * 0.85


# ---- 10. Washi Origami  (papery soft fold and tap)
def washi_press(kind, base, i):
    gen = rng(6300 + i * 19 + len(kind))
    s = unit(resample_pitch(raw("silent", base), 2.0 + (i - 3.5) * 0.2))
    s = highpass(s, 220, 2)
    click = unit(resample_pitch(raw("clicky", base), 7.0 + (i - 3.5) * 0.25))
    click = highpass(click, 1500, 2) * 0.2
    n = max(len(s), len(click), int({"letter": 0.075, "space": 0.105, "enter": 0.1, "backspace": 0.07, "modifier": 0.06, "punct": 0.06}[kind] * SR))
    out = fit(s, n) + fit(click, n)
    t = np.arange(n) / SR
    # papery brushed noise: quick attack + smoother decay
    envp = (1 - np.exp(-t / 0.003)) * np.exp(-t / 0.024)
    center = {"letter": 4300, "space": 3300, "enter": 3700, "backspace": 5100, "modifier": 3000, "punct": 5600}[kind]
    paper = band_noise(n, center * 0.55, center * 1.55, gen) * envp * 0.42
    # tiny fold crackle
    crack = band_noise(n, 1500, 4800, gen) * np.exp(-t / 0.006) * 0.12
    if kind == "modifier":
        paper *= 0.65
        crack *= 0.5
    out = out + paper + crack
    out = highpass(out, 180, 2)
    out = lowpass(out, 9500, 2)
    return out * 0.82


def washi_release(kind, base, i):
    gen = rng(6500 + i)
    s = unit(resample_pitch(raw("silent", base), 2.0 + (i - 3.5) * 0.2))
    s = highpass(s, 220, 2)
    n = max(len(s), int(0.045 * SR))
    s = fit(s, n)
    t = np.arange(n) / SR
    s = s + band_noise(n, 2400, 6200, gen) * np.exp(-t / 0.012) * 0.12
    return s * 0.8


# ============================================================================= MOUSE
def build_mouse():
    pack = "kumo_click"
    gen = rng(7001)
    for i in range(1, 4):
        semis = [0.0, 0.35, -0.3][i - 1]
        s = unit(resample_pitch(RAW["thock"]["mouse_press"], semis))
        s = lowpass(s, 6000, 2)
        n = max(len(s), int(0.07 * SR))
        s = fit(s, n)
        t = np.arange(n) / SR
        # small soft shell thock
        s = s + np.sin(TAU * (185 + i * 9) * t) * np.exp(-t / 0.024) * 0.18
        s = peaking(s, 340, 1.6, 0.7)
        save(pack, "mouse_press_%d" % i, s, peak=0.89, trim=True, out_ms=10)
    for i in range(1, 3):
        n = int(0.042 * SR)
        t = np.arange(n) / SR
        f = 1850 + i * 170
        tick = np.sin(TAU * f * t) * np.exp(-t / 0.006) * 0.7
        tick += np.sin(TAU * f * 1.63 * t + 0.5) * np.exp(-t / 0.0035) * 0.35
        tick += band_noise(n, 2200, 7200, gen) * np.exp(-t / 0.0022) * 0.45
        # two micro-detents feel
        out = np.zeros(int(0.06 * SR))
        add_at(out, tick, 0, 1.0)
        add_at(out, tick, int(0.018 * SR), 0.35)
        save(pack, "mouse_wheel_%d" % i, out, peak=0.82, trim=True, out_ms=8)


# ============================================================================= NATURE
def build_nature(pack, press_fn, release_fn):
    for i in range(1, 9):
        save(pack, "letter_press_%d" % i, press_fn("letter", i), peak=0.62, out_ms=18)
    for i in range(1, 5):
        save(pack, "letter_release_%d" % i, release_fn("letter", i), peak=0.35, out_ms=15)
    for kind in ["space", "enter", "backspace", "modifier", "punct"]:
        save(pack, "%s_press" % kind, press_fn(kind, 1), peak=0.66 if kind != "modifier" else 0.48, out_ms=22)
        save(pack, "%s_release" % kind, release_fn(kind, 1), peak=0.34, out_ms=15)


# ---- Ame Rain : water drops
def ame_press(kind, i):
    gen = rng(8000 + i * 5)
    dur = {"letter": 0.22, "space": 0.38, "enter": 0.42, "backspace": 0.14, "modifier": 0.14, "punct": 0.17}[kind]
    n = int(dur * SR)
    out = np.zeros(n)

    def drop(start, f0, rise, decay, gain, splash=0.22):
        dn = n - start
        if dn <= 0:
            return
        t = np.arange(dn) / SR
        # bubble-like water drop: quick upward pitch chirp then ring down
        f = f0 * (1.0 + rise * (1.0 - np.exp(-t / 0.012)))
        phase = TAU * np.cumsum(f) / SR
        env = smooth_attack(t, 0.0018) * np.exp(-t / decay)
        s = np.sin(phase) * env
        s += 0.28 * np.sin(phase * 2.42 + 0.5) * env * np.exp(-t / (decay * 0.65))
        s += 0.12 * np.sin(phase * 0.5) * env * np.exp(-t / (decay * 0.8))
        sp = bandpass(noise(dn, gen), 1800, 6500, 2) * np.exp(-t / 0.012) * smooth_attack(t, 0.001)
        out[start:] += (s + splash * sp) * gain

    if kind == "letter":
        drop(0, 780 + i * 62 + gen.uniform(-40, 40), 0.7 + gen.uniform(-0.1, 0.2), 0.038 + (i % 3) * 0.006, 1.0)
        # tiny trailing droplet sometimes
        if i % 2 == 0:
            drop(int(SR * (0.055 + 0.01 * (i % 3))), 1250 + i * 45, 0.85, 0.022, 0.28)
    elif kind == "space":
        drop(0, 360, 0.5, 0.09, 1.0, 0.35)
        drop(int(0.07 * SR), 920, 0.7, 0.05, 0.42)
        drop(int(0.19 * SR), 1180, 0.8, 0.035, 0.22)
    elif kind == "enter":
        drop(0, 300, 0.55, 0.1, 1.0, 0.3)
        drop(int(0.11 * SR), 660, 0.7, 0.06, 0.55)
        drop(int(0.25 * SR), 990, 0.8, 0.045, 0.28)
    elif kind == "backspace":
        drop(0, 1550, 0.55, 0.022, 1.0, 0.18)
        drop(int(0.03 * SR), 1120, 0.5, 0.02, 0.35)
    elif kind == "modifier":
        drop(0, 520, 0.4, 0.032, 0.85, 0.12)
    elif kind == "punct":
        drop(0, 1780, 0.7, 0.024, 0.95, 0.2)
        drop(int(0.035 * SR), 2040, 0.45, 0.018, 0.35)
    out = highpass(out, 130, 2)
    return out


def ame_release(kind, i):
    gen = rng(8200 + i * 3)
    n = int(0.075 * SR)
    t = np.arange(n) / SR
    f0 = 1150 + i * 110 if kind == "letter" else {"space": 900, "enter": 820, "backspace": 1500, "modifier": 700, "punct": 1700}[kind]
    f = f0 * (1 + 0.35 * (1 - np.exp(-t / 0.01)))
    s = np.sin(TAU * np.cumsum(f) / SR) * smooth_attack(t, 0.002) * np.exp(-t / 0.018)
    s += band_noise(n, 2500, 6500, gen) * np.exp(-t / 0.006) * 0.06
    return s * 0.6


# ---- Kawa Stream : bubbling brook
def kawa_press(kind, i):
    gen = rng(9000 + i * 7)
    dur = {"letter": 0.18, "space": 0.3, "enter": 0.34, "backspace": 0.12, "modifier": 0.12, "punct": 0.15}[kind]
    n = int(dur * SR)
    out = np.zeros(n)

    def bubble(start, f0, rise, decay, gain, gurgle=0.22):
        dn = n - start
        if dn <= 0:
            return
        t = np.arange(dn) / SR
        # gulp/bubble: starts lower, rises quickly
        f = f0 * (1.0 + rise * (1 - np.exp(-t / 0.022)))
        phase = TAU * np.cumsum(f) / SR
        env = smooth_attack(t, 0.004) * np.exp(-t / decay)
        s = np.sin(phase) * env + 0.2 * np.sin(phase * 2.0 + 0.3) * env * np.exp(-t / (decay * 0.7))
        s += bandpass(noise(dn, gen), 500, 2600, 2) * env * gurgle * 0.5
        out[start:] += s * gain

    if kind == "letter":
        base = 260 + i * 46 + gen.uniform(-15, 15)
        bubble(0, base, 0.55 + gen.uniform(-0.1, 0.15), 0.036 + (i % 3) * 0.006, 1.0)
        if i % 2 == 0:
            bubble(int(0.05 * SR), base * 1.9, 0.5, 0.025, 0.35)
    elif kind == "space":
        bubble(0, 170, 0.5, 0.07, 1.0, gurgle=0.35)
        bubble(int(0.09 * SR), 360, 0.5, 0.05, 0.55)
        bubble(int(0.18 * SR), 620, 0.5, 0.035, 0.28)
    elif kind == "enter":
        bubble(0, 150, 0.5, 0.08, 1.0, 0.32)
        bubble(int(0.08 * SR), 430, 0.55, 0.055, 0.6)
        bubble(int(0.17 * SR), 780, 0.5, 0.035, 0.34)
    elif kind == "backspace":
        bubble(0, 540, 0.45, 0.024, 1.0, 0.15)
        bubble(int(0.035 * SR), 720, 0.4, 0.018, 0.4)
    elif kind == "modifier":
        bubble(0, 240, 0.4, 0.032, 0.85, 0.2)
    elif kind == "punct":
        bubble(0, 700, 0.5, 0.022, 0.95, 0.16)
    out = highpass(out, 90, 2)
    out = peaking(out, 550, 1.5, 0.8)
    return out


def kawa_release(kind, i):
    gen = rng(9200 + i)
    n = int(0.07 * SR)
    t = np.arange(n) / SR
    f0 = 430 + i * 55 if kind == "letter" else 300
    f = f0 * (1 + 0.4 * (1 - np.exp(-t / 0.018)))
    env = smooth_attack(t, 0.004) * np.exp(-t / 0.021)
    s = np.sin(TAU * np.cumsum(f) / SR) * env
    s += bandpass(noise(n, gen), 500, 2200, 2) * env * 0.18
    return s * 0.62


# ---- Kaze Wind : soft airy breath / wind chime-less puffs
def kaze_press(kind, i):
    gen = rng(10000 + i * 9)
    dur = {"letter": 0.3, "space": 0.52, "enter": 0.46, "backspace": 0.2, "modifier": 0.22, "punct": 0.26}[kind]
    n = int(dur * SR)
    t = np.arange(n) / SR
    atk = {"letter": 0.022 + (i % 3) * 0.008, "space": 0.055, "enter": 0.04, "backspace": 0.012, "modifier": 0.03, "punct": 0.018}[kind]
    env = smooth_attack(t, atk) * np.exp(-t / (dur * 0.42))
    lo = {"letter": 520 + (i % 4) * 70, "space": 260, "enter": 380, "backspace": 760, "modifier": 400, "punct": 900}[kind]
    hi = {"letter": 2800 + (i % 3) * 320, "space": 2200, "enter": 2600, "backspace": 3600, "modifier": 2100, "punct": 4000}[kind]
    breath = bandpass(noise(n, gen), lo, hi, 2) * env
    # shape formant so it feels like a soft "fu"
    form = {"letter": 900 + (i % 3) * 160, "space": 520, "enter": 680, "backspace": 1250, "modifier": 600, "punct": 1500}[kind]
    breath = peaking(breath, form, 5.0, 0.55)
    # low airy whistle tone with falling pitch
    f_end = {"letter": 560 - (i % 3) * 30, "space": 240, "enter": 360, "backspace": 720, "modifier": 350, "punct": 820}[kind]
    f = f_end * (1.0 + 0.12 * np.exp(-t / 0.06))
    phase = TAU * np.cumsum(f) / SR
    whistle = np.sin(phase) * env * 0.12
    # gentle amplitude flutter, like a breeze
    flutter = 1.0 + 0.10 * np.sin(TAU * (7.0 + i * 0.6) * t + i) * smooth_attack(t, 0.05)
    out = (breath * 0.9 + whistle) * flutter
    if kind == "modifier":
        out *= 0.7
    out = highpass(out, 100, 2)
    return out


def kaze_release(kind, i):
    gen = rng(10200 + i)
    n = int(0.13 * SR)
    t = np.arange(n) / SR
    env = smooth_attack(t, 0.02) * np.exp(-t / 0.045)
    s = bandpass(noise(n, gen), 500, 2400, 2) * env
    return s * 0.55


# ---- Yuki Snow : powdery crunch
def yuki_press(kind, i):
    gen = rng(11000 + i * 11)
    dur = {"letter": 0.16, "space": 0.28, "enter": 0.25, "backspace": 0.12, "modifier": 0.11, "punct": 0.13}[kind]
    n = int(dur * SR)
    out = np.zeros(n)

    def crunch(start, d, density, gain, tone_f, sq=1.0):
        dn = min(n - start, int(d * SR))
        if dn <= 0:
            return
        t = np.arange(dn) / SR
        # dense random micro grains, heavier at the start
        imp = (gen.random(dn) < density).astype(np.float64) * gen.uniform(0.4, 1.0, dn)
        imp *= np.exp(-t / (d * 0.42)) * (1 - np.exp(-t / 0.002))
        grain = bandpass(imp, 900, 7200, 2) * 5.0
        grain += bandpass(noise(dn, gen) * np.exp(-t / (d * 0.28)), 1200, 6500, 2) * 0.35
        # little squeaky snow chirp
        f = tone_f * (1.0 - 0.22 * (1 - np.exp(-t / 0.02)))
        chirp = np.sin(TAU * np.cumsum(f) / SR) * smooth_attack(t, 0.004) * np.exp(-t / 0.028) * 0.18
        out[start:start + dn] += (grain + chirp) * gain * sq

    if kind == "letter":
        crunch(0, 0.11 + (i % 3) * 0.015, 0.22 + (i % 3) * 0.03, 1.0, 1900 + i * 95)
        if i % 2 == 0:
            crunch(int(0.055 * SR), 0.07, 0.16, 0.35, 2500)
    elif kind == "space":
        crunch(0, 0.2, 0.3, 1.0, 1500)
        crunch(int(0.11 * SR), 0.12, 0.2, 0.45, 1200)
    elif kind == "enter":
        crunch(0, 0.17, 0.32, 1.0, 1700)
        crunch(int(0.07 * SR), 0.12, 0.18, 0.4, 1400)
    elif kind == "backspace":
        crunch(0, 0.085, 0.25, 1.0, 2300)
    elif kind == "modifier":
        crunch(0, 0.08, 0.15, 0.85, 1800)
    elif kind == "punct":
        crunch(0, 0.09, 0.26, 0.95, 2600)
    out = highpass(out, 220, 2)
    out = lowpass(out, 9000, 2)
    out = peaking(out, 2500, 2.0, 0.7)
    return out


def yuki_release(kind, i):
    gen = rng(11200 + i)
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    imp = (gen.random(n) < 0.16).astype(np.float64) * np.exp(-t / 0.03)
    s = bandpass(imp, 1400, 6500, 2) * 3.0 + band_noise(n, 2000, 6000, gen) * np.exp(-t / 0.018) * 0.2
    return s * 0.6


# ============================================================================= INSTRUMENTS
YO_NOTES = [293.66, 329.63, 392.00, 440.00, 493.88, 587.33, 659.25, 783.99, 880.00, 987.77]  # D4..B5 (Japanese Yo scale)


def build_instruments(pack, make_letter, make_special, peak=0.68):
    for idx, freq in enumerate(YO_NOTES):
        s = make_letter(idx, freq)
        save(pack, "letter_press_%d" % (idx + 1), s, peak=peak, out_ms=30, trim=True)
    for kind in ["space", "enter", "backspace", "modifier", "punct"]:
        s = make_special(kind)
        save(pack, "%s_press" % kind, s, peak=peak if kind != "modifier" else peak * 0.72, out_ms=35, trim=True)


def plucked_string(freq, dur, partials, inharm, amp_pow, pluck_pos, decay_scale, seed, bright=1.0):
    """Additive plucked string with per-partial decay and a short pluck transient."""
    gen = rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    sig = np.zeros(n)
    for k in range(1, partials + 1):
        fk = freq * k * math.sqrt(1.0 + inharm * k * k)
        if fk > 16500:
            break
        amp = math.sin(math.pi * k * pluck_pos) / (k ** amp_pow)
        if amp < 1e-4:
            continue
        # brightness tilts partials: lower k gets full, higher k gets extra/less depending bright
        if k > 1:
            amp *= bright ** (math.log2(k) * 0.65)
        tau = decay_scale / (1.0 + 0.12 * (k - 1)) * (440.0 / max(freq, 80.0)) ** 0.28
        env = 0.78 * np.exp(-t / tau) + 0.22 * np.exp(-t / (tau * 0.28))
        phase = gen.uniform(-0.35, 0.35)
        sig += amp * env * np.sin(TAU * fk * t + phase)
    return sig


# ---- Koto
def koto_letter(idx, freq):
    dur = 2.25 - idx * 0.035
    n = int(dur * SR)
    gen = rng(12000 + idx)
    s = unit(plucked_string(freq, dur, partials=30, inharm=0.00018, amp_pow=1.02, pluck_pos=0.135,
                            decay_scale=1.15, seed=12000 + idx, bright=1.14))
    t = np.arange(n) / SR
    # ivory/tsume pick transient
    pick = band_noise(n, 1500, 9000, gen) * np.exp(-t / 0.0045) * smooth_attack(t, 0.0005) * 0.3
    body = np.sin(TAU * (freq * 0.5) * t) * np.exp(-t / 0.09) * 0.12
    s = s + pick + body
    # subtle vibrato / shimmer after the attack
    vib = 1.0 + 0.045 * np.sin(TAU * 5.1 * t + idx * 0.5) * (1 - np.exp(-t / 0.25)) * np.exp(-t / 1.4)
    s = s * vib
    s = peaking(s, 1800, 1.8, 0.7)
    s = lowpass(s, 11000, 2)
    return s


def koto_special(kind):
    gen = rng(12100 + len(kind))
    if kind == "space":
        # soft two-note open chord (D3 + A3-ish) with koto arpeggio feel
        dur = 2.4
        out = np.zeros(int(dur * SR))
        for j, (f, st, g) in enumerate([(146.83, 0.0, 0.9), (220.0, 0.045, 0.75), (293.66, 0.09, 0.6)]):
            note = unit(plucked_string(f, dur - st, 26, 0.0002, 1.05, 0.16, 1.2, 12200 + j, 1.05))
            add_at(out, note, int(st * SR), g)
        t = np.arange(len(out)) / SR
        out += band_noise(len(out), 1400, 7000, gen) * np.exp(-t / 0.005) * 0.12
        return out
    if kind == "enter":
        # quick upward glissando (3 notes) with shimmer
        dur = 2.2
        out = np.zeros(int(dur * SR))
        for j, (idx, f) in enumerate([(0, 293.66), (2, 392.0), (4, 493.88), (7, 783.99)]):
            st = 0.0 if j == 0 else 0.03 + j * 0.055
            note = unit(plucked_string(f, dur - st, 28, 0.00018, 1.05, 0.13, 1.05, 12300 + j, 1.18))
            add_at(out, note, int(st * SR), 0.8 - j * 0.11)
        return out
    if kind == "backspace":
        return unit(plucked_string(987.77, 0.3, 16, 0.0002, 1.1, 0.2, 0.22, 12350, 1.1)) + \
               band_noise(int(0.3 * SR), 1600, 6000, gen) * np.exp(-np.arange(int(0.3 * SR)) / SR / 0.004) * 0.17
    if kind == "modifier":
        return unit(plucked_string(220.0, 1.1, 20, 0.0002, 1.1, 0.17, 0.55, 12360, 0.95)) * 0.9
    # punct = high harmonic harmonic (E6)
    s = unit(plucked_string(1318.5, 1.1, 14, 0.00015, 1.1, 0.14, 0.7, 12370, 1.2))
    return s


# ---- Shamisen
def shamisen_letter(idx, freq):
    # one octave lower than koto for a taut, nasal pluck
    f = freq / 2.0
    dur = 1.45 - idx * 0.02
    n = int(dur * SR)
    t = np.arange(n) / SR
    gen = rng(13000 + idx)
    base = plucked_string(f, dur, partials=36, inharm=0.00042, amp_pow=0.84, pluck_pos=0.082,
                          decay_scale=0.74, seed=13000 + idx, bright=1.32)
    # sawari buzz: nonlinearity + amplitude modulation creates that nasal "biiin"
    base = base / (np.max(np.abs(base)) or 1.0)
    buzz_env = (1 - np.exp(-t / 0.004)) * np.exp(-t / 0.2)
    buzz = np.tanh(base * 3.1) * 0.62 + 0.20 * np.tanh(base * 5.0) * np.sin(TAU * 92.0 * t + 0.3) * buzz_env
    s = base + buzz
    s = bandpass(s, 170, 6500, 2)
    s = peaking(s, 1150, 3.2, 0.55)
    s = peaking(s, 2600, 1.8, 0.6)
    strike = band_noise(n, 1600, 7800, gen) * np.exp(-t / 0.004) * 0.28
    s = s + strike
    # palm muting naturally decays faster than koto
    s *= (0.85 + 0.15 * np.exp(-t / 0.06))
    return s


def shamisen_special(kind):
    gen = rng(13100 + len(kind))
    if kind == "space":
        dur = 1.7
        out = np.zeros(int(dur * SR))
        for j, (f, st, g) in enumerate([(110.0, 0.0, 0.9), (146.83, 0.035, 0.75), (220.0, 0.07, 0.6)]):
            note = unit(plucked_string(f, dur - st, 34, 0.00042, 0.86, 0.09, 0.8, 13200 + j, 1.25))
            nn = len(note)
            tt = np.arange(nn) / SR
            note = note + (np.tanh(note * 3.1) * 0.55 + 0.16 * np.tanh(note * 5) * np.sin(TAU * 88 * tt)) * np.exp(-tt / 0.22)
            add_at(out, note, int(st * SR), g)
        t = np.arange(len(out)) / SR
        out += band_noise(len(out), 1600, 7000, gen) * np.exp(-t / 0.005) * 0.15
        return out
    if kind == "enter":
        # fast surabachi-style strum down-up
        dur = 1.6
        out = np.zeros(int(dur * SR))
        for j, (f, st, g) in enumerate([(146.83, 0.0, 0.8), (220.0, 0.022, 0.65), (293.66, 0.044, 0.55), (220.0, 0.14, 0.35), (146.83, 0.165, 0.3)]):
            note = unit(plucked_string(f, dur - st, 32, 0.00042, 0.86, 0.09, 0.72, 13300 + j, 1.3))
            tt = np.arange(len(note)) / SR
            note = note + np.tanh(note * 3.0) * 0.5
            add_at(out, note, int(st * SR), g)
        return out
    if kind == "backspace":
        dur = 0.32
        s = unit(plucked_string(587.33, dur, 20, 0.0004, 0.9, 0.1, 0.2, 13350, 1.25))
        s += band_noise(int(dur * SR), 1800, 7000, gen) * np.exp(-np.arange(int(dur * SR)) / SR / 0.004) * 0.15
        return s
    if kind == "modifier":
        return unit(plucked_string(110.0, 0.95, 26, 0.00042, 0.9, 0.11, 0.56, 13360, 1.05)) * 0.9
    s = unit(plucked_string(880.0, 0.95, 22, 0.0004, 0.88, 0.1, 0.62, 13370, 1.35))
    return s


# ---- Fue (bamboo flute)
def fue_tone(freq, dur, seed, breath=0.24, attack=0.075, vib_depth=0.012, vib_rate=4.9, bend_from=0.03, level=1.0):
    gen = rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    # pitch scoop at start and back at release, plus gentle vibrato
    scoop = 1.0 - bend_from * np.exp(-t / 0.035)
    vig = 1.0 + vib_depth * (1 - np.exp(-t / 0.28)) * np.sin(TAU * vib_rate * t + 0.4)
    f = freq * scoop * vig
    phase = TAU * np.cumsum(f) / SR
    env = (1 - np.exp(-t / attack)) * (1 - 0.18 * np.exp(-t / 0.6))
    # soft release
    rel = np.minimum(1.0, np.exp(-(t - dur * 0.72) / (dur * 0.22))) if dur > 0.5 else np.ones(n)
    env *= rel
    tone = np.sin(phase)
    tone += 0.22 * np.sin(2 * phase + 0.25 + 0.1 * np.sin(TAU * vib_rate * t))
    tone += 0.08 * np.sin(3 * phase + 0.7)
    tone += 0.03 * np.sin(4 * phase + 0.2)
    # breath noise follows loudness, slightly noisy at attack
    br = bandpass(noise(n, gen), max(900, freq * 1.5), 5600, 2)
    br = peaking(br, freq * 2.8, 5.0, 0.7)
    onset_br = band_noise(n, 1400, 6000, gen) * np.exp(-t / 0.035) * smooth_attack(t, 0.008) * 0.5
    out = (tone * (1.0 - breath * 0.3) + br * breath + onset_br) * env * level
    return out


def fue_letter(idx, freq):
    # flute range up one octave for higher notes, but keep mellow by octave choice
    f = freq if idx >= 4 else freq * 1.0
    dur = 1.55 - idx * 0.025
    s = fue_tone(f, dur, 14000 + idx, breath=0.26, attack=0.085, vib_depth=0.011, vib_rate=4.8 + idx * 0.04, bend_from=0.028)
    s = peaking(s, 1800, 1.4, 0.8)
    s = lowpass(s, 9500, 2)
    return s


def fue_special(kind):
    gen = rng(14100 + len(kind))
    if kind == "space":
        # long low "ro" breath tone D4 with airy tail
        return fue_tone(293.66, 2.2, 14100, breath=0.32, attack=0.14, vib_depth=0.012, vib_rate=4.3, bend_from=0.035)
    if kind == "enter":
        # two-note phrase: D5 up to A5, legato
        dur = 2.0
        out = np.zeros(int(dur * SR))
        a = fue_tone(587.33, 0.7, 14110, breath=0.24, attack=0.07, vib_depth=0.008, vib_rate=4.9, bend_from=0.02)
        b = fue_tone(880.0, 1.35, 14111, breath=0.26, attack=0.065, vib_depth=0.013, vib_rate=5.0, bend_from=0.025)
        add_at(out, a, 0, 0.8)
        add_at(out, b, int(0.58 * SR), 0.95)
        return out
    if kind == "backspace":
        return fue_tone(1174.66, 0.34, 14120, breath=0.33, attack=0.03, vib_depth=0.0, vib_rate=5.0, bend_from=0.08, level=0.85)
    if kind == "modifier":
        return fue_tone(220.0, 0.8, 14130, breath=0.36, attack=0.12, vib_depth=0.006, vib_rate=4.2, bend_from=0.02, level=0.75)
    return fue_tone(1318.51, 0.9, 14140, breath=0.3, attack=0.05, vib_depth=0.008, vib_rate=5.2, bend_from=0.04, level=0.8)


# ---- Taiko
def taiko_hit(freq, dur, seed, strength=1.0, rim=0.0):
    gen = rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    # pitch drop: "don"
    f_inst = freq * (0.73 + 0.5 * np.exp(-t / 0.022))
    phase = TAU * np.cumsum(f_inst) / SR
    body = np.sin(phase) * np.exp(-t / (0.36 if dur > 0.8 else 0.22))
    body += 0.46 * np.sin(2.04 * phase + 0.4) * np.exp(-t / 0.14)
    body += 0.25 * np.sin(3.12 * phase + 0.9) * np.exp(-t / 0.07)
    body += 0.12 * np.sin(4.35 * phase + 0.2) * np.exp(-t / 0.04)
    attack = smooth_attack(t, 0.0012)
    skin = band_noise(n, 45, 380, gen) * np.exp(-t / 0.055) * smooth_attack(t, 0.0015) * 0.9
    stick = band_noise(n, 1100, 5200, gen) * np.exp(-t / 0.009) * 0.38
    # room/reflection: very short soft second thump
    out = (body * attack + skin + stick + rim * band_noise(n, 900, 4200, gen) * np.exp(-t / 0.025) * 0.8)
    # soft saturation adds punch
    out = np.tanh(out * 1.35) / 1.35
    out = peaking(out, 62, 2.4, 0.6)
    out = peaking(out, 180, 1.5, 0.75)
    out = lowpass(out, 6800, 2)
    out = highpass(out, 28, 2)
    return out * strength


def taiko_letter(idx, freq):
    # taiko ensemble: slight pitch/timbre variation around D2 (73.4 Hz) with small rising melodic pattern
    scale = [1.0, 1.0, 0.93, 1.0, 1.06, 0.94, 1.12, 1.0, 0.89, 1.19][idx]
    base = 73.42
    dur = 1.0 + (0.25 if idx in (0, 4) else 0.0)
    s = taiko_hit(base * scale, dur, 15000 + idx, strength=1.0, rim=0.04)
    return s


def taiko_special(kind):
    if kind == "space":
        return taiko_hit(49.0, 1.6, 15100, strength=1.1)
    if kind == "enter":
        dur = 1.2
        out = np.zeros(int(dur * SR))
        add_at(out, taiko_hit(73.42, 0.9, 15110, 1.0), 0, 1.0)
        add_at(out, taiko_hit(73.42, 0.8, 15111, 0.95), int(0.15 * SR), 0.9)
        return out
    if kind == "backspace":
        n = int(0.22 * SR)
        t = np.arange(n) / SR
        gen = rng(15120)
        s = band_noise(n, 1050, 5200, gen) * np.exp(-t / 0.02) * smooth_attack(t, 0.001)
        s += np.sin(TAU * 432 * t) * np.exp(-t / 0.03) * 0.5
        s += taiko_hit(140.0, 0.22, 15121, 0.35, rim=0.4)
        return s
    if kind == "modifier":
        return taiko_hit(110.0, 0.55, 15130, strength=0.7)
    # punct = rim "ka"
    n = int(0.18 * SR)
    t = np.arange(n) / SR
    gen = rng(15140)
    s = band_noise(n, 1400, 6200, gen) * np.exp(-t / 0.014) * smooth_attack(t, 0.001)
    s += np.sin(TAU * 660 * t) * np.exp(-t / 0.022) * 0.6
    s += np.sin(TAU * 1120 * t + 0.5) * np.exp(-t / 0.01) * 0.25
    return s


# ---- Suzu (wind chime / small bell)
def bell_tone(freq, dur, seed, partials=(1.0, 2.01, 2.76, 5.42, 8.93), amps=(1.0, 0.32, 0.52, 0.24, 0.10), level=1.0, decay_scale=1.0):
    gen = rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    sig = np.zeros(n)
    for i, (ratio, amp) in enumerate(zip(partials, amps)):
        fk = freq * ratio
        if fk > 17000:
            continue
        decays = [1.25, 0.8, 0.62, 0.32, 0.18, 0.12, 0.09, 0.07]
        tau = decay_scale * decays[min(i, len(decays) - 1)] * (880.0 / max(freq, 200.0)) ** 0.32
        env = np.exp(-t / tau) * smooth_attack(t, 0.0012)
        # detuned pair gives gentle shimmering beat
        det = 1.0 + gen.uniform(-0.0015, 0.0015)
        sig += amp * env * (np.sin(TAU * fk * t + gen.uniform(0, TAU)) + 0.35 * np.sin(TAU * fk * det * t + gen.uniform(0, TAU)))
    # glassy tinkle transient
    tink = band_noise(n, 3800, 13000, gen) * np.exp(-t / 0.006) * 0.22
    sig = sig + tink
    sig = highpass(sig, max(180, freq * 0.55), 2)
    sig = lowpass(sig, 14000, 2)
    return sig * level


def suzu_letter(idx, freq):
    # one octave above koto range for little wind chimes
    f = freq * 2.0
    dur = 2.15 - idx * 0.03
    s = bell_tone(f, dur, 16000 + idx, decay_scale=0.86)
    return s


def suzu_special(kind):
    gen = rng(16100 + len(kind))
    if kind == "space":
        # low temple bell / orin-like warm gong
        dur = 2.8
        out = np.zeros(int(dur * SR))
        low = bell_tone(293.66, dur, 16100, partials=(1.0, 2.0, 2.4, 3.9, 5.2, 6.8), amps=(1.0, 0.45, 0.3, 0.22, 0.1, 0.06), decay_scale=1.25)
        add_at(out, low, 0, 1.0)
        add_at(out, bell_tone(587.33, dur, 16101, decay_scale=0.9), int(0.02 * SR), 0.32)
        return out
    if kind == "enter":
        # three ascending tiny bells
        dur = 1.9
        out = np.zeros(int(dur * SR))
        for j, (f, st, g) in enumerate([(1174.66, 0.0, 0.65), (1760.0, 0.09, 0.55), (2349.32, 0.18, 0.5)]):
            add_at(out, bell_tone(f, dur - st, 16110 + j, decay_scale=0.8), int(st * SR), g)
        return out
    if kind == "backspace":
        return bell_tone(2637.0, 0.35, 16120, decay_scale=0.3) * 0.85
    if kind == "modifier":
        return bell_tone(880.0, 0.8, 16130, decay_scale=0.45) * 0.7
    return bell_tone(3135.96, 0.8, 16140, decay_scale=0.55) * 0.8


# ============================================================================= AMBIENCE (stereo 10 s seamless loops)
def smooth_loop(s, cross_ms=900):
    """Equal-power crossfade the tail into the head so the loop wraps seamlessly."""
    n = len(s)
    c = int(SR * cross_ms / 1000.0)
    body = s[: n - c].copy()
    tail = s[n - c:]
    w = np.linspace(0, 1, c)
    # equal power
    body[:c] = tail * np.cos(w * np.pi / 2) + body[:c] * np.sin(w * np.pi / 2)
    return body


def stereo_spread(mono, gen, decorrelate=0.6):
    # create side signal from a gently different filtered copy; keeps mono compatibility
    side = bandpass(noise(len(mono), gen), 120, 6500, 1) * 0.25 + np.roll(mono, int(0.006 * SR)) * 0.6
    L = mono + side * decorrelate
    R = mono - side * decorrelate * 0.65
    return np.stack([L, R], axis=1)


def make_ambience():
    pack = "ambience"
    # --- Rain : steady soft rain hiss + randomly pattering drops
    dur = 10.5
    n = int(dur * SR)
    t = np.arange(n) / SR
    gen = rng(17001)
    # shape noise into rain: pink-ish, emphasize 2-7 kHz soft hiss, low rumble
    white = noise(n, gen)
    rain = bandpass(white, 700, 7800, 1) * 0.5 + bandpass(white, 220, 1200, 1) * 0.25
    lfo = 0.82 + 0.1 * np.sin(TAU * 0.09 * t) + 0.06 * np.sin(TAU * 0.23 * t + 0.6)
    rain *= lfo
    # individual droplets (sparse high pings)
    drops = np.zeros(n)
    for _ in range(190):
        st = int(gen.uniform(0, n - int(0.06 * SR)))
        dn = int(gen.uniform(0.015, 0.045) * SR)
        tt = np.arange(dn) / SR
        f = gen.uniform(1200, 4200)
        g = gen.uniform(0.15, 0.7)
        ping = np.sin(TAU * f * tt) * np.exp(-tt / gen.uniform(0.003, 0.011)) * g
        ping += np.sin(TAU * f * 1.83 * tt) * np.exp(-tt / 0.003) * g * 0.4
        drops[st:st + dn] += ping
    drops = highpass(drops, 700, 2) * 0.35
    rain = rain + drops
    # gentle low room tone
    low = bandpass(white, 40, 180, 1) * 0.12
    mono = rain * 0.5 + low
    mono = smooth_loop(mono, 1100)
    st = stereo_spread(mono, gen, 0.55)
    st = st / (np.max(np.abs(st)) or 1.0) * 0.52
    write_wav(os.path.join(OUT, pack, "rain.wav"), st, channels=2)

    # --- Stream : babbling brook, bubbling + low flow
    gen = rng(17002)
    n = int(dur * SR)
    t = np.arange(n) / SR
    white = noise(n, gen)
    flow = bandpass(white, 350, 4200, 1) * 0.45 + bandpass(white, 140, 700, 1) * 0.3
    lfo = 0.78 + 0.14 * np.sin(TAU * 0.17 * t + 1.2) + 0.07 * np.sin(TAU * 0.41 * t)
    flow *= lfo
    bub = np.zeros(n)
    for _ in range(150):
        st = int(gen.uniform(0, n - int(0.18 * SR)))
        dn = int(gen.uniform(0.03, 0.11) * SR)
        tt = np.arange(dn) / SR
        f0 = gen.uniform(220, 880)
        rise = gen.uniform(0.4, 0.9)
        f = f0 * (1 + rise * (1 - np.exp(-tt / gen.uniform(0.012, 0.03))))
        env = (1 - np.exp(-tt / 0.006)) * np.exp(-tt / gen.uniform(0.012, 0.04))
        g = gen.uniform(0.12, 0.65)
        bub[st:st + dn] += (np.sin(TAU * np.cumsum(f) / SR) + 0.25 * np.sin(2 * TAU * np.cumsum(f) / SR)) * env * g
    bub = highpass(bub, 150, 2) * 0.3
    mono = flow * 0.42 + bub + bandpass(white, 45, 200, 1) * 0.1
    mono = smooth_loop(mono, 1100)
    st = stereo_spread(mono, gen, 0.5)
    st = st / (np.max(np.abs(st)) or 1.0) * 0.5
    write_wav(os.path.join(OUT, pack, "stream.wav"), st, channels=2)

    # --- Wind : slow breathing air, filtered noise through a moving band
    gen = rng(17003)
    white = noise(n, gen)
    # moving bandpass via 3 fixed bands crossfaded with slow LFOs
    layers = []
    for lo, hi, ph, sp in [(160, 900, 0.0, 0.075), (400, 1900, 1.4, 0.11), (900, 3600, 2.6, 0.083)]:
        band = bandpass(white, lo, hi, 1)
        env = 0.5 + 0.45 * np.sin(TAU * sp * t + ph) + 0.18 * np.sin(TAU * sp * 2.3 * t + ph * 1.7)
        layers.append(band * np.maximum(env, 0.05))
    wind = layers[0] * 0.5 + layers[1] * 0.34 + layers[2] * 0.22
    # slow gust swells
    gust = 0.72 + 0.2 * np.sin(TAU * 0.061 * t + 0.5) + 0.08 * np.sin(TAU * 0.13 * t)
    wind *= gust
    mono = wind * 0.6
    mono = smooth_loop(mono, 1400)
    st = stereo_spread(mono, gen, 0.75)
    st = st / (np.max(np.abs(st)) or 1.0) * 0.55
    write_wav(os.path.join(OUT, pack, "wind.wav"), st, channels=2)


# ============================================================================= RUN
def main():
    print("build keyboard packs...")
    build_keyboard("matcha_linear", matcha_press, matcha_release)
    build_keyboard("sakura_clicky", sakura_press, sakura_release)
    build_keyboard("sumi_ink", sumi_press, sumi_release)
    build_keyboard("take_bamboo", take_press, take_release)
    build_keyboard("washi_origami", washi_press, washi_release)
    print("build mouse...")
    build_mouse()
    print("build nature...")
    build_nature("ame_rain", ame_press, ame_release)
    build_nature("kawa_stream", kawa_press, kawa_release)
    build_nature("kaze_wind", kaze_press, kaze_release)
    build_nature("yuki_snow", yuki_press, yuki_release)
    print("build instruments...")
    build_instruments("koto", koto_letter, koto_special)
    build_instruments("shamisen", shamisen_letter, shamisen_special)
    build_instruments("fue", fue_letter, fue_special, peak=0.44)
    build_instruments("taiko", taiko_letter, taiko_special)
    build_instruments("suzu", suzu_letter, suzu_special)
    print("build ambience...")
    make_ambience()
    print("done ->", OUT)


if __name__ == "__main__":
    main()
