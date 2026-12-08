import json, os, sys
from PIL import Image, ImageDraw, ImageFont
APP = sys.argv[1]
FONT = "/Users/MAC/development/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf"
GREEN, BLACK, WHITE = (0, 166, 81), (17, 17, 17), (255, 255, 255)

def master(n=1024, rounded=False):
    s = 4 * n  # supersample
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if rounded:
        d.rounded_rectangle([0, 0, s - 1, s - 1], radius=int(s * 0.22), fill=GREEN)
    else:
        d.rectangle([0, 0, s, s], fill=GREEN)
    font = ImageFont.truetype(FONT, int(s * 0.62))
    glyph = ""  # local_taxi_rounded, same as the in-app MinnaLogo
    l, t, r, b = d.textbbox((0, 0), glyph, font=font)
    d.text(((s - (r - l)) / 2 - l, (s - (b - t)) / 2 - t + s * 0.01), glyph, font=font, fill=WHITE)
    # brand dot, top-right
    cx, cy, rad = s * 0.80, s * 0.20, s * 0.06
    ring = s * 0.02
    d.ellipse([cx - rad - ring, cy - rad - ring, cx + rad + ring, cy + rad + ring], fill=WHITE)
    d.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=BLACK)
    return img.resize((n, n), Image.LANCZOS)

os.makedirs(f"{APP}/assets/icon", exist_ok=True)
m = master()
m.save(f"{APP}/assets/icon/app_icon.png")

# iOS: square, no alpha (App Store rejects alpha)
ios = f"{APP}/ios/Runner/Assets.xcassets/AppIcon.appiconset"
for e in json.load(open(f"{ios}/Contents.json"))["images"]:
    if "filename" not in e: continue
    px = round(float(e["size"].split("x")[0]) * int(e["scale"][0]))
    m.convert("RGB").resize((px, px), Image.LANCZOS).save(f"{ios}/{e['filename']}")

# Android legacy launcher: rounded tile on transparent
r = master(rounded=True)
for dpi, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
    r.resize((px, px), Image.LANCZOS).save(f"{APP}/android/app/src/main/res/mipmap-{dpi}/ic_launcher.png")
print("ok")
