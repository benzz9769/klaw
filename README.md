<h1 align="center">Klaw <span>苔</span></h1>

<p align="center">
  <img src="assets/brand/klaw-icon-master-1024.png" width="180" alt="Klaw app icon, a black keycap with two white eyes">
</p>

<p align="center">
  <strong>A little ritual in every keystroke.</strong><br>
  ASMR keyboard, mouse, nature and instrument sounds for macOS and Windows. Japanese-minimal, 100% on-device and offline.
</p>

<p align="center">
  <a href="https://github.com/benzz9769/klaw/releases/latest/download/Klaw.app.zip"><strong>Download Klaw for macOS</strong></a>
  &nbsp;·&nbsp; <a href="https://github.com/benzz9769/klaw/releases/latest/download/Klaw-win-x64.zip"><strong>Download for Windows</strong></a>
  &nbsp;·&nbsp; <a href="https://benzz9769.github.io/klaw/">Website</a>
  &nbsp;·&nbsp; <a href="README-th.md">ภาษาไทย</a>
</p>

<p align="center">
  <img src="screenshots/01-play.jpg" width="780" alt="Klaw v3.0.0 playing Matcha Linear with Koke the jade forest spirit">
</p>

## v3.2.0

- **16 new sound sets:** five gaming mice with separate left click, right click and scroll; three instrument mice; five premium keyboards; upright piano, nylon guitar and ranad ek. Sources are CC0 or original synthesis. See [Resources/Sounds/CREDITS.md](Resources/Sounds/CREDITS.md).
- **Independent volumes:** keyboard and mouse sliders sit side by side on the main screen.
- **Compact window:** 740 × 500 pt. Existing windows are resized once, then remember the size you choose.
- **Keycap mascot:** a plain glossy black keycap with white capsule eyes. It sits on the Play screen and dips slightly when a key is pressed. Each sound tints the keycap thumbnails.
- **Warm dashboard:** 740 × 500 pt, with the v3.1 charcoal glow, frosted cards, a serif sound title, and a gold Premium badge.
- v3.1 features stay: louder mouse clicks, call quiet, the GitHub Releases updater, and the keycap app icon.

## v3.1.0

- **Louder mouse clicks:** Kumo Click samples are raised with makeup gain and a peak limiter, and Settings has a separate mouse-volume slider.
- **Call quiet:** still on by default. Klaw mutes when another process uses an input device, and when FaceTime or Phone is in a call. It restores sound after the call. Klaw’s own playback does not count as a call.
- **Updates:** Settings has **ตรวจหาอัปเดต**. The app reads GitHub Releases for `benzz9769/klaw`, and a newer `Klaw.app.zip` can be downloaded, installed, and relaunched. See [docs/RELEASING.md](docs/RELEASING.md).
- **App icon:** the approved black keycap icon. Master file: `assets/brand/klaw-icon-master-1024.png`.

Klaw 3.0.0 cannot update itself, because that version never checked GitHub. Install 3.1.0 once by hand; later versions can use the in-app updater.

## Koke Edition · v3.0.0

Klaw is a small macOS app that turns typing into a calm, tactile ritual. **Koke (こけ / 苔)** is its original mascot: a jade keycap forest spirit with a red torii gate, moss, a sprout and a tiny waterfall. The app keeps the quiet washi-paper feel of a Japanese stationery shop while staying fast and unobtrusive on your Mac.

### What’s new in v3.0.0

