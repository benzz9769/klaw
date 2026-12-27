<h1 align="center">Klaw <span>苔</span></h1>

<p align="center">
  <img src="Resources/IconSources/koke-master-1024.png" width="180" alt="Koke, the jade keycap forest spirit of Klaw">
</p>

<p align="center">
  <strong>A little ritual in every keystroke.</strong><br>
  ASMR keyboard, mouse, nature and instrument sounds for macOS. Japanese-minimal, 100% on-device and offline.
</p>

<p align="center">
  <a href="https://github.com/benzz9769/klaw/releases/latest/download/Klaw.app.zip"><strong>Download Klaw v3.0.0 for macOS</strong></a>
  &nbsp;·&nbsp; <a href="https://benzz9769.github.io/klaw/">Website</a>
  &nbsp;·&nbsp; <a href="README-th.md">ภาษาไทย</a>
</p>

<p align="center">
  <img src="screenshots/01-play.jpg" width="780" alt="Klaw v3.0.0 playing Matcha Linear with Koke the jade forest spirit">
</p>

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

**Requirements:** macOS 14 Sonoma or later · Apple silicon (M1 or newer) · arm64 build · Windows is not available.

1. Download [`Klaw.app.zip`](https://github.com/benzz9769/klaw/releases/latest/download/Klaw.app.zip) (v3.0.0, about 18 MB) and unzip it.
2. Drag **Klaw.app** into **Applications**. Choose Replace if you already have an older version.
3. For the first launch, right-click **Klaw** and choose **Open**. The app is ad-hoc signed but not notarized, so macOS may ask you to confirm via **System Settings → Privacy & Security → Open Anyway**.
4. To hear keys and mouse clicks from other apps, allow Klaw in **System Settings → Privacy & Security → Accessibility** and **Input Monitoring**, then press the refresh button in the app. In-app preview on the Play page works without these permissions.

Version 3 uses fresh preference keys, so the redesigned interface starts with its own washi-light defaults. You can change the language, sound, theme and volume in Settings at any time.

## Website

The GitHub Pages site at **https://benzz9769.github.io/klaw/** has been rebuilt for v3.0.0:

- Japanese-minimal dark design (`#09090b`, jade and vermilion accents, Koke artwork, Japanese typographic details).
- **English by default** on first visit, with instant switching to **ไทย / 日本語 / 中文**. The chosen language is remembered locally.
- Apple-style scrollytelling: a hero MacBook Pro 14" rendered in **Ultramock** on a dark emerald studio gradient, then a pinned MacBook whose screen crossfades through three rendered Klaw scenes (Sound library, Tune, Quiet settings) while feature cards slide in from the sides, followed by a free-download CTA and a short install guide.
- The four MacBook images are WebP files in `docs/images/ultramock/`, exported from the Ultramock editor using Klaw's own interface screens. They are **Ultramock Free-plan exports**, so the visible “Made with ultramock.io” watermark is kept in the images. See [`docs/images/ultramock/CREDITS.md`](docs/images/ultramock/CREDITS.md) for the license note.
- Built with semantic HTML, **Tailwind CSS 3.4**, **GSAP 3.15 + ScrollTrigger**, self-hosted Inter and Anuphan fonts, and local assets only. No CDN or tracking scripts.
- Responsive layouts tested for desktop, tablet and mobile. `prefers-reduced-motion` shows a static, fully readable version with all three feature descriptions.

Site files live in [`docs/`](docs/). The Tailwind source is [`site-src/site.css`](site-src/site.css); copy lives in [`docs/assets/i18n.js`](docs/assets/i18n.js).

```bash
# rebuild the Tailwind stylesheet after editing docs/ or site-src/site.css
bash scripts/build-site.sh
# or run a local preview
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

## Project layout

| Path | Purpose |
|---|---|
| `Sources/main.swift` | Native app, menu bar, keyboard/mouse monitors, AVAudioEngine graph, EQ, ambience, auto-quiet |
| `Resources/index.html` | In-app interface, Koke SVG, 20 themes, Thai/English/Japanese/Chinese copy, WebKit bridge |
| `Resources/Sounds/` | 20 voice folders, `ambience/`, generated `manifest.json`, `CREDITS.md` |
| `Resources/AppIcon.icns`, `Resources/IconSources/` | Koke app icon and master artwork |
| `docs/` | Published GitHub Pages site (the only folder served publicly) |
| `docs/images/ultramock/` | Four 1920×1440 WebP MacBook renders exported from Ultramock (free plan, watermark retained) |
| `site-src/site.css` | Tailwind input and custom v3 landing-page design system |
| `scripts/` | App build, sound generation, icon pipeline and site build |
| `screenshots/` | Current v3 screenshots used in this README |
| `dist/Klaw.app.zip` | Release archive matching the v3.0.0 release |

## Credits and licenses

- Klaw code, original UI and Koke artwork: [MIT License](LICENSE) © 2026 benzz9769.
- Sounds: CC0 / original synthesis. Sources, transformations and licenses are documented in [Resources/Sounds/CREDITS.md](Resources/Sounds/CREDITS.md).
- In-app Anuphan font and website Inter font: SIL Open Font License 1.1 (`Resources/Fonts/OFL.txt`, `docs/fonts/Inter-OFL.txt`).
- MacBook renders: exported from [Ultramock](https://www.ultramock.io/editor) on the Free plan (watermark retained); see `docs/images/ultramock/CREDITS.md`. Ultramock and its device renders remain subject to Ultramock’s terms.
- GSAP and ScrollTrigger are bundled locally under GreenSock’s standard “no charge” license; see `docs/assets/vendor/GSAP-README.md` and https://gsap.com/standard-license.
- Tailwind CSS is used as a build tool under the MIT License.

## Links

- Website: https://benzz9769.github.io/klaw/
- Source: https://github.com/benzz9769/klaw
- Releases: https://github.com/benzz9769/klaw/releases
- Issues: https://github.com/benzz9769/klaw/issues
- Thai documentation: [README-th.md](README-th.md)
