#!/usr/bin/env python3
"""Draws every Lobby Ledger brand image from code.

One mark, one palette. The mark is The Lobby's arch: a pointed Persian arch
standing on a plinth, with three rising ledger bars inside it and a small
coral spark. Everything is drawn as geometry (no source photo), at 3x-4x and
downsampled with LANCZOS, so every size stays crisp.

Outputs, relative to the project root:
  brand/icon-master.png                       1024x1024  master artwork
  assets/app_icon.png                         1024x1024  in-app brand mark
  assets/splash_logo.png                      1024x1024  transparent mark
  android/.../drawable-nodpi/splash_logo.png  1152x1152  Android 12 splash icon
  android/.../mipmap-*/ic_launcher.png        48..192    legacy launcher icons
  android/.../mipmap-*/ic_launcher_foreground.png  108..432 adaptive foreground
  docs/lobby-ledger-hero.png                  1440x2800  phone mockup

Usage:  python3 scripts/make_icons.py [--only icons|hero]
Requires Pillow (with libraqm for the Persian text in the hero image).
"""

from __future__ import annotations

import argparse
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")

# The palette from lib/src/theme/theme.dart.
INK = (4, 6, 10)
INK_SOFT = (10, 14, 22)
SURFACE = (16, 21, 31)
SURFACE_HIGH = (24, 32, 49)
OUTLINE = (37, 48, 70)
TEXT_PRIMARY = (248, 244, 234)
TEXT_SECONDARY = (169, 178, 195)
TEXT_MUTED = (108, 118, 136)
GOLD = (247, 194, 107)
GOLD_DEEP = (224, 142, 43)
GOLD_LIGHT = (255, 231, 189)
CORAL = (255, 122, 89)
ROSE = (244, 114, 182)
MINT = (62, 224, 161)
VIOLET = (167, 139, 250)


def _rgb(c):
    return tuple(int(v) for v in c[:3])


def _rgba(c, a=255):
    return (int(c[0]), int(c[1]), int(c[2]), int(a))


def _mix(c1, c2, t):
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(3))


def _hex(code):
    code = code.lstrip("#")
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4))


# ------------------------------------------------------------------ geometry

def cubic_points(p0, p1, p2, p3, n=56):
    pts = []
    for i in range(n + 1):
        t = i / n
        u = 1.0 - t
        x = u * u * u * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t * t * t * p3[0]
        y = u * u * u * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t * t * t * p3[1]
        pts.append((x, y))
    return pts


def bezier_quad(p0, p1, p2, n=40):
    pts = []
    for i in range(n + 1):
        t = i / n
        u = 1.0 - t
        pts.append((u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0],
                    u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1]))
    return pts


def star4(cx, cy, r_out, r_in):
    """Eight points making a four-point spark centred on (cx, cy)."""
    pts = []
    for i in range(8):
        ang = math.pi / 4 * i - math.pi / 2
        r = r_out if i % 2 == 0 else r_in
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    return pts


def squircle_alpha(size, n=5.0, inset=0.0, ss=2):
    """L-mode squircle mask: |x|^n + |y|^n <= 1, antialiased by supersampling."""
    big = size * ss
    yy, xx = np.mgrid[0:big, 0:big].astype(np.float32)
    cx = (big - 1) / 2.0
    ax = (big / 2.0) * (1.0 - inset)
    nx = np.abs((xx - cx) / ax)
    ny = np.abs((yy - cx) / ax)
    inside = (nx ** n + ny ** n) <= 1.0
    arr = (inside.astype(np.uint8) * 255)
    return Image.fromarray(arr, "L").resize((size, size), Image.LANCZOS)


# ------------------------------------------------------------------- drawing

def _mask(size):
    return Image.new("L", (size, size), 0)


def _stroke(draw, pts, width, fill=255):
    """Round-capped, round-jointed polyline drawn as stamped discs so the
    curve has no joint seams."""
    w = max(2, int(round(width)))
    r = w / 2.0
    step = max(0.75, w * 0.18)
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        dist = math.hypot(x1 - x0, y1 - y0)
        n = max(1, int(math.ceil(dist / step)))
        for k in range(n + 1):
            t = k / n
            cx = x0 + (x1 - x0) * t
            cy = y0 + (y1 - y0) * t
            draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=fill)


def _rrect(draw, x0, y0, x1, y1, radius, fill=255):
    draw.rounded_rectangle((x0, y0, x1, y1), radius=radius, fill=fill)


def mark_masks(S):
    """The mark drawn in a 0..1 unit square scaled to S.

    Returns (main_mask, spark_mask). The arch, plinth and bars land in
    main_mask; the coral spark gets its own mask.
    """
    main = _mask(S)
    d = ImageDraw.Draw(main)
    w = 0.052 * S

    # Legs and the pointed arch shoulders.
    left_leg = [(0.290 * S, 0.756 * S), (0.290 * S, 0.452 * S)]
    right_leg = [(0.710 * S, 0.756 * S), (0.710 * S, 0.452 * S)]
    left_shoulder = cubic_points(
        (0.290 * S, 0.452 * S), (0.290 * S, 0.330 * S), (0.405 * S, 0.250 * S), (0.500 * S, 0.216 * S)
    )
    right_shoulder = cubic_points(
        (0.710 * S, 0.452 * S), (0.710 * S, 0.330 * S), (0.595 * S, 0.250 * S), (0.500 * S, 0.216 * S)
    )
    for pts in (left_leg, left_shoulder, right_leg, right_shoulder):
        _stroke(d, pts, w)

    # Plinth: the ledger's base slab.
    _rrect(d, 0.205 * S, 0.744 * S, 0.795 * S, 0.800 * S, 0.028 * S)

    # Three rising bars on the plinth.
    bar_w = 0.068 * S
    base_y = 0.744 * S
    for cx, top in ((0.408, 0.582), (0.500, 0.500), (0.592, 0.418)):
        _rrect(d, cx * S - bar_w / 2, top * S, cx * S + bar_w / 2, 0.772 * S, bar_w / 2)

    spark = _mask(S)
    ds = ImageDraw.Draw(spark)
    ds.polygon(star4(0.803 * S, 0.232 * S, 0.056 * S, 0.017 * S), fill=255)
    return main, spark


