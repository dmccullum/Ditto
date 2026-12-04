#!/usr/bin/env python3
"""Builds the iPhone App Store screenshots (1320 x 2868).

    scripts/app-store-screenshots.py

Inputs:
- docs/app-store/screenshots/raw/NN-name.png: iPhone 18 Pro simulator captures (1206 x 2622).
- docs/app-store/screenshots/bg.png: Undertone background, rendered from
  `DMKit/tools/dmg/palette.py 2F6FE0` (Ditto's DMG recipe) at 1320 x 2868.
- Apple's iPhone 18 Pro bezel PNG (Apple Design Resources, Bezel-iPhone-18.dmg). Apple's license
  doesn't allow redistributing it, so it stays outside the repo; set BEZEL to its path or keep it at
  ~/Documents/Design Resources/Apple Bezels/iPhone 18 Pro/.

Writes docs/app-store/screenshots/iphone-6.9/NN-name.png.
"""
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "docs/app-store/screenshots"
BEZEL = Path(os.environ.get("BEZEL", Path.home() / "Documents/Design Resources/Apple Bezels/iPhone 18 Pro/iPhone 18 Pro - Black - Portrait.png"))

CANVAS = (1320, 2868)
SCREEN_ORIGIN = (72, 69)          # top-left of the screen opening in the bezel PNG
CAPTION_TOP = 150
CAPTION_SIZE = 96
CAPTION_LEADING = 112
PHONE_TOP = 520
PHONE_BOTTOM_MARGIN = 90

SLIDES = [
    ("01-library", "Tap a snippet\nto copy it", None),
    ("02-rail", "Slide the rail to\nswitch categories", (1015, 1745)),  # touch point in screen px (centre of the magnified tile)
    ("03-search", "Search every snippet's\ntitle and text", None),
    ("04-category", "Give each category\na color and icon", None),
    ("05-sync", "Syncs with Ditto\non your Mac", None),
    ("06-widgets", "Copy from Home\nScreen widgets", None),
]


def font(size):
    f = ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", size)
    try:
        f.set_variation_by_name("Semibold")
    except Exception:
        pass
    return f


def touch_indicator(screen, center):
    """Apple-style touch: a translucent white circle with a light rim and soft shadow."""
    r = 66
    layer = Image.new("RGBA", screen.size, (0, 0, 0, 0))
    shadow = Image.new("RGBA", screen.size, (0, 0, 0, 0))
    cx, cy = center
    ImageDraw.Draw(shadow).ellipse((cx - r, cy - r + 6, cx + r, cy + r + 6), fill=(0, 0, 0, 70))
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))
    d = ImageDraw.Draw(layer)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(255, 255, 255, 95), outline=(60, 60, 67, 150), width=5)
    return Image.alpha_composite(Image.alpha_composite(screen, shadow), layer)


def screen_mask(bezel):
    """The bezel's screen opening: transparent pixels connected to the screen's center."""
    alpha = bezel.getchannel("A").point(lambda a: 255 if a < 128 else 0)
    ImageDraw.floodfill(alpha, (bezel.width // 2, bezel.height // 2), 128)
    return alpha.point(lambda a: 255 if a == 128 else 0).filter(ImageFilter.GaussianBlur(0.6))


def build(name, caption, touch, bg, bezel, mask):
    screen = Image.open(SHOTS / "raw" / f"{name}.png").convert("RGBA")
    assert screen.size == (1206, 2622), f"{name}: expected 1206x2622, got {screen.size}"
    if touch:
        screen = touch_indicator(screen, touch)

    phone = Image.new("RGBA", bezel.size, (0, 0, 0, 0))
    phone.paste(screen, SCREEN_ORIGIN)
    phone.putalpha(Image.composite(phone.getchannel("A"), Image.new("L", bezel.size, 0), mask.point(lambda a: 255 if a else 0)))
    phone = Image.alpha_composite(phone, bezel)

    height = CANVAS[1] - PHONE_TOP - PHONE_BOTTOM_MARGIN
    scale = height / bezel.height
    phone = phone.resize((round(bezel.width * scale), height), Image.LANCZOS)

    out = bg.copy()
    shadow = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    px = (CANVAS[0] - phone.width) // 2
    shadow.paste((0, 0, 0, 90), (px, PHONE_TOP + 24), phone.getchannel("A"))
    out = Image.alpha_composite(out, shadow.filter(ImageFilter.GaussianBlur(40)))
    out.alpha_composite(phone, (px, PHONE_TOP))

    d = ImageDraw.Draw(out)
    f = font(CAPTION_SIZE)
    for i, line in enumerate(caption.split("\n")):
        w = d.textlength(line, font=f)
        d.text(((CANVAS[0] - w) / 2, CAPTION_TOP + i * CAPTION_LEADING), line, font=f, fill="white")

    dest = SHOTS / "iphone-6.9" / f"{name}.png"
    dest.parent.mkdir(parents=True, exist_ok=True)
    out.convert("RGB").save(dest)
    print(dest)


def main():
    bg = Image.open(SHOTS / "bg.png").convert("RGBA")
    assert bg.size == CANVAS
    bezel = Image.open(BEZEL).convert("RGBA")
    mask = screen_mask(bezel)
    for name, caption, touch in SLIDES:
        build(name, caption, touch, bg, bezel, mask)


if __name__ == "__main__":
    main()
