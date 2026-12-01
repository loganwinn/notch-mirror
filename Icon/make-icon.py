#!/usr/bin/env python3
"""Render Notch Mirror's app icon: a full-bleed volt-blue square (macOS rounds it) with the black notch
growing down into the mirror panel the app shows, holding a mirrored head-and-shoulders and a glass sheen.
Writes Icon/icon-1024.png and Icon/AppIcon.icns. Needs Pillow; iconutil ships with macOS."""
import os, shutil, subprocess
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
S = 4                        # supersample for smooth edges
N = 1024 * S
VOLT = (46, 43, 255)         # Signal palette accent #2E2BFF
BLACK = (10, 10, 14, 255)

def sq(v): return int(v * S)

def vgrad(top, bottom, box=(0, 0, N, N)):
    g = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    x0, y0, x1, y1 = box
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0)
        d.line([(x0, y), (x1, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,))
    return g

# Full bleed tile: macOS 26 applies its own rounded mask.
canvas = vgrad((66, 63, 255), (34, 31, 222))

# Notch + mirror panel as one black shape: the notch hangs from the top edge, then the panel flares out of it.
shape = Image.new("L", (N, N), 0)
d = ImageDraw.Draw(shape)
bh = sq(70)                                          # screen's top bezel, full width
px0, px1, py1, pr = sq(196), sq(828), sq(800), sq(132)  # panel hanging from the bezel
d.rectangle((0, 0, N, bh), fill=255)
d.rounded_rectangle((px0, 0, px1, py1), pr, fill=255)
d.rectangle((px0, 0, px1, pr), fill=255)             # square top corners
fr = sq(52)                                          # concave fillets where the panel leaves the bezel
for x in (px0 - fr, px1):
    d.rectangle((x, bh, x + fr, bh + fr), fill=255)
for cxf in (px0 - fr, px1 + fr):
    d.ellipse((cxf - fr, bh, cxf + fr, bh + 2 * fr), fill=0)
black = Image.new("RGBA", (N, N), BLACK)
canvas.paste(black, (0, 0), shape)

# Mirror pane inside the panel.
mx0, my0, mx1, my1, mr = sq(240), sq(126), sq(784), sq(756), sq(92)
pane_mask = Image.new("L", (N, N), 0)
ImageDraw.Draw(pane_mask).rounded_rectangle((mx0, my0, mx1, my1), mr, fill=255)
pane = vgrad((236, 240, 255), (178, 186, 255), (mx0, my0, mx1, my1))

# Head and shoulders, volt blue.
pd = ImageDraw.Draw(pane)
cx = (mx0 + mx1) // 2
pd.ellipse((cx - sq(104), sq(300), cx + sq(104), sq(508)), fill=VOLT + (255,))
pd.ellipse((cx - sq(230), sq(548), cx + sq(230), sq(980)), fill=VOLT + (255,))

# Glass sheen: two diagonal translucent bands.
sheen = Image.new("RGBA", (N, N), (0, 0, 0, 0))
sd = ImageDraw.Draw(sheen)
for off, w, a in ((sq(0), sq(110), 70), (sq(170), sq(44), 55)):
    x = mx0 + sq(120) + off
    sd.polygon([(x, my0), (x + w, my0), (x + w - sq(420), my1), (x - sq(420), my1)], fill=(255, 255, 255, a))
pane.alpha_composite(sheen)

canvas.paste(pane, (0, 0), pane_mask)

icon = canvas.resize((1024, 1024), Image.LANCZOS)
icon.save(os.path.join(HERE, "icon-1024.png"))

iconset = os.path.join(HERE, "AppIcon.iconset")
os.makedirs(iconset, exist_ok=True)
for px in (16, 32, 128, 256, 512):
    icon.resize((px, px), Image.LANCZOS).save(f"{iconset}/icon_{px}x{px}.png")
    icon.resize((px * 2, px * 2), Image.LANCZOS).save(f"{iconset}/icon_{px}x{px}@2x.png")
subprocess.run(["iconutil", "-c", "icns", iconset, "-o", os.path.join(HERE, "AppIcon.icns")], check=True)
shutil.rmtree(iconset)
print("wrote Icon/icon-1024.png and Icon/AppIcon.icns")
