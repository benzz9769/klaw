import os, json, subprocess, shutil, random, math
from pathlib import Path

# Source audio repos (clone these first; see Resources/Sounds/CREDITS.md for URLs)
SRC = Path(os.environ.get('KLAW_SOUND_SRC', '/tmp/klaw-src'))
# Output into this repo's Resources/Sounds
ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get('KLAW_SOUND_OUT', str(ROOT / 'Resources' / 'Sounds')))
random.seed(42)

def run(cmd):
    r = subprocess.run(cmd, shell=True, capture_output=True, text=True)
    if r.returncode != 0:
        print('ERR', cmd[:200])
        print(r.stderr[-400:])
    return r.returncode == 0

def ensure(p): os.makedirs(p, exist_ok=True)

def ff(src, dst, trim_start=0, trim_dur=None, vol=1.0, afade_in=0.002, afade_out=0.015, rate=48000, pitch=1.0):
    """Convert to wav 48k mono 16-bit with trim/normalize-lite/edge fades."""
    filters = []
    if trim_start > 0:
        # handled via -ss
        pass
    if pitch != 1.0:
        # use asetrate+aresample for pitch shift
        filters.append(f"asetrate={int(rate*pitch)},aresample={rate}")
    filters.append(f"volume={vol}")
    filters.append(f"afade=t=in:st=0:d={afade_in}")
    # fade out needs duration; we'll apply after trim
    af = ','.join(filters)
    ss = f"-ss {trim_start}" if trim_start > 0 else ""
    t = f"-t {trim_dur}" if trim_dur else ""
    cmd = f"/opt/homebrew/bin/ffmpeg -y {ss} -i {shquote(str(src))} {t} -af {shquote(af + f',afade=t=out:st=0:d={afade_out}') if False else af} -ar {rate} -ac 1 -sample_fmt s16 {shquote(str(dst))}"
    # simpler: do in two pass? no. do single pass.
    # Better build filter
    return cmd

def shquote(s): return "'" + s.replace("'","'\\''") + "'"

def convert(src, dst, ss=0, dur=None, vol=1.0, pitch=1.0, fade_out=0.01, rate=48000):
    ensure(Path(dst).parent)
    af = []
    if pitch != 1.0:
        af.append(f"asetrate={int(rate*pitch)},aresample={rate},atempo=1.0")
        # atempo 1.0 noop but keeps chain valid; actually asetrate changes speed+pitch, then resample fixes rate
        af = [f"asetrate={int(rate*pitch)},aresample={rate}"]
    af.append(f"volume={vol}")
    af.append("afade=t=in:st=0:d=0.002")
    if dur:
        af.append(f"afade=t=out:st={max(0,dur-fade_out)}:d={fade_out}")
    afs = ','.join(af)
    ss_s = f"-ss {ss}" if ss>0 else ""
    t_s = f"-t {dur}" if dur else ""
    cmd = f"/opt/homebrew/bin/ffmpeg -y {ss_s} -i {shquote(str(src))} {t_s} -af {shquote(afs)} -ar {rate} -ac 1 -sample_fmt s16 {shquote(str(dst))} 2>/dev/null"
    return run(cmd)

def normalize_wav(path, target_db=-18.0):
    # measure loudness roughly via rms
    cmd = f"/opt/homebrew/bin/ffmpeg -i {shquote(str(path))} -af volumedetect -f null - 2>&1 | grep max_volume"
    r = subprocess.run(cmd, shell=True, capture_output=True, text=True)
    # parse "max_volume: -12.3 dB"
    import re
    m = re.search(r'max_volume:\s*([-\d.]+)\s*dB', r.stdout + r.stderr)
    if m:
        maxv = float(m.group(1))
        if maxv < -50: return # silent
        gain = target_db - maxv
        gain = max(-20, min(20, gain))
        tmp = str(path) + '.tmp.wav'
        run(f"/opt/homebrew/bin/ffmpeg -y -i {shquote(str(path))} -af {shquote(f'volume={gain}dB')} -ar 48000 -ac 1 -sample_fmt s16 {shquote(tmp)} 2>/dev/null")
        if os.path.exists(tmp) and os.path.getsize(tmp) > 1000:
            shutil.move(tmp, path)
    # else leave

