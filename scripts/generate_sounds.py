import numpy as np, wave, os, json, random

SR = 44100

def env(n, attack=0.002, decay=0.04):
    t = np.arange(n) / SR
    a = np.minimum(t / max(attack,1e-5), 1.0)
    d = np.exp(-t / max(decay, 0.005))
    return a * d

def noise(n):
    return np.random.uniform(-1, 1, n)

def tone(n, freq, sweep=0.0):
    t = np.arange(n) / SR
    f = freq * (1.0 + sweep * t)
    return np.sin(2 * np.pi * f * t)

def click(n, freq, decay, noise_amt=0.15, sweep=-0.3, harmonics=0.3):
    s = tone(n, freq, sweep) + harmonics * tone(n, freq*2.01, sweep*0.5)
    s = s / (1.0 + harmonics)
    s = s * env(n, attack=0.001, decay=decay) + noise(n) * noise_amt * env(n, attack=0.0005, decay=decay*0.4)
    mx = np.max(np.abs(s)) or 1.0
    return s / mx

def normalize(s, peak=0.85):
    mx = np.max(np.abs(s)) or 1.0
    return s * (peak / mx)

def make_sound(freq, decay, noise_amt, sweep, harmonics, dur, lp=0.3, peak=0.8):
    n = int(SR * dur)
    s = click(n, freq, decay, noise_amt, sweep, harmonics)
    a = lp
    out = np.copy(s)
    for i in range(1, len(out)):
        out[i] = a * out[i] + (1-a) * out[i-1]
    return normalize(out, peak)

def save_wav(path, s):
    s = np.clip(s, -1, 1)
    data = (s * 32767).astype(np.int16)
    with wave.open(path, 'w') as wf:
        wf.setnchannels(1); wf.setsampwidth(2); wf.setframerate(SR)
        wf.writeframes(data.tobytes())

