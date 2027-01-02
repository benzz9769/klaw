#!/usr/bin/env python3
"""Cut the plain glossy keycap off its white background.

The white capsule eyes stay opaque. The result is trimmed and written as
@1x / @2x PNG and WebP for the hero, the chip thumbnail, and the header icon.
"""
from __future__ import annotations

import os
from collections import deque

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "redesign", "keycap_plain.jpg")
DST = os.path.join(ROOT, "Resources", "Mascot")


def luminance(rgb):
    r, g, b = rgb[:3]
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def is_backdrop(rgb, tol=18):
    r, g, b = rgb[:3]
    return r >= 255 - tol and g >= 255 - tol and b >= 255 - tol and max(r, g, b) - min(r, g, b) <= 10


def flood_background(im: Image.Image):
    w, h = im.size
    px = im.load()
    seen = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        q.append((x, 0))
        q.append((x, h - 1))
    for y in range(h):
        q.append((0, y))
        q.append((w - 1, y))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y][x]:
            continue
        seen[y][x] = True
        if not is_backdrop(px[x, y]):
            continue
        q.append((x + 1, y))
        q.append((x - 1, y))
        q.append((x, y + 1))
        q.append((x, y - 1))
    # A pixel is background only when the flood actually crossed a backdrop pixel.
    bg = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if seen[y][x] and is_backdrop(px[x, y]):
                bg[y][x] = True
    return bg


def eye_mask(src: Image.Image, bg):
    """Enclosed near-white blobs on the keycap face are the eyes."""
    w, h = src.size
    px = src.load()
    seen = [[False] * w for _ in range(h)]
    mask = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if seen[y][x] or bg[y][x]:
                continue
            r, g, b = px[x, y][:3]
            if not (r >= 220 and g >= 220 and b >= 220):
                continue
            stack = [(x, y)]
            seen[y][x] = True
            cells = []
            while stack:
                cx, cy = stack.pop()
                cells.append((cx, cy))
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and not bg[ny][nx]:
                        rr, gg, bb = px[nx, ny][:3]
                        if rr >= 220 and gg >= 220 and bb >= 220:
                            seen[ny][nx] = True
                            stack.append((nx, ny))
            if 80 <= len(cells) <= 20000:
                for cx, cy in cells:
                    mask[cy][cx] = True
    return mask


def cutout(src: Image.Image) -> Image.Image:
    src = src.convert("RGB")
    w, h = src.size
    px = src.load()
    bg = flood_background(src)
    eyes = eye_mask(src, bg)

    # Distance from the background, in pixels, for a soft edge.
    dist = [[0 if bg[y][x] else 99 for x in range(w)] for y in range(h)]
    q = deque((x, y) for y in range(h) for x in range(w) if bg[y][x])
    while q:
        x, y = q.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and dist[ny][nx] > dist[y][x] + 1:
                dist[ny][nx] = dist[y][x] + 1
                if dist[ny][nx] < 4:
                    q.append((nx, ny))

    out = Image.new("RGBA", (w, h))
    op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            if eyes[y][x]:
                op[x, y] = (r, g, b, 255)
                continue
            if bg[y][x]:
                op[x, y] = (0, 0, 0, 0)
                continue
            d = dist[y][x]
            if d >= 3:
                op[x, y] = (r, g, b, 255)
                continue
            # Soft edge: fade with distance, and pull leftover white toward the keycap.
            alpha = 90 if d == 1 else 190
            # If the edge pixel is still pale, treat it as fringe and drop it.
            if luminance((r, g, b)) > 210 and d == 1:
                op[x, y] = (0, 0, 0, 0)
                continue
            op[x, y] = (r, g, b, alpha)

    # Drop pale fringe left by the white backdrop, without eating the eyes.
    cleaned = out.copy()
    cp = cleaned.load()
    srcp = out.load()
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = srcp[x, y]
            if a == 0 or eyes[y][x]:
                continue
            if luminance((r, g, b)) < 188:
                continue
            near_clear = False
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if srcp[nx, ny][3] == 0:
                    near_clear = True
                    break
            if near_clear:
                cp[x, y] = (r, g, b, 0)
    return cleaned


def trim(im: Image.Image, pad=8) -> Image.Image:
    alpha = im.getchannel("A")
    bbox = alpha.point(lambda v: 255 if v > 8 else 0).getbbox()
    if not bbox:
        return im
    l, t, r, b = bbox
    l = max(0, l - pad)
    t = max(0, t - pad)
    r = min(im.width, r + pad)
    b = min(im.height, b + pad)
    return im.crop((l, t, r, b))


def fit_height(im: Image.Image, height: int) -> Image.Image:
    if im.height == height:
        return im
    width = max(1, round(im.width * (height / im.height)))
    return im.resize((width, height), Image.Resampling.LANCZOS)


def fit_box(im: Image.Image, box: int) -> Image.Image:
    scale = box / max(im.width, im.height)
    size = (max(1, round(im.width * scale)), max(1, round(im.height * scale)))
    fitted = im.resize(size, Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (box, box), (0, 0, 0, 0))
    canvas.paste(fitted, ((box - fitted.width) // 2, (box - fitted.height) // 2), fitted)
    return canvas


def save_pair(im: Image.Image, stem: str):
    png = os.path.join(DST, stem + ".png")
    webp = os.path.join(DST, stem + ".webp")
    im.save(png, "PNG")
    im.save(webp, "WEBP", quality=90, method=6)


def eye_alpha_ok(im: Image.Image) -> tuple[int, int]:
    px = im.load()
    w, h = im.size
    samples = 0
    weak = 0
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if r >= 230 and g >= 230 and b >= 230 and a > 0:
                samples += 1
                if a < 250:
                    weak += 1
    return samples, weak


def main():
    os.makedirs(DST, exist_ok=True)
    src = Image.open(SRC)
    cut = trim(cutout(src), pad=10)
    # Light blur of alpha only on the outer edge is unnecessary; keep the matte crisp.
    hero = fit_height(cut, 220)
    hero2 = fit_height(cut, 440)
    thumb = fit_box(cut, 32)
    thumb2 = fit_box(cut, 64)
    icon = fit_box(cut, 64)

    save_pair(hero, "keycap")
    save_pair(hero2, "keycap@2x")
    save_pair(thumb, "thumb")
    save_pair(thumb2, "thumb@2x")
    icon.save(os.path.join(DST, "icon.png"), "PNG")

    px = hero2.load()
    eyes = 0
    weak = 0
    min_alpha = 255
    for y in range(int(hero2.height * 0.18), int(hero2.height * 0.48)):
        for x in range(int(hero2.width * 0.28), int(hero2.width * 0.78)):
            r, g, b, a = px[x, y]
            if r >= 230 and g >= 230 and b >= 230 and a > 0:
                eyes += 1
                min_alpha = min(min_alpha, a)
                if a < 250:
                    weak += 1
    print(f"hero {hero.size} hero2 {hero2.size} thumb {thumb.size}")
    print(f"eye samples {eyes}, weak alpha {weak}, min alpha {min_alpha}")
    if eyes < 40 or weak or min_alpha < 250:
        raise SystemExit("white eyes were not kept opaque")


if __name__ == "__main__":
    main()
