#!/usr/bin/env python3
"""Cut the commissioned mascot poses off their white backgrounds.

Keeps enclosed white capsule eyes opaque, removes the white fringe, trims,
and writes @1x / @2x PNG and WebP into Resources/Mascot/.
"""
from __future__ import annotations

import os
from collections import deque

from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "redesign")
DST = os.path.join(ROOT, "Resources", "Mascot")

POSES = {
    "A_idle": 240,
    "A_listen": 240,
    "A_tap": 240,
    "B_stance": 300,
    "B_strike": 300,
    "B_victory": 300,
}


def near_white(rgb, tol=28):
    r, g, b = rgb[:3]
    return r >= 255 - tol and g >= 255 - tol and b >= 255 - tol and abs(r - g) < 18 and abs(g - b) < 18


def flood_background(im: Image.Image, tol=28):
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
        if not near_white(px[x, y], tol):
            continue
        q.append((x + 1, y))
        q.append((x - 1, y))
        q.append((x, y + 1))
        q.append((x, y - 1))
    return seen


def eye_mask(src: Image.Image):
    """White eye blobs: enclosed, compact, and high on the figure.

    Arm gaps, mallet gaps, and backdrop holes are larger, lower, or off to the side.
    """
    w, h = src.size
    sp = src.load()
    bg = flood_background(src)
    seen = [[False] * w for _ in range(h)]
    mask = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if seen[y][x] or bg[y][x] or not near_white(sp[x, y], 36):
                continue
            stack = [(x, y)]
            seen[y][x] = True
            cells = []
            while stack:
                cx, cy = stack.pop()
                cells.append((cx, cy))
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and not bg[ny][nx] and near_white(sp[nx, ny], 36):
                        seen[ny][nx] = True
                        stack.append((nx, ny))
            n = len(cells)
            if not (500 <= n <= 5200):
                continue
            cx = sum(p[0] for p in cells) / n
            cy = sum(p[1] for p in cells) / n
            if cy > h * 0.36 or cx < w * 0.30 or cx > w * 0.72:
                continue
            for px_, py_ in cells:
                mask[py_][px_] = True
    return mask


def restore_enclosed_whites(src: Image.Image, cut: Image.Image) -> Image.Image:
    """rembg often keys the white capsule eyes as background. Put only the eyes back."""
    w, h = src.size
    sp = src.load()
    cp = cut.load()
    mask = eye_mask(src)
    for y in range(h):
        for x in range(w):
            if mask[y][x]:
                sr, sg, sb = sp[x, y][:3]
                cp[x, y] = (sr, sg, sb, 255)
    return cut


def drop_background_white(src: Image.Image, cut: Image.Image) -> Image.Image:
    """Remove white backdrop that rembg kept, including gaps beside the head.

    White pixels inside the face stay, so the capsule eyes remain opaque.
    """
    w, h = src.size
    sp = src.load()
    cp = cut.load()
    mask = eye_mask(src)
    for y in range(h):
        for x in range(w):
            if mask[y][x] or cp[x, y][3] < 8:
                continue
            if near_white(sp[x, y], 24):
                cp[x, y] = (sp[x, y][0], sp[x, y][1], sp[x, y][2], 0)
    return cut


def defringe(im: Image.Image) -> Image.Image:
    """Unmix a white matte from partial-alpha edge pixels and drop leftover halo."""
    im = im.convert("RGBA")
    px = im.load()
    w, h = im.size
    out = im.copy()
    op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if a < 250:
                af = a / 255.0
                # observed = alpha * fg + (1-alpha) * white
                nr = int(max(0, min(255, (r - (1 - af) * 255) / af)))
                ng = int(max(0, min(255, (g - (1 - af) * 255) / af)))
                nb = int(max(0, min(255, (b - (1 - af) * 255) / af)))
                # If the recovered colour is still a pale fringe, fade it out.
                if nr > 232 and ng > 232 and nb > 232 and a < 220:
                    op[x, y] = (nr, ng, nb, 0)
                else:
                    op[x, y] = (nr, ng, nb, a)
            elif r > 245 and g > 245 and b > 245:
                # Solid near-white on the silhouette edge is leftover background.
                edge = False
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + dx, y + dy
                    if xx < 0 or yy < 0 or xx >= w or yy >= h or px[xx, yy][3] < 16:
                        edge = True
                        break
                if edge:
                    op[x, y] = (r, g, b, 0)
    # Soften the alpha edge by one pixel without eating the eyes.
    alpha = out.getchannel("A").filter(ImageFilter.MedianFilter(3))
    out.putalpha(alpha)
    return out