- **Japanese-minimal redesign** with a warm washi-light default, a sumi-dark mode, 20 per-sound accent palettes and a brand-new Koke app icon.
- **20 voices in five families:** 10 keyboards, 1 mouse layer, 4 nature sounds and 5 musical instruments.
- **Mouse sounds:** `Kumo Click` gives soft left/right clicks and a scroll-wheel tick. Enable it from the Play page, Settings or the cursor card in the library.
- **Live tone shaping:** master volume and a deep-to-bright tone slider drive a native EQ in real time.
- **Ambience loops:** rain (`Ame Rain`), stream (`Kawa Stream`) and wind (`Kaze Wind`) can play underneath your keys with their own volume.
- **Auto-quiet in calls:** when another app starts using the default microphone, Klaw fades out and shows a quiet indicator. Manual mute is always available.
- **Four in-app languages:** Thai, English, Japanese and Simplified Chinese, switchable in Settings without restarting.
- **Smoother pages:** Play, Sounds and Settings slide along a horizontal rail, with wheel and two-finger swipe navigation and gently animated accent colours.
- **Koke comes alive:** the mascot reacts to key presses, previews and sound changes.
- **Always local:** no account, no network calls, no typing history. Klaw only stores your preferences on this Mac.

<p align="center">
  <img src="screenshots/02-sound-library.jpg" width="48%" alt="Klaw sound library with 20 voices">
  <img src="screenshots/03-ambience.jpg" width="48%" alt="Klaw ambience selector with rain, stream and wind">
</p>

## The 20 voices

| Family | Voices |
|---|---|
| Keyboards · 10 | Creamy Thock, Cherry Blue, MX Brown Tactile, Topre Deep, Silent ASMR, Matcha Linear, Sakura Clicky, Sumi Ink, Take Bamboo, Washi Origami |
| Mouse · 1 | Kumo Click (clicks and scroll wheel) |
| Nature · 4 | Ame Rain, Kawa Stream, Kaze Wind, Yuki Snow |
| Instruments · 5 | Koto, Shamisen, Fue, Taiko, Suzu (notes shaped around the Japanese Yo scale: D E G A B) |

Keyboard and mouse samples are WAV 48 kHz mono. Ambience loops are stereo and crossfaded for seamless looping. See [Resources/Sounds/CREDITS.md](Resources/Sounds/CREDITS.md) for exact sources and licenses.

**Sound honesty note:** the nature voices, instruments and ambience loops are original offline procedural synthesis, not recordings of real rain or concert instruments. The original five keyboard packs are unchanged CC0 source samples; the five new keyboards and Kumo Click are derived from CC0 ArahKarya/thock material. Listen and judge the timbre yourself before using them for a release.

## Download and install

