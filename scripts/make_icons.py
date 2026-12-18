#!/usr/bin/env python3
"""Draws every Lobby Ledger brand image from code (v0.4.0 mark set).

One mark, one palette. The mark is The Lobby's pointed Persian arch, now
drawn as a solid gold portal with a crisp inner cut, three rising ledger bars
standing on a plinth and a four-point coral spark. Everything is geometry
(no source photo), rendered at 3x-4x and downsampled with LANCZOS.

Geometry lives in one place (the constants below) and is shared by the PNG
renderer, the SVG writer and the Flutter CustomPainter in
lib/src/widgets/lobby_mark.dart, so the launcher icon, the in-app mark and
the vector master always match.

Outputs, relative to the project root:
  brand/icon-master.png                       1024x1024  tile master
  brand/icon.svg                              1024x1024  vector tile master
  brand/mark.svg                              1024x1024  vector glyph, transparent
  brand/mark.png                              1024x1024  glyph, transparent
  brand/mark-mono.png                         1024x1024  single-colour glyph
  brand/logo-sheet.png                        2400x1700  brand sheet
  assets/app_icon.png                         1024x1024  in-app brand mark
  assets/splash_logo.png                      1024x1024  transparent mark
  android/.../drawable-nodpi/splash_logo.png  1152x1152  Android 12 splash icon
  android/.../mipmap-*/ic_launcher.png        48..192    legacy launcher icons
  android/.../mipmap-*/ic_launcher_foreground.png  108..432 adaptive foreground
  android/.../mipmap-*/ic_launcher_monochrome.png  108..432 themed icon layer
  docs/lobby-ledger-hero.png                  1440x2800  phone mockup

Usage:  python3 scripts/make_icons.py [--only icons|sheet|hero]
Requires Pillow (with libraqm for the Persian text) and numpy.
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
TEXT_SECONDARY = (182, 190, 206)
TEXT_MUTED = (138, 148, 166)
GOLD = (247, 194, 107)
GOLD_DEEP = (224, 142, 43)
GOLD_LIGHT = (255, 231, 189)
CORAL = (255, 122, 89)
ROSE = (244, 114, 182)
MINT = (62, 224, 161)
VIOLET = (167, 139, 250)

# ------------------------------------------------------------------ geometry
#
# The v0.4 mark in a 0..1 unit square. Kept in sync with LobbyMarkPainter.
ARCH_OUT_LEFT, ARCH_OUT_RIGHT = 0.220, 0.780
ARCH_OUT_SHOULDER, ARCH_OUT_APEX = 0.455, 0.150
ARCH_IN_LEFT, ARCH_IN_RIGHT = 0.312, 0.688
ARCH_IN_SHOULDER, ARCH_IN_APEX = 0.470, 0.255
ARCH_BASE = 0.760
ARCH_CTRL_DROP = 0.132      # shoulder -> first control point, y
ARCH_CTRL_SQUEEZE = 0.58    # how far the shoulder control pulls toward 0.5
ARCH_CTRL_RISE = 0.082      # apex -> second control point, y
PLINTH = (0.155, 0.742, 0.845, 0.828, 0.043)  # x0, y0, x1, y1, radius
BARS = ((0.402, 0.585), (0.500, 0.505), (0.598, 0.425))  # cx, top
BAR_W = 0.070
BAR_BOTTOM = 0.774
SPARK = (0.792, 0.178, 0.060, 0.019)  # cx, cy, r_out, r_in
MARK_BBOX = (0.145, 0.105, 0.862, 0.838)


def _rgb(c):
    return tuple(int(v) for v in c[:3])


def _rgba(c, a=255):
    return (int(c[0]), int(c[1]), int(c[2]), int(a))


def _mix(c1, c2, t):
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(3))


def _hex(code):
    code = code.lstrip("#")
    return tuple(int(code[i:i + 2], 16) for i in (0, 2, 4))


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


def spark_points(cx, cy, r_out, r_in, n=14):
    """Four-point spark with concave sides; one point straight up."""
    pts = []
    for i in range(4):
        a0 = -math.pi / 2 + i * math.pi / 2
        a1 = a0 + math.pi / 2
        p0 = (cx + math.cos(a0) * r_out, cy + math.sin(a0) * r_out)
        p1 = (cx + math.cos(a1) * r_out, cy + math.sin(a1) * r_out)
        ctrl = (cx + math.cos(a0 + math.pi / 4) * r_in * 1.55,
                cy + math.sin(a0 + math.pi / 4) * r_in * 1.55)
        pts += bezier_quad(p0, ctrl, p1, n)[:-1]
    return pts


def arch_ctrl(left_x, right_x, shoulder, apex):
    """The two cubic segments of the pointed arch: (c1, c2, c3, c4)."""
    mid = 0.5
    c1 = (left_x, shoulder - ARCH_CTRL_DROP)
    c2 = (mid - (mid - left_x) * ARCH_CTRL_SQUEEZE, apex + ARCH_CTRL_RISE)
    c3 = (mid + (right_x - mid) * ARCH_CTRL_SQUEEZE, apex + ARCH_CTRL_RISE)
    c4 = (right_x, shoulder - ARCH_CTRL_DROP)
    return c1, c2, c3, c4


def arch_points(left_x, right_x, shoulder, apex, n=56):
    c1, c2, c3, c4 = arch_ctrl(left_x, right_x, shoulder, apex)
    left_c = cubic_points((left_x, shoulder), c1, c2, (0.5, apex), n)
    right_c = cubic_points((0.5, apex), c3, c4, (right_x, shoulder), n)
    return [(left_x, ARCH_BASE), (left_x, shoulder)] + left_c[1:] + right_c[1:] + [(right_x, ARCH_BASE)]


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


def _rrect(draw, x0, y0, x1, y1, radius, fill=255):
    draw.rounded_rectangle((x0, y0, x1, y1), radius=radius, fill=fill)


def mark_masks(S):
    """The mark in a 0..1 unit square scaled to S.

    Returns (main_mask, spark_mask): the arch portal, plinth and rising bars
    land in main_mask; the coral spark gets its own mask.
    """
    main = _mask(S)
    d = ImageDraw.Draw(main)
    outer = [(x * S, y * S) for x, y in arch_points(ARCH_OUT_LEFT, ARCH_OUT_RIGHT, ARCH_OUT_SHOULDER, ARCH_OUT_APEX)]
    inner = [(x * S, y * S) for x, y in arch_points(ARCH_IN_LEFT, ARCH_IN_RIGHT, ARCH_IN_SHOULDER, ARCH_IN_APEX)]
    d.polygon(outer, fill=255)
    d.polygon(inner, fill=0)

    x0, y0, x1, y1, r = PLINTH
    _rrect(d, x0 * S, y0 * S, x1 * S, y1 * S, r * S)

    for cx, top in BARS:
        _rrect(d, (cx - BAR_W / 2) * S, top * S, (cx + BAR_W / 2) * S, BAR_BOTTOM * S, BAR_W / 2 * S)

    spark = _mask(S)
    ds = ImageDraw.Draw(spark)
    sx, sy, sr, si = SPARK
    ds.polygon([(x * S, y * S) for x, y in spark_points(sx, sy, sr, si)], fill=255)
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


def _layer(color_img, mask, opacity=1.0):
    layer = color_img.copy()
    if opacity < 1.0:
        mask = Image.fromarray((np.asarray(mask, dtype=np.float32) * opacity).astype(np.uint8), "L")
    layer.putalpha(mask)
    return layer


def _tile_backdrop(S):
    """The obsidian tile: deep indigo to ink with three soft lights."""
    B = 768
    bg = np.zeros((B, B, 3), dtype=np.float32)
    base = _diag_gradient(B, [(0.0, _hex("2A3A57")), (0.40, _hex("111A2B")), (1.0, _hex("04060A"))], 0.45)
    bg += np.asarray(base.convert("RGB"), dtype=np.float32)
    bg += _radial_glow(B, 0.50, 0.58, 0.40, GOLD, 0.36)
    bg += _radial_glow(B, 0.08, 0.92, 0.42, VIOLET, 0.22)
    bg += _radial_glow(B, 0.95, 0.05, 0.34, CORAL, 0.20)
    return Image.fromarray(np.clip(bg + 0.5, 0, 255).astype(np.uint8), "RGB").resize((S, S), Image.LANCZOS).convert("RGBA")


def _mark_layers(S, mono=False):
    """Gold gradient mark and spark layers at S x S."""
    main_mask, spark_mask = mark_masks(S)
    if mono:
        white = Image.new("RGBA", (S, S), (255, 255, 255, 255))
        out = _layer(white, main_mask)
        out.alpha_composite(_layer(white, spark_mask))
        return out, main_mask, spark_mask
    gold = _vertical_gradient(S, [
        (0.0, _hex("FFF6E4")),
        (0.20, _hex("FFDFA2")),
        (0.48, GOLD),
        (0.78, _hex("F0A24A")),
        (1.0, GOLD_DEEP),
    ])
    canvas = _layer(gold, main_mask)
    # Top-lit highlight on the upper third of the mark.
    hi_grad = _vertical_gradient(S, [(0.0, _hex("FFFFFF")), (0.30, _hex("FFFFFF")), (0.44, GOLD_LIGHT)])
    hi_mask = Image.fromarray(
        (np.asarray(main_mask, dtype=np.float32) * 0.26 * np.clip(1.0 - np.linspace(0, 1, S)[:, None] * 2.3, 0, 1)).astype(np.uint8),
        "L",
    )
    canvas.alpha_composite(_layer(hi_grad, hi_mask))
    spark_grad = _vertical_gradient(S, [(0.0, _hex("FFE3D6")), (1.0, CORAL)])
    canvas.alpha_composite(_layer(spark_grad, spark_mask))
    return canvas, main_mask, spark_mask


def render_icon(size=1024, ss=3):
    """The full icon (v0.4.0): obsidian squircle tile, warm gold glow behind
    a bolder solid arch portal, an embossed drop shadow, a lit glass bevel
    and a hairline gold rim."""
    S = size * ss
    canvas = _tile_backdrop(S)
    mark, main_mask, _ = _mark_layers(S)

    # Soft shadow under the mark: the mark shifted down-right and blurred.
    sh = Image.new("L", (S, S), 0)
    off_x, off_y = int(0.010 * S), int(0.020 * S)
    sh.paste(main_mask, (off_x, off_y))
    sh_small = sh.resize((S // 14, S // 14), Image.LANCZOS).resize((S, S), Image.LANCZOS)
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    shadow.putalpha(Image.fromarray((np.asarray(sh_small, dtype=np.float32) * 0.55).astype(np.uint8), "L"))
    canvas.alpha_composite(shadow)

    # Gold halo behind the mark.
    halo_small = main_mask.resize((S // 12, S // 12), Image.LANCZOS).resize((S, S), Image.LANCZOS)
    halo = Image.new("RGBA", (S, S), _rgba(GOLD, 255))
    halo.putalpha(Image.fromarray((np.asarray(halo_small, dtype=np.float32) * 0.30).astype(np.uint8), "L"))
    canvas.alpha_composite(halo)

    canvas.alpha_composite(mark)

    # Lit glass bevel just inside the edge: bright at the top, fading down.
    bevel = _ring_mask(S, inset_a=0.030, inset_b=0.044)
    bevel_grad = _vertical_gradient(S, [
        (0.0, _hex("FFFFFF")),
        (0.28, _hex("FFE7BD")),
        (0.55, GOLD),
        (1.0, _hex("FF7A59")),
    ])
    canvas.alpha_composite(_layer(bevel_grad, bevel, opacity=0.24))

    # Hairline ring just inside the tile edge.
    outer = squircle_alpha(S, inset=0.0)
    ring = _ring_mask(S, inset_a=0.0, inset_b=0.016)
    ring_grad = _vertical_gradient(S, [(0.0, _hex("FFF3DA")), (0.45, GOLD), (1.0, _hex("C77A1E"))])
    canvas.alpha_composite(_layer(ring_grad, ring, opacity=0.78))

    # Top-edge specular sliver.
    spec = _ring_mask(S, inset_a=0.004, inset_b=0.011)
    spec_mask = Image.fromarray(
        (np.asarray(spec, dtype=np.float32) * np.clip(1.0 - np.linspace(0, 1, S)[:, None] * 4.2, 0, 1) * 0.65).astype(np.uint8),
        "L",
    )
    canvas.alpha_composite(_layer(Image.new("RGBA", (S, S), (255, 255, 255, 255)), spec_mask))

    result = canvas.copy()
    result.putalpha(Image.fromarray(
        np.minimum(np.asarray(result.getchannel("A")), np.asarray(outer)).astype(np.uint8), "L"
    ))
    return result.resize((size, size), Image.LANCZOS)


def render_mark(size, scale=1.0, ss=4, mono=False, with_glow=False):
    """The mark alone on transparent, centred. scale 1.0 = like the icon tile."""
    S = size * ss
    canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    x0, y0, x1, y1 = MARK_BBOX
    bx0, by0, bx1, by1 = int(x0 * S), int(y0 * S), int(x1 * S), int(y1 * S)
    bw, bh = bx1 - bx0, by1 - by0
    target = S * scale
    k = min(target / bw, target / bh)
    nw, nh = int(bw * k), int(bh * k)
    ox, oy = (S - nw) // 2, (S - nh) // 2

    layers, main_mask, _ = _mark_layers(S, mono=mono)
    small = layers.crop((bx0, by0, bx1, by1)).resize((nw, nh), Image.LANCZOS)

    if with_glow and not mono:
        glow_mask = main_mask.crop((bx0, by0, bx1, by1)).resize((nw, nh), Image.LANCZOS)
        g_small = glow_mask.resize((max(2, nw // 10), max(2, nh // 10)), Image.LANCZOS).resize((nw, nh), Image.LANCZOS)
        glow = Image.new("RGBA", (nw, nh), _rgba(GOLD, 255))
        glow.putalpha(Image.fromarray((np.asarray(g_small, dtype=np.float32) * 0.35).astype(np.uint8), "L"))
        canvas.alpha_composite(glow, (ox, oy))

    canvas.alpha_composite(small, (ox, oy))
    return canvas.resize((size, size), Image.LANCZOS)


# ----------------------------------------------------------------------- svg

def _f(v):
    return f"{v:.4f}".rstrip("0").rstrip(".")


def _squircle_path(cx, cy, r, n=5.0, steps=160):
    pts = []
    for i in range(steps):
        t = 2 * math.pi * i / steps
        c, s = math.cos(t), math.sin(t)
        x = cx + r * (1 if c >= 0 else -1) * (abs(c) ** (2.0 / n))
        y = cy + r * (1 if s >= 0 else -1) * (abs(s) ** (2.0 / n))
        pts.append((x, y))
    d = "M " + " L ".join(f"{_f(x)} {_f(y)}" for x, y in pts) + " Z"
    return d


def _arch_svg(left_x, right_x, shoulder, apex):
    c1, c2, c3, c4 = arch_ctrl(left_x, right_x, shoulder, apex)
    return (
        f"M {_f(left_x)} {_f(ARCH_BASE)} L {_f(left_x)} {_f(shoulder)} "
        f"C {_f(c1[0])} {_f(c1[1])} {_f(c2[0])} {_f(c2[1])} 0.5 {_f(apex)} "
        f"C {_f(c3[0])} {_f(c3[1])} {_f(c4[0])} {_f(c4[1])} {_f(right_x)} {_f(shoulder)} "
        f"L {_f(right_x)} {_f(ARCH_BASE)} Z"
    )


def _spark_svg():
    sx, sy, sr, si = SPARK
    pts = spark_points(sx, sy, sr, si, n=8)
    return "M " + " L ".join(f"{_f(x)} {_f(y)}" for x, y in pts) + " Z"


def _mark_group(prefix="", fill_main="url(#gold)", fill_spark="url(#spark)", filter_attr=""):
    outer = _arch_svg(ARCH_OUT_LEFT, ARCH_OUT_RIGHT, ARCH_OUT_SHOULDER, ARCH_OUT_APEX)
    inner = _arch_svg(ARCH_IN_LEFT, ARCH_IN_RIGHT, ARCH_IN_SHOULDER, ARCH_IN_APEX)
    x0, y0, x1, y1, r = PLINTH
    parts = [f'<g {filter_attr}>']
    parts.append(f'<path d="{outer} {inner}" fill="{fill_main}" fill-rule="evenodd"/>')
    parts.append(
        f'<rect x="{_f(x0)}" y="{_f(y0)}" width="{_f(x1 - x0)}" height="{_f(y1 - y0)}" rx="{_f(r)}" fill="{fill_main}"/>'
    )
    for cx, top in BARS:
        parts.append(
            f'<rect x="{_f(cx - BAR_W / 2)}" y="{_f(top)}" width="{_f(BAR_W)}" height="{_f(BAR_BOTTOM - top)}" '
            f'rx="{_f(BAR_W / 2)}" fill="{fill_main}"/>'
        )
    parts.append(f'<path d="{_spark_svg()}" fill="{fill_spark}"/>')
    parts.append("</g>")
    return "\n  ".join(parts)


def _svg_defs(with_tile=True):
    defs = []
    if with_tile:
        defs.append(
            '<linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">'
            '<stop offset="0" stop-color="#2A3A57"/>'
            '<stop offset="0.4" stop-color="#111A2B"/>'
            '<stop offset="1" stop-color="#04060A"/></linearGradient>'
        )
        defs.append(
            '<radialGradient id="glowGold" cx="0.5" cy="0.58" r="0.56">'
            '<stop offset="0" stop-color="#F7C26B" stop-opacity="0.42"/>'
            '<stop offset="0.55" stop-color="#F7C26B" stop-opacity="0.10"/>'
            '<stop offset="1" stop-color="#F7C26B" stop-opacity="0"/></radialGradient>'
        )
        defs.append(
            '<radialGradient id="glowViolet" cx="0.08" cy="0.92" r="0.5">'
            '<stop offset="0" stop-color="#A78BFA" stop-opacity="0.30"/>'
            '<stop offset="1" stop-color="#A78BFA" stop-opacity="0"/></radialGradient>'
        )
        defs.append(
            '<radialGradient id="glowCoral" cx="0.95" cy="0.05" r="0.42">'
            '<stop offset="0" stop-color="#FF7A59" stop-opacity="0.28"/>'
            '<stop offset="1" stop-color="#FF7A59" stop-opacity="0"/></radialGradient>'
        )
        defs.append(f'<clipPath id="tile"><path d="{_squircle_path(512, 512, 512)}"/></clipPath>')
        defs.append(
            '<filter id="markShadow" x="-20%" y="-20%" width="140%" height="140%">'
            '<feDropShadow dx="0.012" dy="0.022" stdDeviation="0.016" flood-color="#000000" flood-opacity="0.55"/></filter>'
        )
    defs.append(
        '<linearGradient id="gold" x1="0" y1="0.1" x2="0" y2="0.85">'
        '<stop offset="0" stop-color="#FFF6E4"/><stop offset="0.2" stop-color="#FFDFA2"/>'
        '<stop offset="0.48" stop-color="#F7C26B"/><stop offset="0.78" stop-color="#F0A24A"/>'
        '<stop offset="1" stop-color="#E08E2B"/></linearGradient>'
    )
    defs.append(
        '<linearGradient id="spark" x1="0" y1="0" x2="0" y2="1">'
        '<stop offset="0" stop-color="#FFE3D6"/><stop offset="1" stop-color="#FF7A59"/></linearGradient>'
    )
    defs.append(
        '<linearGradient id="rim" x1="0" y1="0" x2="0" y2="1">'
        '<stop offset="0" stop-color="#FFF3DA"/><stop offset="0.45" stop-color="#F7C26B"/>'
        '<stop offset="1" stop-color="#C77A1E"/></linearGradient>'
    )
    defs.append(
        '<linearGradient id="topLight" x1="0" y1="0" x2="0" y2="1">'
        '<stop offset="0" stop-color="#FFFFFF" stop-opacity="0.35"/>'
        '<stop offset="0.40" stop-color="#FFFFFF" stop-opacity="0"/></linearGradient>'
    )
    return "  <defs>\n    " + "\n    ".join(defs) + "\n  </defs>"


def write_svgs():
    """The vector masters: icon.svg (tile), mark.svg (glyph), mark-mono.svg."""
    tile_svg = f"""<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <title>Lobby Ledger — app icon</title>
{_svg_defs(True)}
  <g clip-path="url(#tile)">
    <rect width="1024" height="1024" fill="url(#bg)"/>
    <rect width="1024" height="1024" fill="url(#glowGold)"/>
    <rect width="1024" height="1024" fill="url(#glowViolet)"/>
    <rect width="1024" height="1024" fill="url(#glowCoral)"/>
    <g transform="scale(1024)">
      {_mark_group(filter_attr='filter="url(#markShadow)"')}
    </g>
    <g clip-path="url(#tile)">
      <path d="{_squircle_path(512, 512, 496)}" fill="none" stroke="#FFFFFF" stroke-opacity="0.10" stroke-width="16"/>
    </g>
    <path d="{_squircle_path(512, 512, 503)}" fill="none" stroke="url(#rim)" stroke-opacity="0.78" stroke-width="17"/>
  </g>