PACKS = {
    "soft_cloud": {
        "base": dict(freq=520, decay=0.028, noise_amt=0.22, sweep=-0.4, harmonics=0.15, lp=0.25, peak=0.72, dur=0.07),
        "space": dict(freq=220, decay=0.045, noise_amt=0.25, sweep=-0.2, harmonics=0.2, lp=0.18, peak=0.68, dur=0.11),
        "enter": dict(freq=320, decay=0.055, noise_amt=0.18, sweep=-0.5, harmonics=0.35, lp=0.22, peak=0.75, dur=0.13),
        "backspace": dict(freq=380, decay=0.035, noise_amt=0.20, sweep=-0.6, harmonics=0.25, lp=0.28, peak=0.70, dur=0.09),
        "modifier": dict(freq=260, decay=0.04, noise_amt=0.12, sweep=-0.2, harmonics=0.2, lp=0.2, peak=0.55, dur=0.09),
        "punct": dict(freq=600, decay=0.025, noise_amt=0.18, sweep=-0.5, harmonics=0.2, lp=0.3, peak=0.70, dur=0.07),
    },
    "velvet": {
        "base": dict(freq=280, decay=0.040, noise_amt=0.18, sweep=-0.25, harmonics=0.45, lp=0.18, peak=0.75, dur=0.085),
        "space": dict(freq=140, decay=0.060, noise_amt=0.22, sweep=-0.15, harmonics=0.5, lp=0.12, peak=0.72, dur=0.14),
        "enter": dict(freq=200, decay=0.070, noise_amt=0.15, sweep=-0.35, harmonics=0.55, lp=0.16, peak=0.78, dur=0.16),
        "backspace": dict(freq=240, decay=0.045, noise_amt=0.18, sweep=-0.4, harmonics=0.4, lp=0.2, peak=0.72, dur=0.10),
        "modifier": dict(freq=160, decay=0.050, noise_amt=0.10, sweep=-0.15, harmonics=0.4, lp=0.15, peak=0.58, dur=0.10),
        "punct": dict(freq=340, decay=0.035, noise_amt=0.16, sweep=-0.35, harmonics=0.4, lp=0.22, peak=0.72, dur=0.08),
    },
    "crystal_rain": {
        "base": dict(freq=1200, decay=0.022, noise_amt=0.10, sweep=-0.6, harmonics=0.10, lp=0.45, peak=0.68, dur=0.06),
        "space": dict(freq=520, decay=0.040, noise_amt=0.14, sweep=-0.3, harmonics=0.15, lp=0.30, peak=0.65, dur=0.10),
        "enter": dict(freq=780, decay=0.050, noise_amt=0.10, sweep=-0.5, harmonics=0.2, lp=0.35, peak=0.72, dur=0.12),
        "backspace": dict(freq=900, decay=0.028, noise_amt=0.12, sweep=-0.7, harmonics=0.12, lp=0.4, peak=0.66, dur=0.075),
        "modifier": dict(freq=640, decay=0.035, noise_amt=0.08, sweep=-0.25, harmonics=0.12, lp=0.32, peak=0.52, dur=0.08),
        "punct": dict(freq=1400, decay=0.018, noise_amt=0.10, sweep=-0.7, harmonics=0.08, lp=0.5, peak=0.65, dur=0.055),
    },
    "deep_night": {
        "base": dict(freq=180, decay=0.050, noise_amt=0.12, sweep=-0.15, harmonics=0.35, lp=0.12, peak=0.70, dur=0.09),
        "space": dict(freq=100, decay=0.075, noise_amt=0.18, sweep=-0.1, harmonics=0.4, lp=0.09, peak=0.68, dur=0.16),
        "enter": dict(freq=140, decay=0.085, noise_amt=0.10, sweep=-0.25, harmonics=0.45, lp=0.10, peak=0.74, dur=0.18),
        "backspace": dict(freq=160, decay=0.055, noise_amt=0.14, sweep=-0.3, harmonics=0.35, lp=0.14, peak=0.68, dur=0.11),
        "modifier": dict(freq=110, decay=0.060, noise_amt=0.08, sweep=-0.1, harmonics=0.3, lp=0.10, peak=0.50, dur=0.11),
        "punct": dict(freq=220, decay=0.040, noise_amt=0.12, sweep=-0.25, harmonics=0.3, lp=0.15, peak=0.66, dur=0.085),
    },
}

def synth(p):
    return make_sound(p['freq'], p['decay'], p['noise_amt'], p['sweep'], p['harmonics'], p['dur'], p['lp'], p['peak'])

random.seed(42); np.random.seed(42)
out_root = os.environ.get('OUT', 'Resources/Sounds')
manifest = {}
for pack_name, defs in PACKS.items():
    pdir = os.path.join(out_root, pack_name)
    os.makedirs(pdir, exist_ok=True)
    files = {}
    letter_files = []
    for i in range(6):
        p = defs['base'].copy()
        p['freq'] = p['freq'] * (0.88 + i*0.06) * (0.98 + random.random()*0.04)
        p['decay'] = p['decay'] * (0.9 + random.random()*0.25)
        p['dur'] = p['dur'] * (0.92 + random.random()*0.18)
        p['noise_amt'] = p['noise_amt'] * (0.85 + random.random()*0.3)
        s = synth(p)
        fn = f'letter_{i+1}.wav'
        save_wav(os.path.join(pdir, fn), s)
        letter_files.append(fn)
    files['letter'] = letter_files
    for key in ['space','enter','backspace','modifier','punct']:
        s = synth(defs[key].copy())
        fn = f'{key}.wav'
        save_wav(os.path.join(pdir, fn), s)
        files[key] = [fn]
    manifest[pack_name] = files
    print('ok', pack_name)
with open(os.path.join(out_root, 'manifest.json'), 'w') as f:
    json.dump(manifest, f, indent=2)
print('manifest written')