def make_variations(src, dst_dir, base_name, count=5, dur=0.12, ss=0, base_vol=1.0, fade_out=0.012, pitch_range=(0.96,1.06)):
    ensure(dst_dir)
    outs = []
    for i in range(count):
        pitch = pitch_range[0] + (pitch_range[1]-pitch_range[0]) * (i/(max(1,count-1)))
        vol = base_vol * (0.96 + 0.08 * ((i % 3)/2))
        name = f"{base_name}_{i+1}.wav"
        dst = os.path.join(dst_dir, name)
        ok = convert(src, dst, ss=ss, dur=dur, vol=vol, pitch=pitch, fade_out=fade_out)
        if ok:
            outs.append(name)
    return outs

def copy_one(src, dst, ss=0, dur=None, vol=1.0, pitch=1.0, fade_out=0.012):
    ok = convert(src, dst, ss=ss, dur=dur, vol=vol, pitch=pitch, fade_out=fade_out)
    return ok

packs_manifest = {}

# ---------- Pack 1: creamy_thock (ArahKarya/thock, CC0) ----------
pack = 'creamy_thock'
pdir = OUT/pack
if pdir.exists(): shutil.rmtree(pdir)
ensure(pdir)
base = SRC/'thock/src-tauri/sounds/thock'
files = {}
files['letter_press'] = make_variations(base/'key_press.wav', pdir, 'letter_press', 6, dur=0.11, base_vol=1.0, pitch_range=(0.94,1.06))
files['letter_release'] = make_variations(base/'key_release.wav', pdir, 'letter_release', 6, dur=0.08, base_vol=0.85, pitch_range=(0.95,1.05))
copy_one(base/'space_press.wav', pdir/'space_press.wav', dur=0.16, vol=1.0, fade_out=0.02)
copy_one(base/'space_release.wav', pdir/'space_release.wav', dur=0.10, vol=0.8, fade_out=0.015)
copy_one(base/'enter_press.wav', pdir/'enter_press.wav', dur=0.18, vol=1.0, fade_out=0.02)
copy_one(base/'enter_release.wav', pdir/'enter_release.wav', dur=0.10, vol=0.8, fade_out=0.015)
copy_one(base/'backspace_press.wav', pdir/'backspace_press.wav', dur=0.13, vol=1.0, fade_out=0.015)
# no dedicated backspace release in thock, reuse key_release variant
copy_one(base/'key_release.wav', pdir/'backspace_release.wav', dur=0.08, vol=0.8, pitch=0.97)
copy_one(base/'modifier_press.wav', pdir/'modifier_press.wav', dur=0.10, vol=0.85, fade_out=0.015)
copy_one(base/'key_release.wav', pdir/'modifier_release.wav', dur=0.07, vol=0.7, pitch=0.92)
# punct use key press/release pitched
copy_one(base/'key_press.wav', pdir/'punct_press.wav', dur=0.10, vol=0.95, pitch=1.08, fade_out=0.012)
copy_one(base/'key_release.wav', pdir/'punct_release.wav', dur=0.07, vol=0.75, pitch=1.05, fade_out=0.01)
for k in ['space_press','space_release','enter_press','enter_release','backspace_press','backspace_release','modifier_press','modifier_release','punct_press','punct_release']:
    files[k] = [k+'.wav']
packs_manifest[pack] = files
print('pack1 done')

# ---------- Pack 2: cherry_blue (keyslam mx-blue, CC0) ----------
pack = 'cherry_blue'
pdir = OUT/pack
if pdir.exists(): shutil.rmtree(pdir)
ensure(pdir)
base = SRC/'keyslam-packs/examples/mx-blue'
files = {}
# letters: use medium 1-6
lp=[]
for i in range(1,7):
    name=f'letter_press_{i}.wav'
    copy_one(base/f'key-medium-{i}.wav', pdir/name, dur=0.12, vol=1.0, fade_out=0.012)
    lp.append(name)
files['letter_press']=lp
# releases: up 1-6
lr=[]
for i in range(1,7):
    name=f'letter_release_{i}.wav'
    copy_one(base/f'up-{i}.wav', pdir/name, dur=0.09, vol=0.82, fade_out=0.012)
    lr.append(name)