def _vertical_gradient(S, stops):
    """RGBA gradient image, stops are (t, rgb)."""
    t = np.linspace(0.0, 1.0, S, dtype=np.float32)
    ts = [s[0] for s in stops]
    cols = np.array([s[1] for s in stops], dtype=np.float32)
    out = np.zeros((S, 3), dtype=np.float32)
    for c in range(3):
        out[:, c] = np.interp(t, ts, cols[:, c])
    arr = np.repeat(out[:, None, :], S, axis=1)
    rgba = np.zeros((S, S, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(arr + 0.5, 0, 255).astype(np.uint8)
    rgba[:, :, 3] = 255
    return Image.fromarray(rgba, "RGBA")


def _diag_gradient(size, stops, horizontal_weight=0.5):
    """Diagonal gradient (needs only the top-left to bottom-right blend)."""
    t = np.linspace(0.0, 1.0, size, dtype=np.float32)
    gx = t[None, :]
    gy = t[:, None]
    g = (1 - horizontal_weight) * gy + horizontal_weight * gx
    ts = [s[0] for s in stops]
    cols = np.array([s[1] for s in stops], dtype=np.float32)
    arr = np.zeros((size, size, 3), dtype=np.float32)
    for c in range(3):
        arr[:, :, c] = np.interp(g, ts, cols[:, c])
    rgba = np.zeros((size, size, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(arr + 0.5, 0, 255).astype(np.uint8)
    rgba[:, :, 3] = 255
    return Image.fromarray(rgba, "RGBA")


def _radial_glow(size, cx, cy, radius, color, strength):
    """Additive radial glow as float RGB array (0..255)."""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    nx = (xx / (size - 1) - cx)
    ny = (yy / (size - 1) - cy)
    d = np.sqrt(nx * nx + ny * ny)
    a = strength * np.exp(-(d / radius) ** 2)
    arr = np.zeros((size, size, 3), dtype=np.float32)
    for c in range(3):
        arr[:, :, c] = a * color[c]
    return arr


def _ring_mask(S, inset_a=0.0, inset_b=0.020):
    outer = squircle_alpha(S, inset=inset_a)
    inner = squircle_alpha(S, inset=inset_b)
    return Image.fromarray(
        np.clip(np.asarray(outer, dtype=np.int16) - np.asarray(inner, dtype=np.int16), 0, 255).astype(np.uint8), "L"
    )


def render_icon(size=1024, ss=3):
    """The full icon (v0.3.0): deep obsidian squircle tile, warm gold glow
    behind the arch, a lit glass bevel and a hairline gold rim."""
    S = size * ss
    # Background at a modest resolution then scaled up: it is all smooth.
    B = 768
    bg = np.zeros((B, B, 3), dtype=np.float32)
    base = _diag_gradient(B, [(0.0, _hex("283650")), (0.42, _hex("101827")), (1.0, _hex("04060A"))], 0.45)
    bg += np.asarray(base.convert("RGB"), dtype=np.float32)
    bg += _radial_glow(B, 0.50, 0.56, 0.42, GOLD, 0.34)
    bg += _radial_glow(B, 0.10, 0.94, 0.42, VIOLET, 0.20)
    bg += _radial_glow(B, 0.94, 0.06, 0.38, CORAL, 0.18)
    bg_img = Image.fromarray(np.clip(bg + 0.5, 0, 255).astype(np.uint8), "RGB").resize((S, S), Image.LANCZOS)
    canvas = bg_img.convert("RGBA")

    # Study the mark: a soft gold halo first, then the mark itself.
    main_mask, spark_mask = mark_masks(S)
    halo_alpha = np.asarray(main_mask, dtype=np.float32)
    # cheap wide glow: blur the mask by downscale/upscale.
    small = Image.fromarray(halo_alpha.astype(np.uint8), "L").resize((S // 12, S // 12), Image.LANCZOS)
    wide = small.resize((S, S), Image.LANCZOS)
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    glow.alpha_composite(Image.new("RGBA", (S, S), _rgba(GOLD, 0)), (0, 0))
    glow.putalpha(Image.fromarray((np.asarray(wide, dtype=np.float32) * 0.34).astype(np.uint8), "L"))
    glow = Image.composite(Image.new("RGBA", (S, S), _rgba(GOLD, 255)), Image.new("RGBA", (S, S), (0, 0, 0, 0)), glow.getchannel("A"))
    canvas.alpha_composite(glow)

    gold = _vertical_gradient(S, [
        (0.0, GOLD_LIGHT),
        (0.22, _hex("FFD98F")),
        (0.55, GOLD),
        (0.80, _hex("F0A24A")),
        (1.0, GOLD_DEEP),
    ])
    canvas.alpha_composite(_layer(gold, main_mask))
    # Top-lit highlight on the mark.
    hi = _vertical_gradient(S, [(0.0, _hex("FFFFFF")), (0.35, _hex("FFFFFF")), (0.42, GOLD_LIGHT)])
    hi_mask = Image.fromarray(
        (np.asarray(main_mask, dtype=np.float32) * 0.30 * np.clip(1.0 - np.linspace(0, 1, S)[:, None] * 2.4, 0, 1)).astype(np.uint8),
        "L",
    )
    canvas.alpha_composite(_layer(hi, hi_mask))
    spark_grad = _vertical_gradient(S, [(0.0, _hex("FFD9C9")), (1.0, CORAL)])
    canvas.alpha_composite(_layer(spark_grad, spark_mask))

    # Lit glass bevel just inside the edge: bright at the top, fading down.
    bevel = _ring_mask(S, inset_a=0.038, inset_b=0.052)
    bevel_grad = _vertical_gradient(S, [
        (0.0, _hex("FFFFFF")),
        (0.30, _hex("FFE7BD")),
        (0.55, GOLD),
        (1.0, _hex("FF7A59")),
    ])
    canvas.alpha_composite(_layer(bevel_grad, bevel, opacity=0.22))

    # Hairline ring just inside the tile edge.
    outer = squircle_alpha(S, inset=0.0)
    ring = _ring_mask(S, inset_a=0.0, inset_b=0.018)
    ring_grad = _vertical_gradient(S, [(0.0, _hex("FFF3DA")), (0.45, GOLD), (1.0, _hex("C77A1E"))])
    canvas.alpha_composite(_layer(ring_grad, ring, opacity=0.72))

    # Squircle clip.
    alpha = outer
    result = canvas.copy()
    result.putalpha(Image.fromarray(
        np.minimum(np.asarray(result.getchannel("A")), np.asarray(alpha)).astype(np.uint8), "L"
    ))
    return result.resize((size, size), Image.LANCZOS)


def _layer(color_img, mask, opacity=1.0):
    layer = color_img.copy()
    if opacity < 1.0:
        mask = Image.fromarray((np.asarray(mask, dtype=np.float32) * opacity).astype(np.uint8), "L")
    layer.putalpha(mask)
    return layer


# The mark's bounding box inside its unit square (x0, y0, x1, y1).
MARK_BBOX = (0.205, 0.190, 0.860, 0.800)


def render_mark(size, scale=1.0, ss=4, with_glow=False):
    """The mark alone on transparent, centred. scale 1.0 = like the icon tile."""
    S = size * ss
    canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    main_mask, spark_mask = mark_masks(S)

    # Crop the mark to its bounding box, then place it scaled and centred.
    x0, y0, x1, y1 = MARK_BBOX
    bx0, by0, bx1, by1 = int(x0 * S), int(y0 * S), int(x1 * S), int(y1 * S)
    bw, bh = bx1 - bx0, by1 - by0
    target = S * scale
    k = min(target / bw, target / bh)
    nw, nh = int(bw * k), int(bh * k)

    main_small = main_mask.crop((bx0, by0, bx1, by1)).resize((nw, nh), Image.LANCZOS)
    spark_small = spark_mask.crop((bx0, by0, bx1, by1)).resize((nw, nh), Image.LANCZOS)
    ox, oy = (S - nw) // 2, (S - nh) // 2

    gold = _vertical_gradient(S, [
        (0.0, _hex("FFF3DA")),
        (0.30, _hex("FFD48A")),
        (0.55, GOLD),
        (0.85, _hex("FF9A35")),
        (1.0, GOLD_DEEP),
    ])
    spark_grad = _vertical_gradient(S, [(0.0, _hex("FFC3AC")), (1.0, CORAL)])

    full_main = _mask(S)
    full_main.paste(main_small, (ox, oy))
    full_spark = _mask(S)
    full_spark.paste(spark_small, (ox, oy))
    canvas.alpha_composite(_layer(gold, full_main))
    canvas.alpha_composite(_layer(spark_grad, full_spark))
    return canvas.resize((size, size), Image.LANCZOS)


# ------------------------------------------------------------------- writers

def _save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, "PNG")
    print("wrote", os.path.relpath(path, ROOT), img.size)


def make_icons():
    master = render_icon(1024)
    _save(master, os.path.join(ROOT, "brand", "icon-master.png"))
    _save(master, os.path.join(ROOT, "assets", "app_icon.png"))

    splash = render_mark(1024, scale=0.86)
    _save(splash, os.path.join(ROOT, "assets", "splash_logo.png"))

    android_splash = render_mark(1152, scale=0.52)
    _save(android_splash, os.path.join(RES, "drawable-nodpi", "splash_logo.png"))

    # Legacy square launcher icons.
    for folder, px in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        icon = master.resize((px, px), Image.LANCZOS)
        _save(icon, os.path.join(RES, "mipmap-" + folder, "ic_launcher.png"))

    # Adaptive icon foreground: the mark on transparent, inside the 66/108
    # safe zone of the 108dp canvas.
    for folder, px in (("mdpi", 108), ("hdpi", 162), ("xhdpi", 216), ("xxhdpi", 324), ("xxxhdpi", 432)):
        fg = render_mark(px, scale=0.56)
        _save(fg, os.path.join(RES, "mipmap-" + folder, "ic_launcher_foreground.png"))


# ---------------------------------------------------------------------- hero

FONT_DIRS = [
    "/usr/share/fonts/google-droid-sans-fonts",
    "/usr/share/fonts/truetype/droid",
    "/usr/share/fonts",
    os.path.join(ROOT, "assets", "fonts"),
]


def _find_font(bold):
    names = ["DroidKufi-Bold.ttf", "DroidKufi-Regular.ttf"] if bold else ["DroidKufi-Regular.ttf", "DroidKufi-Bold.ttf"]
    for d in FONT_DIRS:
        for n in names:
            p = os.path.join(d, n)
            if os.path.isfile(p):
                return p
    return None


def _find_latin(bold):
    """A Latin face for the characters DroidKufi does not carry (signs,
    colon, markers)."""
    names = (["DejaVuSans-Bold.ttf", "DroidSans-Bold.ttf"] if bold
             else ["DejaVuSans.ttf", "DroidSans.ttf"])
    dirs = [
        "/usr/share/fonts/truetype/dejavu",
        "/usr/share/fonts/google-droid-sans-fonts",
        "/usr/share/fonts",
        os.path.join(ROOT, "assets", "fonts"),
    ]
    for d in dirs:
        for n in names:
            p = os.path.join(d, n)
            if os.path.isfile(p):
                return p
    return None


def _font(path, px):
    if path is None:
        return ImageFont.load_default()
    return ImageFont.truetype(path, px)


def make_hero():
    """1440x2800 phone mockup: a titanium-framed Galaxy-class handset showing
    the Lobby Ledger home screen (Persian, right to left)."""
    W, H = 1440, 2800
    K = 2
    SW, SH = W * K, H * K

    def s(v):
        return int(round(v * K))

    # Titanium frame: diagonal brushed metal bands.
    frame = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    g = _diag_gradient(SW, [
        (0.0, _hex("D9DCE1")),
        (0.16, _hex("9BA1AA")),
        (0.32, _hex("E9EBEE")),
        (0.50, _hex("7C838D")),
        (0.66, _hex("CFD3D9")),
        (0.82, _hex("8C939D")),
        (1.0, _hex("C2C7CE")),
    ], 0.35)
    frame.alpha_composite(g)

    # Outer rounded silhouette.
    mask = Image.new("L", (SW, SH), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, SW - 1, SH - 1), radius=s(148), fill=255)
    frame.putalpha(mask)
    draw = ImageDraw.Draw(frame)

    # Side keys, drawn as lighter titanium strips on the outer frame edge.
    for (x0, y0, x1, y1) in (
        (W - 9, 640, W - 1, 740), (W - 9, 770, W - 1, 960), (1, 700, 9, 860),
    ):
        draw.rounded_rectangle((s(x0), s(y0), s(x1), s(y1)), radius=s(4), fill=(226, 229, 233, 255))
    frame.putalpha(mask)

    draw = ImageDraw.Draw(frame)
    # Inner black bezel, then the display.
    draw.rounded_rectangle((s(9), s(9), s(W - 9), s(H - 9)), radius=s(141), fill=(5, 6, 8, 255))
    draw.rounded_rectangle((s(24), s(24), s(W - 24), s(H - 24)), radius=s(126), fill=_rgba(INK))

    # Screen: draw at 2x inside a sub-canvas, then paste.
    scr = _render_screen(s(W - 48), s(H - 48), s, _font)
    frame.alpha_composite(scr, (s(24), s(24)))

    # Front camera punch hole.
    d2 = ImageDraw.Draw(frame)
    cx, cy, r = s(W // 2), s(78), s(19)
    d2.ellipse((cx - r - s(4), cy - r - s(4), cx + r + s(4), cy + r + s(4)), fill=(14, 16, 20, 255))
    d2.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(4, 6, 10, 255))
    d2.ellipse((cx - s(8), cy - s(9), cx - s(2), cy - s(3)), fill=(28, 38, 58, 255))

    # Re-apply the silhouette alpha (the frame corners stay transparent).
    final = frame.resize((W, H), Image.LANCZOS)
    # Sharpen alpha edge after downsample: rescale the mask down and use it.
    mask_small = mask.resize((W, H), Image.LANCZOS)
    final.putalpha(mask_small)
    _save(final, os.path.join(ROOT, "docs", "lobby-ledger-hero.png"))
    return final


def _text(draw, xy, txt, font, fill, anchor="ra", rtl=True):
    draw.text(xy, txt, font=font, fill=fill, anchor=anchor,
              direction="rtl" if rtl else "ltr", language="fa" if rtl else "en")


def _render_screen(w, h, s, font_for):
    """The Persian home screen drawn at w x h pixels (already 2x)."""
    img = Image.new("RGBA", (w, h), _rgba(INK))
    # Ambient glow behind the top of the page.
    B = 360
    glow = _radial_glow(B, 0.86, 0.08, 0.55, GOLD, 0.20) + _radial_glow(B, 0.06, 0.55, 0.45, VIOLET, 0.10)
    base = np.asarray(_diag_gradient(B, [(0.0, _hex("141B29")), (0.4, _hex("0A0D14")), (1.0, _hex("06080C"))], 0.5).convert("RGB"), dtype=np.float32)
    bg = np.clip(base + glow + 0.5, 0, 255).astype(np.uint8)
    img.alpha_composite(Image.fromarray(bg, "RGB").convert("RGBA").resize((w, h), Image.LANCZOS))

    d = ImageDraw.Draw(img, "RGBA")

    fb = lambda px: font_for(_find_font(True), s(px))
    fr = lambda px: font_for(_find_font(False), s(px))

    margin = s(56)
    right = w - margin
    left = margin

    ltb = lambda px: font_for(_find_latin(True), s(px))

    # --- status bar: clock on the right (RTL), signal / wifi / battery left.
    # DroidKufi has no colon, so the clock is drawn as hours : minutes.
    fh, fm, fc = fb(32), fb(32), ltb(30)
    minutes, hours = "۴۰", "۲۱"
    wm = fm.getlength(minutes)
    wc = fc.getlength(":")
    d.text((right, s(64)), minutes, font=fm, fill=_rgba(TEXT_PRIMARY), anchor="ra", direction="ltr")
    d.text((right - wm - s(7), s(62)), ":", font=fc, fill=_rgba(TEXT_PRIMARY), anchor="ra", direction="ltr")
    d.text((right - wm - wc - s(14), s(64)), hours, font=fh, fill=_rgba(TEXT_PRIMARY), anchor="ra", direction="ltr")
    bat_x, bat_y = left + s(6), s(70)
    d.rounded_rectangle((bat_x, bat_y, bat_x + s(64), bat_y + s(30)), radius=s(8), outline=_rgba(TEXT_PRIMARY), width=s(3))
    d.rounded_rectangle((bat_x + s(5), bat_y + s(5), bat_x + s(46), bat_y + s(25)), radius=s(4), fill=_rgba(MINT))
    d.rounded_rectangle((bat_x + s(66), bat_y + s(9), bat_x + s(72), bat_y + s(21)), radius=s(3), fill=_rgba(TEXT_PRIMARY))
    # wifi arcs
    wx, wy = bat_x + s(128), s(86)
    for i, rr in enumerate((s(34), s(22), s(10))):
        d.arc((wx - rr, wy - rr + s(6), wx + rr, wy + rr + s(6)), start=225, end=315, fill=_rgba(TEXT_PRIMARY), width=s(4))
    d.ellipse((wx - s(4), wy + s(12), wx + s(4), wy + s(20)), fill=_rgba(TEXT_PRIMARY))
    # signal bars
    sx = bat_x + s(184)
    for i in range(4):
        bh = s(10 + i * 7)
        d.rounded_rectangle((sx + i * s(12), s(104) - bh, sx + i * s(12) + s(7), s(104)), radius=s(2), fill=_rgba(TEXT_PRIMARY if i < 3 else TEXT_MUTED))

    # --- header: name + tagline on the right, two glass buttons on the left.
    y = s(150)
    _text(d, (right, y), "لابی حساب", fb(58), _rgba(TEXT_PRIMARY))
    _text(d, (right, y + s(76)), "دفتر حسابت، آفلاین روی گوشی", fr(28), _rgba(TEXT_SECONDARY))

    # glass circular buttons: settings (sliders) then lock on the left.
    def glass_button(cx, cy, r, kind):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(255, 255, 255, 20), outline=(255, 255, 255, 40), width=max(1, s(1)))
        col = _rgba(TEXT_PRIMARY)
        if kind == "lock":
            bw, bh = r * 0.62, r * 0.50
            d.rounded_rectangle((cx - bw / 2, cy - bh * 0.15, cx + bw / 2, cy + bh * 0.85), radius=s(4), fill=col)
            d.arc((cx - bw * 0.34, cy - bh * 0.95, cx + bw * 0.34, cy + bh * 0.15), start=180, end=360, fill=col, width=s(4))
        elif kind == "settings":
            for i, dy in enumerate((-0.36, 0.0, 0.36)):
                yy0 = cy + r * dy
                d.line((cx - r * 0.46, yy0, cx + r * 0.46, yy0), fill=col, width=s(4))
                kx = cx + r * (0.22 if i != 1 else -0.18)
                d.ellipse((kx - s(5), yy0 - s(5), kx + s(5), yy0 + s(5)), fill=col)
        elif kind == "plus":
            d.line((cx - r * 0.4, cy, cx + r * 0.4, cy), fill=col, width=s(7))
            d.line((cx, cy - r * 0.4, cx, cy + r * 0.4), fill=col, width=s(7))

    glass_button(left + s(46), y + s(38), s(40), "settings")
    glass_button(left + s(146), y + s(38), s(40), "lock")

    # --- total balance card.
    cy0, cy1 = s(322), s(704)
    d.rounded_rectangle((left, cy0, right, cy1), radius=s(54),
                        fill=_rgba(_mix(SURFACE, GOLD, 0.06)), outline=_rgba(GOLD, 120), width=s(2))
    # tinted top-left corner wash inside the card
    wash = Image.new("RGBA", (int(right - left), int(cy1 - cy0)), (0, 0, 0, 0))
    W2, H2 = wash.size
    yy, xx = np.mgrid[0:H2, 0:W2].astype(np.float32)
    t = np.clip(1.0 - (xx / W2 * 0.75 + yy / H2 * 0.9), 0, 1) ** 1.6
    wa = (t * 0.30).astype(np.float32)
    warr = np.zeros((H2, W2, 4), dtype=np.uint8)
    for c in range(3):
        warr[:, :, c] = GOLD[c]
    warr[:, :, 3] = (wa * 255).astype(np.uint8)
    wash = Image.fromarray(warr, "RGBA")
    cm = Image.new("L", (W2, H2), 0)
    ImageDraw.Draw(cm).rounded_rectangle((0, 0, W2 - 1, H2 - 1), radius=s(54), fill=255)
    wash.putalpha(Image.fromarray(np.minimum(np.asarray(wash.getchannel("A")), np.asarray(cm)).astype(np.uint8), "L"))
    img.alpha_composite(wash, (left, cy0))
    d = ImageDraw.Draw(img, "RGBA")

    pad = s(46)
    _text(d, (right - pad, cy0 + s(44)), "موجودی کل", fr(30), _rgba(TEXT_SECONDARY))
    _text(d, (left + pad, cy0 + s(44)), "آذر ۱۴۰۵", fr(28), _rgba(TEXT_SECONDARY), anchor="la")
    _text(d, (right - pad, cy0 + s(92)), "۱۲٬۴۸۰٬۰۰۰ تومان", fb(68), _rgba(GOLD_LIGHT))

    # two mini stats
    chip_y0, chip_y1 = cy0 + s(214), cy1 - s(36)
    gap = s(22)
    chip_w = (right - left - pad * 2 - gap) // 2
    # right chip = income (mint)
    _mini_stat(d, s, img, right - pad - chip_w, chip_y0, right - pad, chip_y1, "درآمد این ماه", "۴٬۲۰۰٬۰۰۰ تومان", MINT, fb, fr, up=True)
    _mini_stat(d, s, img, left + pad, chip_y0, left + pad + chip_w, chip_y1, "هزینه‌ی این ماه", "۲٬۱۵۰٬۰۰۰ تومان", (255, 107, 107), fb, fr, up=False)

    # --- quick action pills.
    py0, py1 = s(728), s(832)
    gap = s(18)
    paw = (right - left - gap * 2) // 3
    pills = [
        ("هزینه", (255, 107, 107), "down", True),
        ("درآمد", MINT, "up", True),
        ("انتقال", VIOLET, "swap", False),
    ]
    for i, (label, col, icon, filled) in enumerate(pills):
        # RTL: first pill sits on the right
        x1 = right - i * (paw + gap)
        x0 = x1 - paw
        fill = _rgba(_mix(INK, col, 0.20), 255) if filled else (255, 255, 255, 12)
        d.rounded_rectangle((x0, py0, x1, py1), radius=(py1 - py0) // 2, fill=fill, outline=_rgba(col, 140), width=s(2))
        _pill_icon(d, s, x1 - s(64), (py0 + py1) // 2, col, icon)
        _text(d, (x1 - s(104), (py0 + py1) // 2 - s(2)), label, fb(30), _rgba(col), anchor="rm")

    # --- section: budgets this month.
    def section(y, title, action="مدیریت"):
        _text(d, (right, y), title, fb(36), _rgba(TEXT_PRIMARY))
        _text(d, (left, y + s(6)), action, fr(28), _rgba(GOLD), anchor="la")

    section(s(884), "بودجه‌های این ماه", "مدیریت")
    by0 = s(944)
    card_h = s(196)
    draw_budget(d, s, img, left, right, by0, "خوراک و نوشیدنی", "۱٬۸۵۰٬۰۰۰ از ۲٬۵۰۰٬۰۰۰ تومان", 0.74, GOLD, (255, 107, 107), "food", fb, fr)
    draw_budget(d, s, img, left, right, by0 + card_h + s(18), "حمل و نقل", "۴۲۰٬۰۰۰ از ۸۰۰٬۰۰۰ تومان", 0.52, MINT, MINT, "taxi", fb, fr)

    # --- debts at a glance.
    section(s(1400), "بدهی‌ها", "دیدن همه")
    dy0, dh = s(1460), s(154)
    dy1 = dy0 + dh
    d.rounded_rectangle((left, dy0, right, dy1), radius=s(46), fill=_rgba(SURFACE), outline=_rgba(OUTLINE), width=s(2))
    midx = (left + right) // 2
    d.line((midx, dy0 + s(34), midx, dy1 - s(34)), fill=(255, 255, 255, 24), width=s(2))
    # right half: owed to me (mint, arrow coming in)
    rcy = dy0 + dh // 2
    _debt_stat(d, s, right - s(40), rcy, "طلب من", "۸۵۰٬۰۰۰ تومان", MINT, fb, fr, anchor="right", incoming=True)
    _debt_stat(d, s, left + s(40), rcy, "بدهی من", "۲٬۳۰۰٬۰۰۰ تومان", (255, 107, 107), fb, fr, anchor="left", incoming=False)

    # --- section: recent transactions.
    section(s(1660), "تراکنش‌های اخیر", "دیدن همه")
    lx0, lx1 = left, right
    ly0 = s(1720)
    rows = [
        ("نان فانتزی", "خوراک و نوشیدنی، امروز", "-", "۱۲۰٬۰۰۰", (255, 107, 107), GOLD, "food"),
        ("حقوق آذر", "درآمد، ۲۷ آذر", "+", "۴۵٬۰۰۰٬۰۰۰", MINT, MINT, "income"),
        ("تاکسی", "حمل و نقل، ۲۶ آذر", "-", "۸۵٬۰۰۰", (255, 107, 107), VIOLET, "taxi"),
        ("خرید از کافه", "خوراک و نوشیدنی، ۲۴ آذر", "-", "۲۴۰٬۰۰۰", (255, 107, 107), CORAL, "food"),
    ]
    row_h = s(150)
    ly1 = ly0 + row_h * len(rows) + s(18)
    d.rounded_rectangle((lx0, ly0, lx1, ly1), radius=s(46), fill=_rgba(SURFACE), outline=_rgba(OUTLINE), width=s(2))
    for i, (title, sub, sign, digits, amt_col, icol, icon) in enumerate(rows):
        ry = ly0 + s(9) + i * row_h
        rcy = ry + row_h // 2
        if i > 0:
            d.line((lx0 + s(34), ry, lx1 - s(34), ry), fill=(255, 255, 255, 18), width=max(1, s(1)))
        ir = s(40)
        icx = lx1 - s(34) - ir
        d.ellipse((icx - ir, rcy - ir, icx + ir, rcy + ir), fill=_rgba(_mix(INK, icol, 0.22)), outline=_rgba(icol, 110), width=s(2))
        _row_icon(d, s, icx, rcy, icol, icon)
        tx = icx - ir - s(24)
        _text(d, (tx, rcy - s(24)), title, fb(31), _rgba(TEXT_PRIMARY))
        _text(d, (tx, rcy + s(14)), sub, fr(23), _rgba(TEXT_SECONDARY))
        _signed_amount(d, s, lx0 + s(40), rcy - s(1), digits, sign, fb(31), ltb(30), _rgba(amt_col), align="left")

    # --- bottom navigation bar with the round add button above it.
    nav_m = s(30)
    ny0, ny1 = h - s(196), h - s(44)
    d.rounded_rectangle((nav_m, ny0, w - nav_m, ny1), radius=s(58), fill=(17, 21, 30, 244), outline=(255, 255, 255, 30), width=s(2))
    labels = ["خانه", "تراکنش‌ها", "گزارش‌ها", "بودجه‌ها", "بیشتر"]
    icons = ["home", "receipt", "pie", "savings", "grid"]
    inner_x0, inner_x1 = nav_m + s(16), w - nav_m - s(16)
    item_w = (inner_x1 - inner_x0) / 5.0
    for i in range(5):
        icx = int(inner_x1 - item_w * (i + 0.5))
        icy = (ny0 + ny1) // 2 - s(12)
        col = GOLD if i == 0 else TEXT_SECONDARY
        if i == 0:
            d.rounded_rectangle((icx - item_w * 0.42, ny0 + s(14), icx + item_w * 0.42, ny1 - s(14)),
                                radius=s(30), fill=_rgba(GOLD, 34), outline=_rgba(GOLD, 90), width=s(2))
        _nav_icon(d, s, icx, icy, col, icons[i])
        _text(d, (icx, icy + s(46)), labels[i], fb(23) if i == 0 else fr(23), _rgba(col), anchor="mm")

    # FAB (endFloat -> left in RTL), sitting above the bar.
    fx, fy, fr_ = left + s(46), ny0 - s(26), s(58)
    d.ellipse((fx - fr_ - s(6), fy - fr_ - s(2), fx + fr_ + s(6), fy + fr_ + s(14)), fill=(0, 0, 0, 90))
    d.ellipse((fx - fr_, fy - fr_, fx + fr_, fy + fr_), fill=_rgba(GOLD))
    d.line((fx - s(22), fy, fx + s(22), fy), fill=(26, 18, 0, 255), width=s(8))
    d.line((fx, fy - s(22), fx, fy + s(22)), fill=(26, 18, 0, 255), width=s(8))

    return img


def _debt_stat(d, s, x, cy, label, value, col, fb, fr, anchor="right", incoming=True):
    """One half of the debts card: icon + label on top, amount below."""
    if anchor == "right":
        # icon at the right edge
        icx, icy = x - s(13), cy - s(28)
        _row_icon(d, s, icx, icy, col, "in" if incoming else "out")
        _text(d, (x - s(36), cy - s(28)), label, fr(26), _rgba(TEXT_SECONDARY))
        _text(d, (x, cy + s(20)), value, fb(34), _rgba(col))
    else:
        # mirror: icon at the left edge
        icx, icy = x + s(13), cy - s(28)
        _row_icon(d, s, icx, icy, col, "in" if incoming else "out")
        _text(d, (x + s(36), cy - s(28)), label, fr(26), _rgba(TEXT_SECONDARY), anchor="la")
        _text(d, (x, cy + s(20)), value, fb(34), _rgba(col), anchor="la")


def _signed_amount(d, s, x, y, digits, sign, font, sign_font, fill, align="left"):
    """Digits in the Kufi face with a Latin plus/minus drawn beside them."""
    dw = font.getlength(digits)
    sw = sign_font.getlength(sign) if sign else 0.0
    gap = s(5) if sign else 0.0
    total = dw + (sw + gap if sign else 0.0)
    bx = x if align == "left" else x - total
    if sign:
        # a short drawn dash reads better than the tiny Latin sign at this size
        midy = y
        col = fill
        if sign == "-":
            d.line((bx + s(2), midy, bx + s(2) + sw * 0.72, midy), fill=col, width=s(5))
        else:
            d.line((bx + s(2), midy, bx + s(2) + sw * 0.72, midy), fill=col, width=s(5))
            d.line((bx + s(2) + sw * 0.36, midy - sw * 0.34, bx + s(2) + sw * 0.36, midy + sw * 0.34), fill=col, width=s(5))
        bx += sw + gap
    d.text((bx, y), digits, font=font, fill=fill, anchor="lm", direction="ltr", language="fa")


def _mini_stat(d, s, img, x0, y0, x1, y1, label, value, col, fb, fr, up):
    d.rounded_rectangle((x0, y0, x1, y1), radius=s(30), fill=(0, 0, 0, 70), outline=(255, 255, 255, 28), width=s(2))
    cy = (y0 + y1) // 2
    # arrow icon at the right inside the chip
    ax = x1 - s(40)
    if up:
        d.line((ax - s(12), cy + s(8), ax, cy - s(10)), fill=_rgba(col), width=s(5))
        d.line((ax, cy - s(10), ax + s(12), cy + s(8)), fill=_rgba(col), width=s(5))
    else:
        d.line((ax - s(12), cy - s(8), ax, cy + s(10)), fill=_rgba(col), width=s(5))
        d.line((ax, cy + s(10), ax + s(12), cy - s(8)), fill=_rgba(col), width=s(5))
    _text(d, (ax - s(30), cy - s(20)), label, fr(26), _rgba(TEXT_SECONDARY))
    _text(d, (ax - s(30), cy + s(12)), value, fb(34), _rgba(col))


def _pill_icon(d, s, cx, cy, col, kind):
    c = _rgba(col)
    if kind == "down":
        d.line((cx, cy - s(14), cx, cy + s(12)), fill=c, width=s(6))
        d.line((cx - s(11), cy + s(2), cx, cy + s(13)), fill=c, width=s(6))
        d.line((cx + s(11), cy + s(2), cx, cy + s(13)), fill=c, width=s(6))
    elif kind == "up":
        d.line((cx, cy + s(14), cx, cy - s(12)), fill=c, width=s(6))
        d.line((cx - s(11), cy - s(2), cx, cy - s(13)), fill=c, width=s(6))
        d.line((cx + s(11), cy - s(2), cx, cy - s(13)), fill=c, width=s(6))
    else:
        d.line((cx - s(15), cy - s(7), cx + s(13), cy - s(7)), fill=c, width=s(5))
        d.line((cx + s(13), cy - s(7), cx + s(3), cy - s(16)), fill=c, width=s(5))
        d.line((cx + s(3), cy - s(16), cx + s(13), cy - s(7)), fill=c, width=s(5))
        d.line((cx + s(15), cy + s(7), cx - s(13), cy + s(7)), fill=c, width=s(5))
        d.line((cx - s(13), cy + s(7), cx - s(3), cy + s(16)), fill=c, width=s(5))
        d.line((cx - s(3), cy + s(16), cx - s(13), cy + s(7)), fill=c, width=s(5))


def draw_budget(d, s, img, x0, x1, y0, title, sub, ratio, col, col2, icon, fb, fr):
    """One budget card: icon, title, "spent of limit" line and a right-to-left
    progress bar."""
    h = s(196)
    y1 = y0 + h
    d.rounded_rectangle((x0, y0, x1, y1), radius=s(44), fill=_rgba(SURFACE), outline=_rgba(OUTLINE), width=s(2))
    ir = s(40)
    icx = x1 - s(36) - ir
    icy = y0 + s(56)
    d.ellipse((icx - ir, icy - ir, icx + ir, icy + ir), fill=_rgba(_mix(INK, col, 0.24)), outline=_rgba(col, 120), width=s(2))
    _row_icon(d, s, icx, icy, col, icon)
    tx = icx - ir - s(24)
    _text(d, (tx, y0 + s(30)), title, fb(32), _rgba(TEXT_PRIMARY))
    _text(d, (tx, y0 + s(78)), sub, fr(25), _rgba(TEXT_SECONDARY))
    # progress track with the fill anchored on the right (RTL)
    bx0, bx1 = x0 + s(40), x1 - s(40)
    by0, by1 = y0 + h - s(50), y0 + h - s(30)
    d.rounded_rectangle((bx0, by0, bx1, by1), radius=s(10), fill=_rgba(_hex("1E2533")))
    fill_w = int((bx1 - bx0) * max(0.02, min(1.0, ratio)))
    fx0 = bx1 - fill_w
    # two-colour fill: draw into a mask so the ends stay rounded
    bm = Image.new("L", (int(bx1 - bx0), int(by1 - by0)), 0)
    ImageDraw.Draw(bm).rounded_rectangle((fx0 - bx0, 0, bx1 - bx0 - 1, by1 - by0 - 1), radius=s(10), fill=255)
    grad = Image.new("RGBA", bm.size, (0, 0, 0, 0))
    gx = np.linspace(0.0, 1.0, bm.size[0], dtype=np.float32)
    # left (far end) is the warning colour, the right (filled end) the brand colour
    arr = np.zeros((bm.size[1], bm.size[0], 4), dtype=np.uint8)
    for c in range(3):
        arr[:, :, c] = np.clip(col2[c] + (col[c] - col2[c]) * gx[None, :] + 0.5, 0, 255).astype(np.uint8)
    arr[:, :, 3] = np.asarray(bm)
    img.alpha_composite(Image.fromarray(arr, "RGBA"), (int(bx0), int(by0)))


def _row_icon(d, s, cx, cy, col, kind):
    c = _rgba(col)
    if kind == "food":
        # fork on the left, knife on the right
        d.line((cx - s(12), cy - s(6), cx - s(12), cy + s(16)), fill=c, width=s(4))
        for dx in (-s(18), -s(12), -s(6)):
            d.line((cx + dx, cy - s(17), cx + dx, cy - s(6)), fill=c, width=s(3))
        d.line((cx - s(18), cy - s(6), cx - s(6), cy - s(6)), fill=c, width=s(3))
        d.polygon([(cx + s(4), cy - s(17)), (cx + s(14), cy - s(10)), (cx + s(14), cy + s(17)), (cx + s(4), cy + s(17))], fill=c)
    elif kind == "taxi":
        d.rounded_rectangle((cx - s(18), cy - s(8), cx + s(18), cy + s(10)), radius=s(6), fill=c)
        d.polygon([(cx - s(12), cy - s(8)), (cx - s(6), cy - s(18)), (cx + s(6), cy - s(18)), (cx + s(12), cy - s(8))], fill=c)
        d.ellipse((cx - s(14), cy + s(4), cx - s(4), cy + s(14)), fill=(10, 12, 18, 255))
        d.ellipse((cx + s(4), cy + s(4), cx + s(14), cy + s(14)), fill=(10, 12, 18, 255))
    elif kind == "in":
        d.line((cx - s(12), cy - s(12), cx + s(12), cy + s(12)), fill=c, width=s(5))
        d.line((cx + s(12), cy + s(12), cx + s(1), cy + s(12)), fill=c, width=s(5))
        d.line((cx + s(12), cy + s(12), cx + s(12), cy + s(1)), fill=c, width=s(5))
    elif kind == "out":
        d.line((cx - s(12), cy + s(12), cx + s(12), cy - s(12)), fill=c, width=s(5))
        d.line((cx + s(12), cy - s(12), cx + s(1), cy - s(12)), fill=c, width=s(5))
        d.line((cx + s(12), cy - s(12), cx + s(12), cy - s(1)), fill=c, width=s(5))
    elif kind == "bill":
        d.rounded_rectangle((cx - s(13), cy - s(18), cx + s(13), cy + s(18)), radius=s(5), outline=c, width=s(4))
        d.line((cx, cy - s(8), cx, cy + s(4)), fill=c, width=s(4))
        d.ellipse((cx - s(3), cy + s(8), cx + s(3), cy + s(14)), fill=c)
    elif kind == "income":
        d.line((cx, cy + s(14), cx, cy - s(12)), fill=c, width=s(5))
        d.line((cx - s(10), cy - s(2), cx, cy - s(13)), fill=c, width=s(5))
        d.line((cx + s(10), cy - s(2), cx, cy - s(13)), fill=c, width=s(5))


def _nav_icon(d, s, cx, cy, col, kind):
    c = _rgba(col)
    if kind == "home":
        d.polygon([(cx, cy - s(22)), (cx + s(22), cy - s(2)), (cx + s(16), cy - s(2)), (cx + s(16), cy + s(18)),
                   (cx - s(16), cy + s(18)), (cx - s(16), cy - s(2)), (cx - s(22), cy - s(2))], fill=c)
        d.rounded_rectangle((cx - s(5), cy + s(4), cx + s(5), cy + s(18)), radius=s(2), fill=(17, 21, 30, 255))
    elif kind == "receipt":
        d.rounded_rectangle((cx - s(15), cy - s(20), cx + s(15), cy + s(20)), radius=s(5), outline=c, width=s(4))
        for dy in (-s(8), 0, s(8)):
            d.line((cx - s(8), cy + dy, cx + s(8), cy + dy), fill=c, width=s(3))
    elif kind == "pie":
        d.ellipse((cx - s(20), cy - s(20), cx + s(20), cy + s(20)), outline=c, width=s(4))
        d.pieslice((cx - s(20), cy - s(20), cx + s(20), cy + s(20)), start=-90, end=10, fill=c)
    elif kind == "savings":
        d.rounded_rectangle((cx - s(20), cy - s(8), cx + s(20), cy + s(18)), radius=s(10), outline=c, width=s(4))
        d.ellipse((cx - s(4), cy + s(2), cx + s(4), cy + s(10)), fill=c)
        d.arc((cx - s(12), cy - s(14), cx + s(12), cy + s(4)), start=200, end=340, fill=c, width=s(4))
    elif kind == "grid":
        for gx in (-s(17), s(3)):
            for gy in (-s(17), s(3)):
                d.rounded_rectangle((cx + gx, cy + gy, cx + gx + s(14), cy + gy + s(14)), radius=s(4), fill=c)


def main():
    ap = argparse.ArgumentParser(description="Generate Lobby Ledger's brand images.")
    ap.add_argument("--only", choices=("icons", "hero"), default=None)
    args = ap.parse_args()
    if args.only in (None, "icons"):
        make_icons()
    if args.only in (None, "hero"):
        make_hero()


if __name__ == "__main__":
    main()
