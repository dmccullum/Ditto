#!/usr/bin/env python3
"""Builds the App Store product page header (3840 x 1646) and search results image (3840 x 2560).

    scripts/app-store-banners.py

Shows the iPhone (in Apple's iPhone 18 Pro bezel) in front of the Mac window, both on the demo
library, under the line "Your snippets on iPhone and Mac". Everything sits inside Apple's art
safe area for each placement; only the background runs to the edges.

Inputs (besides the bezel and font that scripts/app-store-screenshots.py uses):
- docs/app-store/screenshots/raw/01-library.png: iPhone capture (1206 x 2622).
- docs/app-store/screenshots/raw/mac-window.png: the Mac window, `-DittoDemo`, light appearance,
  1330 x 900 pt at 1x, captured with `screencapture -o -l <window id>` (no shadow).
- docs/app-store/screenshots/bg-3840x1646.png, bg-3840x2560.png: bg.undertone rendered at those sizes.

Writes docs/app-store/banners/header-3840x1646.png and search-3840x2560.png (RGB, no alpha).
"""
import importlib.util
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("shots", ROOT / "scripts/app-store-screenshots.py")
shots = importlib.util.module_from_spec(spec); spec.loader.exec_module(shots)
SHOTS = shots.SHOTS
TEXT = "Your snippets on iPhone and Mac"

# name, canvas, art safe area (x, y, w, h) from App Store Connect's creative asset specifications
ASSETS = [
    ("header-3840x1646", (3840, 1646), (1097, 493, 1646, 661)),
    ("search-3840x2560", (3840, 2560), (836, 765, 2168, 1030)),
]


def phone_image():
    bezel = Image.open(shots.BEZEL).convert("RGBA")
    mask = shots.screen_mask(bezel)
    screen = Image.open(SHOTS / "raw/01-library.png").convert("RGBA")
    phone = Image.new("RGBA", bezel.size, (0, 0, 0, 0))
    phone.paste(screen, shots.SCREEN_ORIGIN)
    phone.putalpha(Image.composite(phone.getchannel("A"), Image.new("L", bezel.size, 0), mask.point(lambda a: 255 if a else 0)))
    return Image.alpha_composite(phone, bezel)


def shadowed(out, img, pos, blur, offset, alpha):
    sh = Image.new("RGBA", out.size, (0, 0, 0, 0))
    sh.paste((0, 0, 0, alpha), (pos[0], pos[1] + offset), img.getchannel("A"))
    out = Image.alpha_composite(out, sh.filter(ImageFilter.GaussianBlur(blur)))
    out.alpha_composite(img, pos)
    return out


def build(name, canvas, safe, phone, mac):
    sx, sy, sw, sh = safe
    text_size = round(sh * 0.125)
    gap = round(sh * 0.07)
    avail_h = sh - text_size * 1.2 - gap
    # Mac window at height M; phone 0.95 M tall overlapping its right edge, 8% below its bottom.
    pr = phone.width / phone.height
    mr = mac.width / mac.height
    m_h = min(avail_h / 1.08, sw / (mr + 0.45 * 0.95 * pr))
    p_h = 0.95 * m_h
    mac_s = mac.resize((round(m_h * mr), round(m_h)), Image.LANCZOS)
    ph_s = phone.resize((round(p_h * pr), round(p_h)), Image.LANCZOS)
    group_w = mac_s.width + 0.45 * ph_s.width
    gx = round(sx + (sw - group_w) / 2)
    gy = round(sy + text_size * 1.2 + gap)
    out = Image.open(SHOTS / f"bg-{canvas[0]}x{canvas[1]}.png").convert("RGBA")
    assert out.size == canvas
    out = shadowed(out, mac_s, (gx, gy), m_h * 0.04, round(m_h * 0.02), 80)
    px = round(gx + mac_s.width - 0.55 * ph_s.width)
    py = round(gy + 1.08 * m_h - p_h)
    out = shadowed(out, ph_s, (px, py), m_h * 0.04, round(m_h * 0.025), 110)
    d = ImageDraw.Draw(out)
    f = shots.font(text_size)
    w = d.textlength(TEXT, font=f)
    d.text((sx + (sw - w) / 2, sy), TEXT, font=f, fill="white")
    dest = ROOT / "docs/app-store/banners" / f"{name}.png"
    dest.parent.mkdir(parents=True, exist_ok=True)
    out.convert("RGB").save(dest)
    print(dest)


def main():
    phone = phone_image()
    mac = Image.open(SHOTS / "raw/mac-window.png").convert("RGBA")
    for name, canvas, safe in ASSETS:
        build(name, canvas, safe, phone, mac)


if __name__ == "__main__":
    main()
