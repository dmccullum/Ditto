#!/usr/bin/env python3
"""Builds the iPhone App Store screenshots (1320 x 2868).

    scripts/app-store-screenshots.py

Inputs:
- docs/app-store/screenshots/raw/NN-name.png: iPhone 18 Pro simulator captures (1206 x 2622).
- docs/app-store/screenshots/bg.png: Undertone background, rendered from
  `DMKit/tools/dmg/palette.py 2F6FE0` (Ditto's DMG recipe) at 1320 x 2868.
- docs/app-store/screenshots/finger.png: a photoreal index finger (generated with ElevenLabs,
  gpt-image-2.5-sunburst, white background cut out) placed where a slide is held.
- Apple's iPhone 18 Pro bezel PNG (Apple Design Resources, Bezel-iPhone-18.dmg). Apple's license
  doesn't allow redistributing it, so it stays outside the repo; set BEZEL to its path or keep it at
  ~/Documents/Design Resources/Apple Bezels/iPhone 18 Pro/.

Writes docs/app-store/screenshots/iphone-6.9/NN-name.png (1320 x 2868) and iphone-6.3/NN-name.png (1206 x 2622).
"""
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "docs/app-store/screenshots"
BEZEL = Path(os.environ.get("BEZEL", Path.home() / "Documents/Design Resources/Apple Bezels/iPhone 18 Pro/iPhone 18 Pro - Black - Portrait.png"))

CANVAS = (1320, 2868)
# App Store Connect slots: 6.9-inch, and "Dynamic Island (medium display)", which takes only
# 1206 x 2622 or 1179 x 2556. The second is the first scaled down by 0.914.
OUTPUTS = [("iphone-6.9", CANVAS), ("iphone-6.3", (1206, 2622))]
SCREEN_ORIGIN = (72, 69)          # top-left of the screen opening in the bezel PNG
CAPTION_TOP = 150
CAPTION_SIZE = 96
CAPTION_LEADING = 112
PHONE_TOP = 520
PHONE_BOTTOM_MARGIN = 90

SLIDES = [
    ("01-library", "Tap a snippet\nto copy it", None),
    ("02-rail", "Slide the rail to\nswitch categories", (1126, 1739)),  # fingertip in screen px (Daniel placed it: canvas 1088,1999)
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


FINGER_TIP = (70, 60)    # contact point (centre of the nail) in finger.png
FINGER_SCALE = 1.25      # finger.png px per canvas px; ~170 px wide on the canvas
FINGER_ANGLE = -7        # degrees clockwise, turned around the nail


def add_finger(out, tip):
    """Lays the finger over the finished phone with its nail on `tip` (canvas px) and a soft shadow."""
    finger = Image.open(SHOTS / "finger.png").convert("RGBA")
    finger = finger.resize((round(finger.width * FINGER_SCALE), round(finger.height * FINGER_SCALE)), Image.LANCZOS)
    x = round(tip[0] - FINGER_TIP[0] * FINGER_SCALE)
    y = round(tip[1] - FINGER_TIP[1] * FINGER_SCALE)
    layer = Image.new("RGBA", out.size, (0, 0, 0, 0))
    layer.paste(finger, (x, y), finger)
    layer = layer.rotate(-FINGER_ANGLE, resample=Image.BICUBIC, center=tip)
    shadow = Image.new("RGBA", out.size, (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 110), (14, 22), layer.getchannel("A"))
    out = Image.alpha_composite(out, shadow.filter(ImageFilter.GaussianBlur(20)))
    return Image.alpha_composite(out, layer)


def screen_mask(bezel):
    """The bezel's screen opening: transparent pixels connected to the screen's center."""
    alpha = bezel.getchannel("A").point(lambda a: 255 if a < 128 else 0)
    ImageDraw.floodfill(alpha, (bezel.width // 2, bezel.height // 2), 128)
    return alpha.point(lambda a: 255 if a == 128 else 0).filter(ImageFilter.GaussianBlur(0.6))


def build(name, caption, touch, bg, bezel, mask):
    screen = Image.open(SHOTS / "raw" / f"{name}.png").convert("RGBA")
    assert screen.size == (1206, 2622), f"{name}: expected 1206x2622, got {screen.size}"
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
    if touch:
        out = add_finger(out, (px + (SCREEN_ORIGIN[0] + touch[0]) * scale, PHONE_TOP + (SCREEN_ORIGIN[1] + touch[1]) * scale))

    d = ImageDraw.Draw(out)
    f = font(CAPTION_SIZE)
    for i, line in enumerate(caption.split("\n")):
        w = d.textlength(line, font=f)
        d.text(((CANVAS[0] - w) / 2, CAPTION_TOP + i * CAPTION_LEADING), line, font=f, fill="white")

    for folder, size in OUTPUTS:
        dest = SHOTS / folder / f"{name}.png"
        dest.parent.mkdir(parents=True, exist_ok=True)
        (out if size == CANVAS else out.resize(size, Image.LANCZOS)).convert("RGB").save(dest)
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
