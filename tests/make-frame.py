#!/usr/bin/python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Draws the rounded corners and the shadow of a workspace as eight small pictures.

They are laid around the plain wallpaper, which is far cheaper to draw than rounding it with a shader.
Run it again after changing the numbers: tests/make-frame.py (needs python-pillow).
"""
import os
from PIL import Image, ImageChops, ImageDraw, ImageFilter

RADIUS = 30      # corner radius of a workspace
MARGIN = 44      # how far the shadow reaches
BLUR = 11
OFFSET = 4       # the shadow sits a little lower
STRENGTH = 0.35
BASE = (0x22, 0x22, 0x26)
SCALE = 4        # drawn larger, then shrunk, for smooth edges
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../package/contents/ui/app/images")

side = 2 * MARGIN + 6 * RADIUS
big = side * SCALE
card = Image.new("L", (big, big), 0)
box = [MARGIN * SCALE, MARGIN * SCALE, (side - MARGIN) * SCALE - 1, (side - MARGIN) * SCALE - 1]
ImageDraw.Draw(card).rounded_rectangle(box, RADIUS * SCALE, fill=255)
shadow = ImageChops.offset(card, 0, OFFSET * SCALE).filter(ImageFilter.GaussianBlur(BLUR * SCALE))
card = card.resize((side, side), Image.LANCZOS)
shadow = shadow.resize((side, side), Image.LANCZOS)

picture = Image.new("RGBA", (side, side))
for y in range(side):
    for x in range(side):
        inside = card.getpixel((x, y)) / 255
        dark = shadow.getpixel((x, y)) / 255 * STRENGTH
        # One pixel wider than the workspace, which is not always on whole pixels.
        in_box = MARGIN - 1 <= x < side - MARGIN + 1 and MARGIN - 1 <= y < side - MARGIN + 1
        near_corner = (x < MARGIN + RADIUS or x >= side - MARGIN - RADIUS) and (y < MARGIN + RADIUS or y >= side - MARGIN - RADIUS)
        if in_box and near_corner:
            # The cut-off corner: the background colour under the shadow, hiding the wallpaper's square corner.
            picture.putpixel((x, y), tuple(round(c * (1 - dark)) for c in BASE) + (round(255 * (1 - inside)),))
        else:
            picture.putpixel((x, y), (0, 0, 0, round(255 * dark)))

corner = MARGIN + RADIUS
middle = side // 2
pieces = {
    "tl": (0, 0, corner, corner), "tr": (side - corner, 0, side, corner),
    "bl": (0, side - corner, corner, side), "br": (side - corner, side - corner, side, side),
    "t": (middle, 0, middle + 1, MARGIN), "b": (middle, side - MARGIN, middle + 1, side),
    "l": (0, middle, MARGIN, middle + 1), "r": (side - MARGIN, middle, side, middle + 1),
}
for name, area in pieces.items():
    picture.crop(area).save(os.path.join(out, f"frame-{name}.png"))
