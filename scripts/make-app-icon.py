#!/usr/bin/env python3
"""Draws Genko's app icon (design A: a patch of manuscript paper with a text
cursor) and writes every size the macOS asset catalog needs.

Run it from the repository root after changing the design:

    python3 scripts/make-app-icon.py

It needs Pillow. The PNGs it writes are committed, so CI doesn't run this.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path("App/Assets.xcassets/AppIcon.appiconset")
CANVAS = 1024
# Apple's macOS icon grid: an 824 pt body centered on a 1024 pt canvas.
BODY = 824
ORIGIN = (CANVAS - BODY) // 2
RADIUS = 185

PAPER_TOP = (255, 255, 255)
PAPER_BOTTOM = (238, 235, 228)
EDGE = (216, 211, 202)
GRID = (224, 74, 47)
CARET = (22, 24, 28)


def draw(scale: int) -> Image.Image:
    """The icon at CANVAS * scale pixels, to be scaled down for smooth edges."""
    size = CANVAS * scale
    s = lambda v: round(v * scale)
    icon = Image.new("RGBA", (size, size), (0, 0, 0, 0))

    # A soft shadow under the body, as macOS icons have.
    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (s(ORIGIN), s(ORIGIN + 12), s(ORIGIN + BODY), s(ORIGIN + BODY + 12)),
        radius=s(RADIUS), fill=(0, 0, 0, 70))
    icon.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(s(14))))

    # The paper: a white-to-cream vertical gradient, clipped to the rounded body.
    gradient = Image.new("RGBA", (size, size))
    gd = ImageDraw.Draw(gradient)
    for y in range(size):
        t = min(max((y - s(ORIGIN)) / s(BODY), 0), 1)
        color = tuple(round(a + (b - a) * t) for a, b in zip(PAPER_TOP, PAPER_BOTTOM)) + (255,)
        gd.line((0, y, size, y), fill=color)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (s(ORIGIN), s(ORIGIN), s(ORIGIN + BODY), s(ORIGIN + BODY)), radius=s(RADIUS), fill=255)
    icon.paste(gradient, (0, 0), mask)

    d = ImageDraw.Draw(icon)
    d.rounded_rectangle((s(ORIGIN), s(ORIGIN), s(ORIGIN + BODY), s(ORIGIN + BODY)),
                        radius=s(RADIUS), outline=EDGE, width=s(4))

    # A 3 x 3 patch of manuscript squares.
    unit = BODY / 112  # the design was drawn on a 112-unit body
    grid_origin = ORIGIN + 18 * unit
    grid_size = 76 * unit
    cell = grid_size / 3
    line = s(16)
    d.rounded_rectangle((s(grid_origin), s(grid_origin), s(grid_origin + grid_size), s(grid_origin + grid_size)),
                        radius=s(14), outline=GRID, width=line)
    for i in (1, 2):
        x = grid_origin + cell * i
        d.line((s(x), s(grid_origin), s(x), s(grid_origin + grid_size)), fill=GRID, width=line)
        d.line((s(grid_origin), s(x), s(grid_origin + grid_size), s(x)), fill=GRID, width=line)

    # The text cursor in the middle square's right half.
    caret_w, caret_h = 4 * unit * 1.4, 30 * unit
    cx = grid_origin + cell * 1.5 + cell * 0.18
    cy = grid_origin + cell * 1.5
    d.rounded_rectangle((s(cx - caret_w / 2), s(cy - caret_h / 2), s(cx + caret_w / 2), s(cy + caret_h / 2)),
                        radius=s(caret_w / 2), fill=CARET)
    return icon


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    master = draw(2).resize((CANVAS, CANVAS), Image.LANCZOS)
    images = []
    for points in (16, 32, 128, 256, 512):
        for factor in (1, 2):
            pixels = points * factor
            name = f"icon_{points}x{points}{'@2x' if factor == 2 else ''}.png"
            master.resize((pixels, pixels), Image.LANCZOS).save(OUT / name)
            images.append(
                f'    {{ "filename" : "{name}", "idiom" : "mac", "scale" : "{factor}x", "size" : "{points}x{points}" }}')
    (OUT / "Contents.json").write_text(
        '{\n  "images" : [\n' + ",\n".join(images) + '\n  ],\n  "info" : { "author" : "xcode", "version" : 1 }\n}\n')
    (OUT.parent / "Contents.json").write_text('{\n  "info" : { "author" : "xcode", "version" : 1 }\n}\n')


if __name__ == "__main__":
    main()