**macOS requirements:** macOS 14 Sonoma or later · Apple silicon (M1 or newer) · arm64 build · [Klaw.app.zip](https://github.com/benzz9769/klaw/releases/latest/download/Klaw.app.zip) (21 MB).

1. Download **Klaw.app.zip** and unzip it.
2. Drag **Klaw.app** into **Applications**. Choose Replace if you already have an older version.
3. For the first launch, right-click **Klaw** and choose **Open**. The app is ad-hoc signed but not notarized, so macOS may ask you to confirm via **System Settings → Privacy & Security → Open Anyway**.
4. To hear keys and mouse clicks from other apps, allow Klaw in **System Settings → Privacy & Security → Accessibility** and **Input Monitoring**, then press the refresh button in the app. In-app preview on the Play page works without these permissions.

**Windows requirements:** Windows 10 or 11 · x64 PC · Microsoft Edge WebView2 Runtime (preinstalled on most Windows 10/11 PCs) · [Klaw-win-x64.zip](https://github.com/benzz9769/klaw/releases/latest/download/Klaw-win-x64.zip) (82 MB).

1. Download **Klaw-win-x64.zip** and unzip the whole folder. Keep `Resources` next to `Klaw.exe`.
2. Run **Klaw.exe**. SmartScreen may warn about an unknown publisher because the build is not code-signed: choose **More info → Run anyway**.
3. Klaw looks and behaves like the macOS app (740 × 500 window, 36 voices, separate keyboard/mouse volume, ambience, tone EQ, call quiet, four languages, tray, updates). Windows needs no Accessibility permission; global listening works immediately.
4. To hear keys and mouse clicks inside elevated games or launchers, quit Klaw from the tray and choose **เรียกใช้ในโหมดผู้ดูแลระบบ** (Run as administrator).
5. Closing the window keeps Klaw in the system tray. The tray menu switches voices, toggles listening, starts Klaw with Windows, checks for updates and quits.

Version 3 uses fresh preference keys, so the redesigned interface starts with its own washi-light defaults. You can change the language, sound, theme and volume in Settings at any time.

## Website

The GitHub Pages site at **https://benzz9769.github.io/klaw/** is a Japanese-minimal scrollytelling experience built around a live WebGL 3D MacBook Pro 14-inch M5:

- **Live 3D hero:** a real Sketchfab model rendered locally with **Three.js r188**, studio lighting and pointer-reactive parallax. No Ultramock watermark or flat device images are used on the page.
- **Scroll to turn:** once the story pins, scrolling rotates the laptop through its three feature acts. It starts on the left three-quarter angle with the Sound library on screen, swings right for the dark Tune studio, then makes a full turntable turn and comes back around to Quiet settings. The feature cards and progress rail move with the same scrubbed timeline.
- **Live UI screen:** a custom screen shader crossfades four original Klaw interface textures (Play, Sound library, Tune, Quiet) while the model is moving. The hero has a gentle idle float and pointer parallax.
- **English by default** on first visit, with instant switching to **ไทย / 日本語 / 中文**; the in-model screens remain English product shots. The chosen site language is remembered locally.
- **Built with semantic HTML, Tailwind CSS 3.4, GSAP 3.15 + ScrollTrigger, and Three.js r188**, with self-hosted Inter and Anuphan fonts and local assets only. No CDN or tracking scripts.
- **Resilient:** static transparent WebP posters appear instantly while WebGL loads and stay visible for reduced-motion, no-JavaScript, unsupported-WebGL or model-load-error cases. The scrollytelling cards remain fully readable in those modes.
- Responsive layouts are tested for desktop, tablet and mobile without horizontal overflow.

**3D model:** [MacBook Pro 14-inch M5](https://sketchfab.com/3d-models/macbook-pro-14-inch-m5-652a992f4f244122ae251f9cbb81da1e) by **Apple User (@apple-user)** on Sketchfab, downloaded through the signed-in Sketchfab session. The original 10.7 MB GLB was optimized for the web to a 1.59 MB GLB using WebP textures, quantization and Meshopt compression. Model attribution and licence notes are in [`docs/assets/models/CREDITS.md`](docs/assets/models/CREDITS.md).

Site files live in [`docs/`](docs/). Tailwind source: [`site-src/site.css`](site-src/site.css); 3D stage source: [`site-src/macbook3d.js`](site-src/macbook3d.js); four-language copy: [`docs/assets/i18n.js`](docs/assets/i18n.js).

```bash
# rebuild both the Tailwind stylesheet and bundled Three.js stage
npm install
npm run build:css
npm run build:js
# or: bash scripts/build-site.sh
# local preview
python3 -m http.server 8765 --directory docs
```

## Build the app from source

Requires Xcode Command Line Tools (Swift) and macOS 14+:

```bash
git clone https://github.com/benzz9769/klaw.git
cd klaw
bash scripts/build.sh
open dist/Klaw.app
```

The build script compiles `Sources/main.swift` for arm64, copies `Resources/` including the 20 sound packs and ambience loops, and ad-hoc signs the bundle.

Optional asset tools:

- Regenerate the eight v3 sound sets and ambience loops with `python3 scripts/generate_sounds_v3.py` (Python 3, numpy). It reads the CC0 reference files in `scripts/vendor/arah/`.
- Rebuild the Koke icon from the mascot SVG with `node scripts/make_icon_v3.js` (Playwright Core + Chrome) followed by `python3 scripts/build_iconset_v3.py` (Pillow, macOS `iconutil`).

### Windows build from source

Requires the .NET 8 SDK on Windows 10/11 x64. The port is C# WinForms + WebView2 + NAudio and reuses the shared `Resources/index.html` through a small bridge shim, so both apps stay visually identical.

```powershell
dotnet publish windows/Klaw/Klaw.csproj -c Release -r win-x64 --self-contained true `
  -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true `
  -p:EnableCompressionInSingleFile=true -p:DebugType=none -o dist/win/Klaw-win-x64
dist/win/Klaw-win-x64/Klaw.exe
```

`.github/workflows/build-windows.yml` runs `Klaw.exe --selftest` (asset, WAV decode, mixer/EQ, call-quiet and updater checks) and `Klaw.exe --smoke` (real WebView2 UI, shim, input hooks, preview playback), then packages `dist/Klaw-win-x64.zip`. Dispatch the workflow with `release_tag=v3.2.0` to attach the zip to an existing release without touching `Klaw.app.zip`.

## Project layout

| Path | Purpose |
|---|---|
| `Sources/main.swift` | Native app, menu bar, keyboard/mouse monitors, AVAudioEngine graph, EQ, ambience, auto-quiet |
| `windows/Klaw/` | Native Windows port: WinForms window, WebView2 host and `AppShim.js`, NAudio mixer, input hooks, call quiet, updater, `--selftest` / `--smoke` |
| `.github/workflows/build-windows.yml` | Builds `Klaw-win-x64.zip`, runs the offline self-test and GUI smoke test, uploads the release asset |
| `Resources/index.html` | In-app interface, Koke SVG, 20 themes, Thai/English/Japanese/Chinese copy, WebKit bridge |
| `Resources/Sounds/` | 20 voice folders, `ambience/`, generated `manifest.json`, `CREDITS.md` |
| `assets/brand/klaw-icon-master-1024.png`, `Resources/AppIcon.icns`, `Resources/AppIcon.iconset/` | App icon master and macOS icon set. Rebuild with `python3 scripts/build_icon_v31.py`. |
| `docs/` | Published GitHub Pages site (the only folder served publicly) |
| `docs/assets/models/` | Optimized MacBook Pro 14-inch M5 GLB, screen textures, transparent posters and credits |
| `site-src/site.css` | Tailwind input and custom v3 landing-page design system |
| `site-src/macbook3d.js`, `scripts/build_3d.mjs` | Three.js stage source and esbuild bundler |
| `scripts/` | App build, sound generation, icon pipeline and site build |
| `screenshots/` | Current v3 screenshots used in this README |
| `dist/Klaw.app.zip` | Last published release archive. Rebuild with `bash scripts/package-release.sh` on macOS. |
| `docs/RELEASING.md` | Tag and asset rules the in-app updater expects |

## Credits and licenses

- Klaw code, original UI and Koke artwork: [MIT License](LICENSE) © 2026 benzz9769.
- Sounds: CC0 / original synthesis. Sources, transformations and licenses are documented in [Resources/Sounds/CREDITS.md](Resources/Sounds/CREDITS.md).
- In-app Anuphan font and website Inter font: SIL Open Font License 1.1 (`Resources/Fonts/OFL.txt`, `docs/fonts/Inter-OFL.txt`).
- MacBook Pro 14-inch M5 3D model: by **Apple User (@apple-user)** on [Sketchfab](https://sketchfab.com/3d-models/macbook-pro-14-inch-m5-652a992f4f244122ae251f9cbb81da1e), used and adapted (WebP textures, quantization, Meshopt compression, custom Klaw screen shader) under the model page’s Free Standard licence. See `docs/assets/models/CREDITS.md`.
- Three.js r188 and Meshopt decoder are bundled locally under the MIT Licence (`docs/assets/vendor/THREE-LICENSE.txt`, `docs/assets/vendor/MESHOPT-LICENSE.md`).
- GSAP and ScrollTrigger are bundled locally under GreenSock’s standard “no charge” license; see `docs/assets/vendor/GSAP-README.md` and https://gsap.com/standard-license.
- Tailwind CSS is used as a build tool under the MIT License.

## Links

- Website: https://benzz9769.github.io/klaw/
- Source: https://github.com/benzz9769/klaw
- Releases: https://github.com/benzz9769/klaw/releases
- Issues: https://github.com/benzz9769/klaw/issues
- Thai documentation: [README-th.md](README-th.md)
