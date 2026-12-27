#!/usr/bin/env python3
"""Build AppIcon.iconset + AppIcon.icns from Resources/IconSources/koke-master-1024.png"""
import os, shutil, subprocess
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MASTER = os.path.join(ROOT, "Resources", "IconSources", "koke-master-1024.png")
ICONSET = os.path.join(ROOT, "Resources", "AppIcon.iconset")
ICNS = os.path.join(ROOT, "Resources", "AppIcon.icns")

sizes = {16:"icon_16x16.png",32:"icon_16x16@2x.png",32:"icon_32x32.png",64:"icon_32x32@2x.png",128:"icon_128x128.png",256:"icon_128x128@2x.png",256:"icon_256x256.png",512:"icon_256x256@2x.png",512:"icon_512x512.png",1024:"icon_512x512@2x.png"}
# write the plain sizes distinctly
plan = [(16,"icon_16x16.png"),(32,"icon_16x16@2x.png"),(32,"icon_32x32.png"),(64,"icon_32x32@2x.png"),(128,"icon_128x128.png"),(256,"icon_128x128@2x.png"),(256,"icon_256x256.png"),(512,"icon_256x256@2x.png"),(512,"icon_512x512.png"),(1024,"icon_512x512@2x.png")]
img = Image.open(MASTER).convert("RGBA")
if os.path.isdir(ICONSET):
    shutil.rmtree(ICONSET)
os.makedirs(ICONSET)
for size, name in plan:
    img.resize((size, size), Image.LANCZOS).save(os.path.join(ICONSET, name))
subprocess.run(["iconutil", "-c", "icns", ICONSET, "-o", ICNS], check=True)
print("wrote", ICNS)
