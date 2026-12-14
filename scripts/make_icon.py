#!/usr/bin/env python3
"""Render the Menuline app icon as a 1024x1024 PNG.

Requires Pillow (pip install pillow). Usage:
    python3 scripts/make_icon.py icon.png
Then build Resources/AppIcon.icns with scripts/make_icns.sh icon.png
"""
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

S = 4096          # supersampled canvas
k = S / 1024      # scale factor from 1024 design units


def u(*v):
    return tuple(int(round(x * k)) for x in v)


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(len(a)))


def rrect_mask(box, r):
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).rounded_rectangle(u(*box), radius=int(r * k), fill=255)
    return m


def diag_gradient(c1, c2):
    small = Image.new("RGB", (256, 256))
    px = small.load()
    for y in range(256):
        for x in range(256):
            px[x, y] = lerp(c1, c2, (x + y) / 510)
    return small.resize((S, S), Image.BICUBIC)


canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))

# --- body: Apple-style rounded square on the 1024 grid (824px body, 100px margin) ---
BODY = (100, 100, 924, 924)
body_mask = rrect_mask(BODY, 185)

# soft drop shadow under the body
sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
sh.putalpha(rrect_mask((100, 118, 924, 942), 185).point(lambda v: v * 0.35))
sh = sh.filter(ImageFilter.GaussianBlur(18 * k))
canvas = Image.alpha_composite(canvas, sh)

bg = diag_gradient((99, 102, 241), (14, 165, 233)).convert("RGBA")  # indigo-500 -> sky-500
bg.putalpha(body_mask)
canvas = Image.alpha_composite(canvas, bg)

# top sheen
sheen = Image.new("RGBA", (S, S), (255, 255, 255, 0))
g = Image.new("L", (1, 256))
for y in range(256):
    g.putpixel((0, y), int(max(0, 60 * (1 - y / 140))))
sheen.putalpha(ImageChops.multiply(g.resize((S, S)), body_mask))
canvas = Image.alpha_composite(canvas, sheen)


def layer_shape(box, r, color, blur=0, offset=(0, 0)):
    b = (box[0] + offset[0], box[1] + offset[1], box[2] + offset[0], box[3] + offset[1])
    m = rrect_mask(b, r)
    if blur:
        m = m.filter(ImageFilter.GaussianBlur(blur * k))
    lay = Image.new("RGBA", (S, S), color[:3] + (0,))
    lay.putalpha(m.point(lambda v: int(v * color[3] / 255)))
    return lay


# --- menu bar strip ---
MB = (130, 418, 894, 606)
canvas = Image.alpha_composite(canvas, layer_shape(MB, 50, (15, 23, 42, 70), blur=18, offset=(0, 12)))
canvas = Image.alpha_composite(canvas, layer_shape(MB, 50, (255, 255, 255, 235)))
d = ImageDraw.Draw(canvas)
cy = (MB[1] + MB[3]) / 2

# hidden icons on the left: fading out toward the edge
for i, a in enumerate([60, 110, 170]):
    x0 = MB[0] + 50 + i * 92
    d.rounded_rectangle(u(x0, cy - 32, x0 + 64, cy + 32), radius=int(16 * k), fill=(165, 180, 252, a))

# separator line
sx = MB[0] + 335
d.rounded_rectangle(u(sx, cy - 50, sx + 12, cy + 50), radius=int(6 * k), fill=(148, 163, 184, 255))

# chevron (pointing left = "expand")
cx = sx + 92
w = 22
pts = [(cx + 22, cy - 40), (cx - 18, cy), (cx + 22, cy + 40)]
d.line([u(*p) for p in pts], fill=(79, 70, 229, 255), width=int(w * k), joint="curve")
for p in (pts[0], pts[2]):
    r = w / 2
    d.ellipse(u(p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=(79, 70, 229, 255))

# visible icons on the right
for i in range(3):
    x0 = MB[0] + 500 + i * 84
    d.rounded_rectangle(u(x0, cy - 32, x0 + 64, cy + 32), radius=int(16 * k), fill=(99, 102, 241, 255))

canvas.resize((1024, 1024), Image.LANCZOS).save(sys.argv[1])