files['letter_release']=lr
# space: wide-soft/medium
copy_one(base/'wide-soft-1.wav', pdir/'space_press.wav', dur=0.18, vol=1.0)
copy_one(base/'wide-soft-2.wav', pdir/'space_release.wav', dur=0.12, vol=0.8)
# enter: wide-hard/slam
copy_one(base/'wide-slam-1.wav', pdir/'enter_press.wav', dur=0.20, vol=1.0)
copy_one(base/'wide-hard-1.wav', pdir/'enter_release.wav', dur=0.12, vol=0.8)
# backspace
copy_one(base/'key-hard-2.wav', pdir/'backspace_press.wav', dur=0.13, vol=1.0)
copy_one(base/'up-2.wav', pdir/'backspace_release.wav', dur=0.09, vol=0.8)
# modifier
copy_one(base/'key-soft-2.wav', pdir/'modifier_press.wav', dur=0.11, vol=0.82)
copy_one(base/'up-3.wav', pdir/'modifier_release.wav', dur=0.08, vol=0.72)
# punct
copy_one(base/'key-hard-4.wav', pdir/'punct_press.wav', dur=0.11, vol=0.95)
copy_one(base/'up-4.wav', pdir/'punct_release.wav', dur=0.08, vol=0.75)
for k in ['space_press','space_release','enter_press','enter_release','backspace_press','backspace_release','modifier_press','modifier_release','punct_press','punct_release']:
    files[k]=[k+'.wav']
packs_manifest[pack]=files
print('pack2 done')

# ---------- Pack 3: brown_tactile (clatterbox tactile CC0 + ArahKarya tactile CC0) ----------
pack='brown_tactile'
pdir=OUT/pack
if pdir.exists(): shutil.rmtree(pdir)
ensure(pdir)
cb = SRC/'clatterbox/src-tauri/resources/packs/tactile'
at = SRC/'thock/src-tauri/sounds/tactile'
files={}
lp=[]
for i in range(1,7):
    name=f'letter_press_{i}.wav'
    src = cb/f'down-{i:02d}.mp3'
    copy_one(src, pdir/name, dur=0.11, vol=1.0, fade_out=0.012)
    lp.append(name)
files['letter_press']=lp
lr=[]
for i in range(1,5):
    name=f'letter_release_{i}.wav'
    # clatterbox has only up-01; make variations
    copy_one(cb/'up-01.mp3', pdir/name, dur=0.09, vol=0.8, pitch=0.96 + i*0.03, fade_out=0.012)
    lr.append(name)
# add ArahKarya tactile release as extra
copy_one(at/'key_release.wav', pdir/'letter_release_5.wav', dur=0.08, vol=0.8)
copy_one(at/'key_release.wav', pdir/'letter_release_6.wav', dur=0.08, vol=0.78, pitch=1.04)
lr += ['letter_release_5.wav','letter_release_6.wav']
files['letter_release']=lr
copy_one(cb/'enter-down-01.mp3', pdir/'enter_press.wav', dur=0.20, vol=1.0)
copy_one(at/'enter_release.wav', pdir/'enter_release.wav', dur=0.10, vol=0.8)
copy_one(cb/'backspace-down-01.mp3', pdir/'backspace_press.wav', dur=0.14, vol=1.0)
copy_one(at/'key_release.wav', pdir/'backspace_release.wav', dur=0.08, vol=0.78, pitch=0.95)
# space from ArahKarya tactile
copy_one(at/'space_press.wav', pdir/'space_press.wav', dur=0.16, vol=1.0)
copy_one(at/'space_release.wav', pdir/'space_release.wav', dur=0.10, vol=0.8)
copy_one(at/'modifier_press.wav', pdir/'modifier_press.wav', dur=0.10, vol=0.85)
copy_one(at/'key_release.wav', pdir/'modifier_release.wav', dur=0.07, vol=0.7, pitch=0.92)
copy_one(at/'key_press.wav', pdir/'punct_press.wav', dur=0.10, vol=0.95, pitch=1.06)
copy_one(at/'key_release.wav', pdir/'punct_release.wav', dur=0.07, vol=0.75, pitch=1.04)
for k in ['space_press','space_release','enter_press','enter_release','backspace_press','backspace_release','modifier_press','modifier_release','punct_press','punct_release']:
    files[k]=[k+'.wav']
packs_manifest[pack]=files
print('pack3 done')

