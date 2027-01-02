#!/usr/bin/env python3
"""Clean the approved v3.1 keycap icon and export macOS + website sizes.

The source JPG has white corners outside the rounded square. This script
makes that exterior transparent, writes a 1024 PNG master, and rebuilds
the AppIcon set plus site/README logo sizes. It does not redraw the art.
"""
from __future__ import annotations

import os
import shutil
import struct
import subprocess
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "assets", "brand", "klaw-icon-source.jpg")
MASTER = os.path.join(ROOT, "assets", "brand", "klaw-icon-master-1024.png")
ICONSET = os.path.join(ROOT, "Resources", "AppIcon.iconset")
ICNS = os.path.join(ROOT, "Resources", "AppIcon.icns")
LEGACY_MASTER = os.path.join(ROOT, "Resources", "IconSources", "koke-master-1024.png")

# Existing Klaw icons are nearly full-bleed rounded squares with transparent
# corners (about 960/1024 of content). Keep that convention rather than
# shrinking to the 824/1024 macOS template, so Dock size stays consistent.
ICONSET_PLAN = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png"),
]

ICNS_TYPES = [
    (b"icp4", 16),
    (b"icp5", 32),
    (b"icp6", 64),
    (b"ic07", 128),
    (b"ic08", 256),
    (b"ic09", 512),
    (b"ic10", 1024),
    (b"ic11", 32),
    (b"ic12", 64),
    (b"ic13", 256),
    (b"ic14", 512),
]


def flood_background(rgb: np.ndarray) -> np.ndarray:
    """True where a pixel is connected to the image border through near-white."""
    h, w = rgb.shape[:2]
    mn = rgb.min(axis=2)
    mx = rgb.max(axis=2)
    # White / light-gray JPEG fringe outside the rounded square.
    candidate = (mn >= 232) & ((mx - mn) <= 18)
    seen = np.zeros((h, w), dtype=bool)
    stack = []
    for x in range(w):
        stack.append((0, x))
        stack.append((h - 1, x))
    for y in range(h):
        stack.append((y, 0))
        stack.append((y, w - 1))
    while stack:
        y, x = stack.pop()
        if y < 0 or y >= h or x < 0 or x >= w or seen[y, x] or not candidate[y, x]:
            continue
        seen[y, x] = True
        stack.extend(((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)))
    return seen