</svg>
"""
    mark_svg = f"""<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <title>Lobby Ledger — mark</title>
{_svg_defs(False)}
  <g transform="scale(1024)">
    {_mark_group()}
  </g>
</svg>
"""
    mono_svg = f"""<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <title>Lobby Ledger — monochrome mark</title>
  <g transform="scale(1024)">
    {_mark_group(fill_main="#FFFFFF", fill_spark="#FFFFFF")}
  </g>
</svg>
"""
    for name, body in (("icon.svg", tile_svg), ("mark.svg", mark_svg), ("mark-mono.svg", mono_svg)):
        path = os.path.join(ROOT, "brand", name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(body)
        print("wrote", os.path.relpath(path, ROOT))


# ------------------------------------------------------------------- writers

def _save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, "PNG")
    print("wrote", os.path.relpath(path, ROOT), img.size)


def make_icons():
    master = render_icon(1024)
    _save(master, os.path.join(ROOT, "brand", "icon-master.png"))
    _save(master, os.path.join(ROOT, "assets", "app_icon.png"))
    _save(render_mark(1024, scale=0.90), os.path.join(ROOT, "brand", "mark.png"))
    _save(render_mark(1024, scale=0.90, mono=True), os.path.join(ROOT, "brand", "mark-mono.png"))
    write_svgs()

    splash = render_mark(1024, scale=0.86, with_glow=True)
    _save(splash, os.path.join(ROOT, "assets", "splash_logo.png"))

    android_splash = render_mark(1152, scale=0.52)
    _save(android_splash, os.path.join(RES, "drawable-nodpi", "splash_logo.png"))

    # Legacy square launcher icons.
    for folder, px in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        icon = master.resize((px, px), Image.LANCZOS)
        _save(icon, os.path.join(RES, "mipmap-" + folder, "ic_launcher.png"))

    # Adaptive icon foreground: the mark on transparent, inside the 66/108
    # safe zone of the 108dp canvas. A monochrome layer rides along for
    # Android 13+ themed icons.
    for folder, px in (("mdpi", 108), ("hdpi", 162), ("xhdpi", 216), ("xxhdpi", 324), ("xxxhdpi", 432)):
        fg = render_mark(px, scale=0.72)
        _save(fg, os.path.join(RES, "mipmap-" + folder, "ic_launcher_foreground.png"))
        mono = render_mark(px, scale=0.72, mono=True)
        _save(mono, os.path.join(RES, "mipmap-" + folder, "ic_launcher_monochrome.png"))


# --------------------------------------------------------------------- sheet

def _panel(draw, img, x0, y0, x1, y1, radius, fill, outline=None, width=2):
    draw.rounded_rectangle((x0, y0, x1, y1), radius=radius, fill=fill, outline=outline, width=width)


def make_logo_sheet():
    """brand/logo-sheet.png — the v0.4.0 identity on one board."""
    W, H = 2400, 1790
    K = 2
    SW, SH = W * K, H * K

    def s(v):
        return int(round(v * K))

    img = Image.new("RGBA", (SW, SH), _rgba(INK))
    # backdrop wash
    bg = np.zeros((SH, SW, 3), dtype=np.float32)
    t = np.linspace(0.0, 1.0, SH, dtype=np.float32)[:, None]
    cols = np.array([[0x14, 0x1C, 0x2C], [0x0A, 0x0E, 0x17], [0x04, 0x06, 0x0A]], dtype=np.float32)
    for c in range(3):
        bg[:, :, c] = np.interp(t[:, 0], [0.0, 0.35, 1.0], cols[:, c])[:, None]
    yy, xx = np.mgrid[0:SH, 0:SW].astype(np.float32)
    nx, ny = xx / SW, yy / SH
    for cx, cy, rad, col, strength in ((0.90, 0.04, 0.5, GOLD, 0.30), (0.05, 0.95, 0.6, VIOLET, 0.16), (0.55, 0.75, 0.6, CORAL, 0.10)):
        d = np.sqrt((nx - cx) ** 2 + ((ny - cy) * (SH / SW)) ** 2)
        a = strength * np.exp(-(d / rad) ** 2)
        for c in range(3):
            bg[:, :, c] += a * col[c]
    img = Image.fromarray(np.clip(bg + 0.5, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    d = ImageDraw.Draw(img, "RGBA")

    lat = lambda px, bold=False: ImageFont.truetype(_find_latin(bold), s(px))
    fa_b = lambda px: ImageFont.truetype(_find_font(True), s(px))
    fa_r = lambda px: ImageFont.truetype(_find_font(False), s(px))

    # Header
    d.text((s(96), s(84)), "LOBBY LEDGER", font=lat(54, True), fill=_rgba(TEXT_PRIMARY))
    d.text((s(96), s(152)), "Brand sheet · v0.4.0 · The Lobby", font=lat(26), fill=_rgba(TEXT_SECONDARY))
    d.text((s(W - 96), s(88)), "لابی حساب", font=fa_b(66), fill=_rgba(GOLD_LIGHT), anchor="ra", direction="rtl", language="fa")
    d.text((s(W - 96), s(168)), "نشان تازه، طاق و ستون‌ها و جرقه", font=fa_r(28), fill=_rgba(TEXT_SECONDARY), anchor="ra", direction="rtl", language="fa")

    # Big tile
    tile = render_icon(512)
    img.alpha_composite(tile, (s(96), s(250)))
    _panel(d, img, s(96), s(250), s(608), s(762), s(40), None, _rgba(GOLD, 90), s(2))

    # Title block beside it
    d.text((s(672), s(276)), "The mark", font=lat(34, True), fill=_rgba(GOLD))
    lines = [
        "A pointed Persian arch drawn as a solid gold portal with a crisp inner cut,",
        "three rising ledger bars on a plinth, and a four-point coral spark — on an",
        "obsidian squircle with a lit glass bevel and a hairline gold rim.",
    ]
    for i, ln in enumerate(lines):
        d.text((s(672), s(330 + i * 42)), ln, font=lat(25), fill=_rgba(TEXT_SECONDARY))

    # Geometry spec box
    _panel(d, img, s(672), s(474), s(1148), s(762), s(30), _rgba(SURFACE, 210), _rgba(OUTLINE, 255), s(2))
    d.text((s(704), s(500)), "Geometry (unit square)", font=lat(24, True), fill=_rgba(TEXT_PRIMARY))
    spec = [
        "arch out   0.220 – 0.780 · apex 0.150",
        "arch in    0.312 – 0.688 · apex 0.255",
        "plinth     0.155 – 0.845 · y 0.742 – 0.828",
        "bars       0.402 / 0.500 / 0.598 · w 0.070",
        "spark      0.792, 0.178 · r 0.060",
    ]
    for i, ln in enumerate(spec):
        d.text((s(704), s(542 + i * 40)), ln, font=lat(23), fill=_rgba(TEXT_SECONDARY))

    # Mark variants row
    y0 = 830
    d.text((s(96), s(y0)), "Mark on transparent · monochrome · adaptive", font=lat(30, True), fill=_rgba(TEXT_PRIMARY))
    cards = [
        ("Mark", render_mark(240, scale=0.92)),
        ("Monochrome", render_mark(240, scale=0.92, mono=True)),
    ]
    for i, (label, pic) in enumerate(cards):
        cx0 = s(96 + i * 300)
        _panel(d, img, cx0, s(y0 + 54), cx0 + s(260), s(y0 + 314), s(32), _rgba(SURFACE, 170), _rgba(OUTLINE, 255), s(2))
        img.alpha_composite(pic.resize((s(220), s(220)), Image.LANCZOS), (cx0 + s(20), s(y0 + 74)))
        d.text((cx0 + s(130), s(y0 + 322)), label, font=lat(23), fill=_rgba(TEXT_SECONDARY), anchor="ma")

    # Adaptive composite previews (circle, squircle, rounded square)
    for j, label in enumerate(("Circle", "Squircle", "Rounded")):
        cx0 = s(700 + j * 300)
        _panel(d, img, cx0, s(y0 + 54), cx0 + s(260), s(y0 + 314), s(32), _rgba(SURFACE, 170), _rgba(OUTLINE, 255), s(2))
        comp = _adaptive_preview(220)
        if j == 0:
            m = Image.new("L", comp.size, 0)
            ImageDraw.Draw(m).ellipse((0, 0, comp.size[0] - 1, comp.size[1] - 1), fill=255)
        elif j == 1:
            m = squircle_alpha(comp.size[0], n=5.0)
        else:
            m = Image.new("L", comp.size, 0)
            ImageDraw.Draw(m).rounded_rectangle((0, 0, comp.size[0] - 1, comp.size[1] - 1), radius=int(comp.size[0] * 0.24), fill=255)
        comp.putalpha(m)
        img.alpha_composite(comp, (cx0 + s(20), s(y0 + 74)))
        d.text((cx0 + s(130), s(y0 + 322)), label, font=lat(23), fill=_rgba(TEXT_SECONDARY), anchor="ma")

    # Size ladder
    y1 = 1230
    d.text((s(96), s(y1)), "Launcher sizes — 192 down to 32 px", font=lat(30, True), fill=_rgba(TEXT_PRIMARY))
    _panel(d, img, s(96), s(y1 + 54), s(W - 96), s(y1 + 310), s(34), _rgba(SURFACE, 150), _rgba(OUTLINE, 255), s(2))
    x = 160
    for px in (192, 144, 96, 72, 64, 48, 32):
        small = render_icon(px)
        img.alpha_composite(small, (s(x), s(y1 + 116 + (192 - px) // 2)))
        d.text((s(x + px // 2), s(y1 + 250)), f"{px}", font=lat(20), fill=_rgba(TEXT_MUTED), anchor="ma")
        x += px + 62

    # Splash lockup
    _panel(d, img, s(W - 560), s(y1 + 54), s(W - 96), s(y1 + 310), s(34), _rgba(_hex("07090D"), 255), _rgba(OUTLINE, 255), s(2))
    sp = render_mark(240, scale=0.68)
    img.alpha_composite(sp.resize((s(150), s(150)), Image.LANCZOS), (s(W - 506), s(y1 + 78)))
    d.text((s(W - 310), s(y1 + 116)), "Lobby Ledger", font=lat(34, True), fill=_rgba(TEXT_PRIMARY))
    d.text((s(W - 310), s(y1 + 168)), "لابی حساب", font=fa_b(36), fill=_rgba(GOLD), anchor="la", direction="rtl", language="fa")
    d.text((s(W - 310), s(y1 + 226)), "Splash mark", font=lat(21), fill=_rgba(TEXT_MUTED))

    # Palette
    y2 = 1596
    d.text((s(96), s(y2)), "Palette", font=lat(28, True), fill=_rgba(TEXT_PRIMARY))
    pal = [
        ("Ink", "04060A"), ("Surface", "10151F"), ("Gold", "F7C26B"),
        ("Gold deep", "E08E2B"), ("Gold light", "FFE7BD"), ("Coral", "FF7A59"),
        ("Mint", "3EE0A1"), ("Violet", "A78BFA"),
    ]
    x = 96
    for name, hx in pal:
        _panel(d, img, s(x), s(y2 + 46), s(x + 176), s(y2 + 92), s(14), _rgba(_hex(hx), 255), (255, 255, 255, 40), s(2))
        d.text((s(x), s(y2 + 100)), name, font=lat(20, True), fill=_rgba(TEXT_PRIMARY))
        d.text((s(x), s(y2 + 126)), "#" + hx, font=lat(18), fill=_rgba(TEXT_MUTED))
        x += 268

    out = os.path.join(ROOT, "docs", "brand", "logo-sheet.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    img.resize((W, H), Image.LANCZOS).save(out, "PNG")
    print("wrote", os.path.relpath(out, ROOT), (W, H))


def _adaptive_preview(px, ss=2):
    """Foreground over the adaptive background gradient, as Android composes it."""
    S = px * ss
    t = np.linspace(0.0, 1.0, S, dtype=np.float32)[:, None]
    cols = np.array([[0x22, 0x2F, 0x49], [0x10, 0x17, 0x25], [0x05, 0x07, 0x0B]], dtype=np.float32)
    arr = np.zeros((S, S, 4), dtype=np.uint8)
    for c in range(3):
        arr[:, :, c] = np.interp(t[:, 0], [0.0, 0.5, 1.0], cols[:, c])[:, None]
    arr[:, :, 3] = 255
    base = Image.fromarray(arr, "RGBA")
    fg = render_mark(S, scale=0.72)
    base.alpha_composite(fg)
    # Adaptive layers are 108dp; the launcher shows the central 72dp.
    crop = int(round(S * 72 / 108))
    off = (S - crop) // 2
    base = base.crop((off, off, off + crop, off + crop))
    return base.resize((px, px), Image.LANCZOS)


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
    ap.add_argument("--only", choices=("icons", "sheet", "hero"), default=None)
    args = ap.parse_args()
    if args.only in (None, "icons"):
        make_icons()
    if args.only in (None, "sheet"):
        make_logo_sheet()
    if args.only in (None, "hero"):
        make_hero()


if __name__ == "__main__":
    main()
