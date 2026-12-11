"""
Legt Schrift (Untertitel-Badges, "BUILD YOUR PARK!", Logo) auf die gerenderten Bilder und skaliert auf 1920x1080.

Aufruf: python tools/marketing/overlay.py FRAMES_IN FRAMES_OUT FONT_DIR
        python tools/marketing/overlay.py --thumb IN.png OUT.png FONT_DIR
"""

import math
import os
import sys
from functools import lru_cache

from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1920, 1080
FPS = 30
FONT_DIR = None

YELLOW = ((255, 236, 92), (255, 150, 30))
TEAL = ((120, 240, 220), (40, 170, 230))
NAVY = (22, 40, 92)


def font(size, name="LuckiestGuy-Regular.ttf"):
    return ImageFont.truetype(os.path.join(FONT_DIR, name), size)


def gradient(size, c1, c2):
    w, h = size
    g = Image.new("RGBA", size)
    px = g.load()
    for y in range(h):
        k = y / max(1, h - 1)
        col = tuple(int(c1[i] + (c2[i] - c1[i]) * k) for i in range(3)) + (255,)
        for x in range(w):
            px[x, y] = col
    return g


@lru_cache(maxsize=None)
def title(text, size, colors, stroke=None, shadow=True):
    """Dicke Spiel-Schrift: Farbverlauf, dunkle Kontur, weicher Schatten."""
    f = font(size)
    stroke = stroke or max(6, size // 9)
    pad = stroke * 3 + 20
    bbox = ImageDraw.Draw(Image.new("L", (1, 1))).textbbox((0, 0), text, font=f, stroke_width=stroke)
    w, h = bbox[2] - bbox[0] + pad * 2, bbox[3] - bbox[1] + pad * 2
    ox, oy = pad - bbox[0], pad - bbox[1]
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    if shadow:
        sh = Image.new("L", (w, h), 0)
        ImageDraw.Draw(sh).text((ox + stroke * 0.4, oy + stroke * 0.9), text, font=f, fill=255, stroke_width=stroke)
        sh = sh.filter(ImageFilter.GaussianBlur(stroke * 0.6))
        img.paste((10, 20, 50, 170), (0, 0), sh.point(lambda v: v * 0.7))
    outline = Image.new("L", (w, h), 0)
    ImageDraw.Draw(outline).text((ox, oy), text, font=f, fill=255, stroke_width=stroke)
    img.paste(NAVY + (255,), (0, 0), outline)
    fill = Image.new("L", (w, h), 0)
    ImageDraw.Draw(fill).text((ox, oy), text, font=f, fill=255)
    tb = fill.getbbox()
    grad = gradient((w, tb[3] - tb[1] + 2), *colors)
    gfull = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gfull.paste(grad, (0, tb[1]))
    img.paste(gfull, (0, 0), fill)
    # Glanzlicht oben
    hl = Image.new("L", (w, h), 0)
    ImageDraw.Draw(hl).rectangle((0, tb[1], w, tb[1] + (tb[3] - tb[1]) * 0.32), fill=70)
    hl = Image.composite(hl, Image.new("L", (w, h), 0), fill)
    img.paste((255, 255, 255, 255), (0, 0), hl)
    return img


@lru_cache(maxsize=None)
def badge(text, size=54):
    """Untertitel-Plakette: weisse Schrift auf runder, farbiger Tafel."""
    f = font(size)
    bb = ImageDraw.Draw(Image.new("L", (1, 1))).textbbox((0, 0), text, font=f)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    px, py = 38, 24
    w, h = tw + px * 2 + 24, th + py * 2 + 24
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sh = Image.new("L", (w, h), 0)
    ImageDraw.Draw(sh).rounded_rectangle((12, 18, w - 12, h - 6), radius=h // 2 - 12, fill=150)
    sh = sh.filter(ImageFilter.GaussianBlur(6))
    img.paste((10, 20, 50, 255), (0, 0), sh)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((12, 10, w - 12, h - 14), radius=(h - 24) // 2, fill=(255, 255, 255, 255))
    d.rounded_rectangle((18, 16, w - 18, h - 20), radius=(h - 36) // 2, fill=(255, 128, 40, 255))
    d.text((12 + px - bb[0], 10 + py - bb[1] + 2), text, font=f, fill=(255, 255, 255, 255), stroke_width=3, stroke_fill=NAVY)
    return img


def pop(u, over=1.7):
    if u <= 0:
        return 0.0
    if u >= 1:
        return 1.0
    x = u - 1
    return 1 + (over + 1) * x ** 3 + over * x ** 2


def put(canvas, img, cx, cy, scale=1.0, rot=0.0, alpha=1.0):
    if scale <= 0.01 or alpha <= 0.01:
        return
    w, h = img.size
    im = img.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.LANCZOS)
    if rot:
        im = im.rotate(rot, resample=Image.BICUBIC, expand=True)
    if alpha < 1:
        a = im.getchannel("A").point(lambda v: int(v * alpha))
        im.putalpha(a)
    canvas.alpha_composite(im, (int(cx - im.width / 2), int(cy - im.height / 2)))


# Untertitel: (start, ende, text)
CAPTIONS = [
    (0.6, 4.3, "YOUR EMPTY PLOT..."),
    (6.3, 12.6, "BUILD RIDES, PATHS & SHOPS"),
    (13.8, 19.7, "GUESTS ARRIVE - EARN PARK COINS!"),
]
T1, T2, TLOGO = 23.85, 24.85, 26.15


def draw(canvas, t):
    for (a, b, text) in CAPTIONS:
        if a <= t <= b + 0.3:
            im = badge(text)
            u = (t - a) / 0.35
            s = pop(u, 1.4)
            out = clamp((t - b) / 0.3)
            x = 70 + im.width / 2 - out * (im.width + 120)
            put(canvas, im, x, 110, scale=s)
    if T1 <= t < TLOGO + 0.4:
        out = clamp((t - TLOGO) / 0.3)
        im = title("BUILD YOUR PARK!", 150, YELLOW)
        s = pop((t - T1) / 0.4, 2.0)
        put(canvas, im, W / 2, 190 - out * 500, scale=s, rot=-3)
        if t >= T2:
            im = title("BUILD YOUR TYCOON!", 150, TEAL)
            s = pop((t - T2) / 0.4, 2.0)
            put(canvas, im, W / 2, 375 - out * 700, scale=s, rot=2.5)
    if t >= TLOGO:
        u = t - TLOGO
        breathe = 1 + 0.015 * math.sin(u * 4)
        im1 = title("PARK BUILDER", 120, ((255, 255, 255), (200, 230, 255)))
        im2 = title("TYCOON", 250, YELLOW)
        put(canvas, im1, W / 2, 175, scale=pop(u / 0.4, 2.2) * breathe, rot=-2)
        put(canvas, im2, W / 2, 365, scale=pop((u - 0.15) / 0.45, 2.2) * breathe, rot=-2)
        # Funkel-Sterne
        for i, (sx, sy, ph) in enumerate(((560, 120, 0.0), (1380, 150, 1.3), (470, 380, 2.1), (1470, 420, 0.7), (960, 40, 2.8))):
            k = pop((u - 0.3 - i * 0.08) / 0.3)
            tw = 0.75 + 0.25 * math.sin(u * 6 + ph)
            star(canvas, sx, sy, 34 * k * tw)


def star(canvas, cx, cy, r):
    if r < 1:
        return
    d = ImageDraw.Draw(canvas)
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        rr = r if k % 2 == 0 else r * 0.42
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    d.polygon(pts, fill=(255, 245, 160, 255), outline=NAVY, width=4)


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def process_frames(src, dst):
    os.makedirs(dst, exist_ok=True)
    files = sorted(f for f in os.listdir(src) if f.startswith("f_") and f.endswith(".png"))
    for name in files:
        out = os.path.join(dst, name)
        if os.path.exists(out):
            continue
        idx = int(name[2:6])
        t = idx / FPS
        im = Image.open(os.path.join(src, name)).convert("RGBA")
        if im.size != (W, H):
            im = im.resize((W, H), Image.LANCZOS)
        draw(im, t)
        im.convert("RGB").save(out, compress_level=1)


def thumb(src, dst, centered=False):
    im = Image.open(src).convert("RGBA")
    if im.size != (W, H):
        im = im.resize((W, H), Image.LANCZOS)
    im1 = title("PARK BUILDER", 130, ((255, 255, 255), (200, 230, 255)))
    im2 = title("TYCOON", 270, YELLOW)
    cx = W / 2 if centered else 560
    put(im, im1, cx, 130, rot=-3)
    put(im, im2, cx, 320, rot=-3)
    stars = ((120, 90, 34), (1010, 110, 30), (110, 420, 26), (1000, 430, 34))
    if centered:
        stars = tuple((x + W / 2 - 560, y, r) for (x, y, r) in stars)
    for (sx, sy, r) in stars:
        star(im, sx, sy, r)
    im.convert("RGB").save(dst, quality=95) if dst.lower().endswith(".jpg") else im.convert("RGB").save(dst)


if __name__ == "__main__":
    if sys.argv[1] == "--thumb":
        FONT_DIR = sys.argv[4]
        thumb(sys.argv[2], sys.argv[3], centered=len(sys.argv) > 5 and sys.argv[5] == "center")
    else:
        FONT_DIR = sys.argv[3]
        process_frames(sys.argv[1], sys.argv[2])