def clean_icon(src: Image.Image) -> Image.Image:
    rgb = np.asarray(src.convert("RGB"), dtype=np.float32)
    bg = flood_background(rgb.astype(np.uint8))
    # Soft edge: pixels next to the exterior that still carry white fringe.
    exterior = bg.copy()
    # Grow one pixel into the fringe so anti-aliased edge samples are included.
    grown = exterior.copy()
    grown[1:, :] |= exterior[:-1, :]
    grown[:-1, :] |= exterior[1:, :]
    grown[:, 1:] |= exterior[:, :-1]
    grown[:, :-1] |= exterior[:, 1:]

    mn = rgb.min(axis=2)
    # Alpha from darkness relative to white. Interior stays fully opaque.
    alpha = np.ones(rgb.shape[:2], dtype=np.float32)
    alpha[bg] = 0.0
    fringe = grown & ~bg
    # 255 -> 0 alpha, 210 -> ~1. Smooth the JPEG edge without eating the body.
    fringe_alpha = np.clip((248.0 - mn) / 36.0, 0.0, 1.0)
    alpha[fringe] = np.minimum(alpha[fringe], fringe_alpha[fringe])

    # Recover foreground colour that was blended against white.
    a = np.clip(alpha, 1e-4, 1.0)[..., None]
    recovered = (rgb - (1.0 - a) * 255.0) / a
    recovered = np.clip(recovered, 0.0, 255.0)
    out = np.zeros((rgb.shape[0], rgb.shape[1], 4), dtype=np.uint8)
    out[..., :3] = np.where(alpha[..., None] > 0.02, recovered, 0).astype(np.uint8)
    out[..., 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
    # Fully transparent pixels should be black, not leftover white.
    out[out[..., 3] == 0] = 0
    return Image.fromarray(out, "RGBA")


def resize(im: Image.Image, size: int) -> Image.Image:
    return im.resize((size, size), Image.Resampling.LANCZOS)


def write_icns(path: str, master: Image.Image) -> None:
    chunks = []
    for tag, size in ICNS_TYPES:
        png_path = os.path.join("/tmp", f"klaw-icns-{size}-{tag.decode()}.png")
        resize(master, size).save(png_path, format="PNG")
        with open(png_path, "rb") as f:
            data = f.read()
        chunks.append(tag + struct.pack(">I", len(data) + 8) + data)
    body = b"".join(chunks)
    with open(path, "wb") as f:
        f.write(b"icns" + struct.pack(">I", len(body) + 8) + body)


def write_ico(path: str, master: Image.Image) -> None:
    sizes = [16, 32, 48, 64]
    images = [resize(master, s) for s in sizes]
    images[-1].save(path, format="ICO", sizes=[(s, s) for s in sizes])


def main() -> int:
    if not os.path.exists(SOURCE):
        print("missing source", SOURCE, file=sys.stderr)
        return 1
    os.makedirs(os.path.dirname(MASTER), exist_ok=True)
    cleaned = clean_icon(Image.open(SOURCE))
    if cleaned.size != (1024, 1024):
        cleaned = cleaned.resize((1024, 1024), Image.Resampling.LANCZOS)
    cleaned.save(MASTER, format="PNG")
    os.makedirs(os.path.dirname(LEGACY_MASTER), exist_ok=True)
    cleaned.save(LEGACY_MASTER, format="PNG")

    if os.path.isdir(ICONSET):
        shutil.rmtree(ICONSET)
    os.makedirs(ICONSET)
    for size, name in ICONSET_PLAN:
        resize(cleaned, size).save(os.path.join(ICONSET, name), format="PNG")

    if shutil.which("iconutil"):
        subprocess.run(["iconutil", "-c", "icns", ICONSET, "-o", ICNS], check=True)
    else:
        write_icns(ICNS, cleaned)

    os.makedirs(os.path.join(ROOT, "docs", "images"), exist_ok=True)
    exports = {
        os.path.join(ROOT, "docs", "images", "favicon-16.png"): 16,
        os.path.join(ROOT, "docs", "images", "favicon-32.png"): 32,
        os.path.join(ROOT, "docs", "images", "apple-touch-icon.png"): 180,
        os.path.join(ROOT, "docs", "images", "icon-256.png"): 256,
        os.path.join(ROOT, "docs", "images", "icon-512.png"): 512,
        os.path.join(ROOT, "docs", "images", "koke-256.png"): 256,
        os.path.join(ROOT, "docs", "images", "koke-512.png"): 512,
        os.path.join(ROOT, "docs", "images", "klaw-icon-256.png"): 256,
        os.path.join(ROOT, "screenshots", "05-icon.png"): 512,
    }
    for path, size in exports.items():
        resize(cleaned, size).save(path, format="PNG")
    write_ico(os.path.join(ROOT, "docs", "favicon.ico"), cleaned)

    # Replace the small logo on the Open Graph card; leave the Koke artwork.
    og_path = os.path.join(ROOT, "docs", "images", "og-image.png")
    if os.path.exists(og_path):
        og = Image.open(og_path).convert("RGBA")
        logo = resize(cleaned, 52)
        # Cover the previous cream mark, then paste the new icon.
        cover = Image.new("RGBA", (58, 58), (0, 0, 0, 0))
        og.paste(cover, (60, 50))
        og.alpha_composite(logo, (63, 53))
        og.convert("RGB").save(og_path, format="PNG")

    alpha = np.asarray(cleaned.split()[-1])
    print("master", MASTER, cleaned.size, "corner_alpha", int(alpha[0, 0]), "center_alpha", int(alpha[512, 512]))
    print("opaque bbox", Image.fromarray(alpha).point(lambda p: 255 if p > 10 else 0).getbbox())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