# ---------- Pack 4: topre_depth (ArahKarya heavy, CC0) ----------
pack='topre_depth'
pdir=OUT/pack
if pdir.exists(): shutil.rmtree(pdir)
ensure(pdir)
base = SRC/'thock/src-tauri/sounds/heavy'
files={}
files['letter_press']=make_variations(base/'key_press.wav', pdir, 'letter_press', 6, dur=0.13, base_vol=1.0, pitch_range=(0.93,1.05))
files['letter_release']=make_variations(base/'key_release.wav', pdir, 'letter_release', 6, dur=0.09, base_vol=0.82, pitch_range=(0.94,1.04))
copy_one(base/'space_press.wav', pdir/'space_press.wav', dur=0.18, vol=1.0)
copy_one(base/'space_release.wav', pdir/'space_release.wav', dur=0.11, vol=0.8)
copy_one(base/'enter_press.wav', pdir/'enter_press.wav', dur=0.20, vol=1.0)
copy_one(base/'enter_release.wav', pdir/'enter_release.wav', dur=0.11, vol=0.8)
copy_one(base/'backspace_press.wav', pdir/'backspace_press.wav', dur=0.14, vol=1.0)
copy_one(base/'key_release.wav', pdir/'backspace_release.wav', dur=0.09, vol=0.78, pitch=0.96)
copy_one(base/'modifier_press.wav', pdir/'modifier_press.wav', dur=0.11, vol=0.85)
copy_one(base/'key_release.wav', pdir/'modifier_release.wav', dur=0.08, vol=0.7, pitch=0.9)
copy_one(base/'key_press.wav', pdir/'punct_press.wav', dur=0.11, vol=0.95, pitch=1.07)
copy_one(base/'key_release.wav', pdir/'punct_release.wav', dur=0.08, vol=0.75, pitch=1.04)
for k in ['space_press','space_release','enter_press','enter_release','backspace_press','backspace_release','modifier_press','modifier_release','punct_press','punct_release']:
    files[k]=[k+'.wav']
packs_manifest[pack]=files
print('pack4 done')

# ---------- Pack 5: silent_cream (ArahKarya silent, CC0) ----------
pack='silent_cream'
pdir=OUT/pack
if pdir.exists(): shutil.rmtree(pdir)
ensure(pdir)
base = SRC/'thock/src-tauri/sounds/silent'
files={}
files['letter_press']=make_variations(base/'key_press.wav', pdir, 'letter_press', 6, dur=0.09, base_vol=1.0, pitch_range=(0.95,1.06))
files['letter_release']=make_variations(base/'key_release.wav', pdir, 'letter_release', 6, dur=0.07, base_vol=0.78, pitch_range=(0.96,1.05))
copy_one(base/'space_press.wav', pdir/'space_press.wav', dur=0.14, vol=1.0)
copy_one(base/'space_release.wav', pdir/'space_release.wav', dur=0.09, vol=0.78)
copy_one(base/'enter_press.wav', pdir/'enter_press.wav', dur=0.16, vol=1.0)
copy_one(base/'enter_release.wav', pdir/'enter_release.wav', dur=0.09, vol=0.78)
copy_one(base/'backspace_press.wav', pdir/'backspace_press.wav', dur=0.12, vol=1.0)
copy_one(base/'key_release.wav', pdir/'backspace_release.wav', dur=0.07, vol=0.75, pitch=0.96)
copy_one(base/'modifier_press.wav', pdir/'modifier_press.wav', dur=0.09, vol=0.82)
copy_one(base/'key_release.wav', pdir/'modifier_release.wav', dur=0.06, vol=0.68, pitch=0.92)
copy_one(base/'key_press.wav', pdir/'punct_press.wav', dur=0.09, vol=0.95, pitch=1.07)
copy_one(base/'key_release.wav', pdir/'punct_release.wav', dur=0.06, vol=0.72, pitch=1.05)
for k in ['space_press','space_release','enter_press','enter_release','backspace_press','backspace_release','modifier_press','modifier_release','punct_press','punct_release']:
    files[k]=[k+'.wav']
packs_manifest[pack]=files
print('pack5 done')

# write manifest
with open(OUT/'manifest.json','w') as f: json.dump(packs_manifest, f, indent=2)
print('manifest written')

# remove old packs
for old in ['soft_cloud','velvet','crystal_rain','deep_night']:
    d = OUT/old
    if d.exists():
        shutil.rmtree(d)
        print('removed', old)