def trim(im: Image.Image, pad=8) -> Image.Image:
    bbox = im.getchannel("A").point(lambda v: 255 if v > 12 else 0).getbbox()
    if not bbox:
        return im
    l, t, r, b = bbox
    l = max(0, l - pad)
    t = max(0, t - pad)
    r = min(im.width, r + pad)
    b = min(im.height, b + pad)
    return im.crop((l, t, r, b))


def fit_h(im: Image.Image, height: int) -> Image.Image:
    width = max(1, round(im.width * height / im.height))
    return im.resize((width, height), Image.Resampling.LANCZOS)


def cut_one(name: str) -> Image.Image:
    src = Image.open(os.path.join(SRC, f"{name}.jpg")).convert("RGB")
    cache = f"/tmp/klaw-export/{name}_rembg.png"
    if os.path.exists(cache):
        cut = Image.open(cache).convert("RGBA")
    else:
        from rembg import remove
        cut = remove(src).convert("RGBA")
        os.makedirs("/tmp/klaw-export", exist_ok=True)
        cut.save(cache)
    cut = restore_enclosed_whites(src, cut)
    cut = drop_background_white(src, cut)
    cut = defringe(cut)
    return trim(cut)


def export_pose(name: str, height: int, im: Image.Image):
    one = fit_h(im, height)
    two = fit_h(im, height * 2)
    one.save(os.path.join(DST, f"{name}.png"), optimize=True)
    two.save(os.path.join(DST, f"{name}@2x.png"), optimize=True)
    one.save(os.path.join(DST, f"{name}.webp"), "WEBP", quality=84, method=6)
    two.save(os.path.join(DST, f"{name}@2x.webp"), "WEBP", quality=84, method=6)


def export_thumb(idle: Image.Image):
    # Head-and-band crop of the idle pose, used as the sound-chip thumbnail.
    head = idle.crop((0, 0, idle.width, int(idle.height * 0.58)))
    bbox = head.getchannel("A").getbbox()
    if bbox:
        head = head.crop(bbox)
    for size, suffix in ((40, ""), (80, "@2x")):
        canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        thumb = head.copy()
        thumb.thumbnail((size - 2, size - 2), Image.Resampling.LANCZOS)
        canvas.paste(thumb, ((size - thumb.width) // 2, (size - thumb.height) // 2), thumb)
        canvas.save(os.path.join(DST, f"thumb{suffix}.png"), optimize=True)
        canvas.save(os.path.join(DST, f"thumb{suffix}.webp"), "WEBP", quality=86, method=6)


def main():
    os.makedirs(DST, exist_ok=True)
    idle = None
    for name, height in POSES.items():
        print("cutting", name, flush=True)
        im = cut_one(name)
        export_pose(name, height, im)
        if name == "A_idle":
            idle = im
        # QA composite on charcoal
        bg = Image.new("RGBA", im.size, (28, 24, 22, 255))
        bg.alpha_composite(im)
        bg.convert("RGB").save(f"/tmp/klaw-export/{name}_matte.jpg", quality=88)
        print(" ", name, im.size)
    export_thumb(idle)
    icon_src = os.path.join(ROOT, "Resources", "AppIcon.iconset", "icon_128x128@2x.png")
    Image.open(icon_src).convert("RGBA").save(os.path.join(DST, "icon.png"), optimize=True)
    print("done")


if __name__ == "__main__":
    main()
