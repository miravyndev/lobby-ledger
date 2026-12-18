#!/usr/bin/env python3
"""High-resolution design boards for Lobby Ledger v0.4.0, drawn from code.

Each board is a 1440x3120 PNG showing the redesigned screen inside a
titanium-framed phone (Galaxy-class handset, matching the hero mockup):

  docs/design/home.png       the balance hero, 7-day strip, quick actions
  docs/design/rates.png      the live rates screen (fiat + crypto)
  docs/design/reports.png    reports: donut, six-month bars, categories
  docs/lobby-ledger-hero.png  the home board reused as the README hero
                              (1440x2800, slightly shorter frame)

All numbers on the boards are the ones the live endpoints answered while this
build was made (18 Dec 2026): market USD 286,500 Toman (official 190,610),
EUR 310,420 (official 204,214), AED 78,881 (official 51,902), TRY 5,640
(official 3,709), BTC $43,975, ETH $1,428, USDT $0.999 (293,825 Toman),
TON $0.74; Bahar Azadi coin 248,600,000 Toman, Emami 253,975,000, 18K gram
25,140,800.

Usage:  python3 scripts/make_design_boards.py
Requires Pillow with libraqm (for the Persian text) and numpy.
"""

from __future__ import annotations

import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_icons as mi  # noqa: E402

ROOT = mi.ROOT

INK = (4, 6, 10)
SURFACE = (16, 21, 31)
SURFACE_HIGH = (24, 32, 49)
OUTLINE = (37, 48, 70)
TEXT = (248, 244, 234)
TEXT2 = (182, 190, 206)
MUTED = (138, 148, 166)
GOLD = (247, 194, 107)
GOLD_DEEP = (224, 142, 43)
CORAL = (255, 122, 89)
MINT = (62, 224, 161)
RED = (255, 107, 122)
VIOLET = (167, 139, 250)
BLUE = (96, 165, 250)


def _rgba(c, a=255):
    return (int(c[0]), int(c[1]), int(c[2]), int(a))


class Board:
    def __init__(self, width=1440, height=3120, scale=2):
        self.W = width
        self.H = height
        self.K = scale
        self.img = Image.new("RGB", (width * scale, height * scale), INK)
        self._backdrop()
        self._fonts = {}
        arabic_bold = mi._find_font(True)
        arabic = mi._find_latin(False)
        latin_bold = mi._find_latin(True)
        latin = mi._find_latin(False)
        self.paths = {
            "fa_bold": arabic_bold,
            "fa": mi._find_font(False),
            "latin_bold": latin_bold,
            "latin": latin,
            "body": arabic,
        }

    # ------------------------------------------------------------ primitives
    def s(self, v):
        return int(round(v * self.K))

    def font(self, kind, px):
        key = (kind, px)
        if key not in self._fonts:
            path = self.paths.get(kind)
            self._fonts[key] = ImageFont.truetype(path, self.s(px)) if path else ImageFont.load_default()
        return self._fonts[key]

    def _backdrop(self):
        w, h = self.img.size
        g = mi._diag_gradient(h, [(0.0, mi._hex("141C2B")), (0.35, mi._hex("0A0E17")), (1.0, mi._hex("04060A"))], 0.25)
        # diagonal gradient is square; build a vertical one at width x height instead
        arr = np.zeros((h, w, 3), dtype=np.float32)
        t = np.linspace(0.0, 1.0, h, dtype=np.float32)[:, None]
        cols = np.array([[0x14, 0x1C, 0x2B], [0x0A, 0x0E, 0x17], [0x04, 0x06, 0x0A]], dtype=np.float32)
        for c in range(3):
            arr[:, :, c] = np.interp(t[:, 0], [0.0, 0.35, 1.0], cols[:, c])[:, None]
        # radial glows
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        nx = xx / w
        ny = yy / h
        def glow(cx, cy, rad, col, strength):
            d = np.sqrt((nx - cx) ** 2 + (ny - cy * (h / w)) ** 2)
            a = strength * np.exp(-(d / rad) ** 2)
            for c in range(3):
                arr[:, :, c] += a * col[c]
        glow(0.92, -0.04, 0.55, GOLD, 0.26)
        glow(0.04, 0.72, 0.60, CORAL, 0.12)
        glow(0.10, 0.22, 0.45, VIOLET, 0.10)
        self.img = Image.fromarray(np.clip(arr + 0.5, 0, 255).astype(np.uint8), "RGB")
        self.d = ImageDraw.Draw(self.img, "RGBA")

    def text(self, xy, txt, kind, px, fill, anchor="ra", rtl=True):
        fillv = _rgba(fill) if len(fill) == 3 else _rgba(fill) if len(fill) == 3 else fill
        if len(fill) == 4:
            fillv = fill
        if not rtl:
            self.d.text(
                (self.s(xy[0]), self.s(xy[1])),
                txt,
                font=self.font(kind, px),
                fill=fillv,
                anchor=anchor,
                direction="ltr",
                language="en",
            )
            return
        # Persian text: DroidKufi carries the Arabic block but not ASCII
        # punctuation, so shape it in runs and fall back to DroidSans for
        # punctuation and Latin letters.
        txt = txt.replace(",", "٬").replace(".", "٫")
        bold = kind in ("fa_bold", "latin_bold")
        ar_font = self.font("fa_bold" if bold else "fa", px)
        la_font = self.font("latin_bold" if bold else "latin", px)

        def is_ar(ch):
            o = ord(ch)
            return (
                0x0600 <= o <= 0x06FF
                or 0x0750 <= o <= 0x077F
                or 0xFB50 <= o <= 0xFEFF
            )

        tokens = []
        for ch in txt:
            a = is_ar(ch)
            if ch == " ":
                if tokens:
                    tokens[-1][0] += ch
                    tokens[-1][2] += 1
                else:
                    tokens.append([ch, a, 1])
            elif tokens and tokens[-1][1] == a:
                tokens[-1][0] += ch
            else:
                tokens.append([ch, a, 0])
        widths = [(ar_font if a else la_font).getlength(t) for t, a, _ in tokens]
        total = sum(widths)
        x_px = self.s(xy[0])
        y_px = self.s(xy[1])
        first = anchor[0]
        if first == "r":
            cursor = x_px
        elif first == "m":
            cursor = x_px + total / 2
        else:
            cursor = x_px + total
        vertical = "m" if anchor[1] == "m" else "a"
        for (tok, a, _), w in zip(tokens, widths):
            out = tok
            self.d.text(
                (cursor, y_px),
                out,
                font=ar_font if a else la_font,
                fill=fillv,
                anchor="r" + vertical,
                direction="rtl" if a else "ltr",
                language="fa" if a else "en",
            )
            cursor -= w

    def card(self, box, radius=56, tint=None, border=None, top_alpha=0.09, elevate=False):
        x0, y0, x1, y1 = [self.s(v) for v in box]
        r = self.s(radius)
        if elevate:
            sh = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
            sd = ImageDraw.Draw(sh)
            sd.rounded_rectangle((x0, y0 + self.s(18), x1, y1 + self.s(18)), radius=r, fill=(0, 0, 0, 120))
            from PIL import ImageFilter
            sh = sh.filter(ImageFilter.GaussianBlur(self.s(22)))
            self.img.paste(sh.convert("RGB"), (0, 0), sh)
            self.d = ImageDraw.Draw(self.img, "RGBA")
        # gradient layer inside rounded mask
        layer = Image.new("RGBA", (x1 - x0 + 2, y1 - y0 + 2), (0, 0, 0, 0))
        ga = np.zeros((y1 - y0 + 2, x1 - x0 + 2, 4), dtype=np.float32)
        t = np.linspace(0, 1, y1 - y0 + 2, dtype=np.float32)[:, None]
        s = np.linspace(0, 1, x1 - x0 + 2, dtype=np.float32)[None, :]
        mix = (t * 0.55 + s * 0.45)
        base_col = np.array(tint or (255, 255, 255), dtype=np.float32)
        ga[:, :, 0:3] = base_col[None, None, :]
        ga[:, :, 3] = (top_alpha * 255 * (1.0 - mix) + 0.035 * 255 * mix)
        layer = Image.fromarray(np.clip(ga, 0, 255).astype(np.uint8), "RGBA")
        mask = Image.new("L", layer.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, layer.size[0] - 1, layer.size[1] - 1), radius=r, fill=255)
        layer.putalpha(Image.fromarray(
            np.minimum(np.asarray(layer.getchannel("A")), np.asarray(mask)).astype(np.uint8), "L"
        ))
        self.img.paste(layer, (x0, y0), layer)
        self.d = ImageDraw.Draw(self.img, "RGBA")
        bc = border if border is not None else (255, 255, 255, 26)
        self.d.rounded_rectangle((x0, y0, x1, y1), radius=r, outline=_rgba(bc) if len(bc) == 3 else bc, width=max(1, self.s(1.4)))

    def panel(self, box, radius=32, fill=(0, 0, 0, 54), border=(255, 255, 255, 20)):
        x0, y0, x1, y1 = [self.s(v) for v in box]
        self.d.rounded_rectangle((x0, y0, x1, y1), radius=self.s(radius), fill=_rgba(fill) if len(fill) == 3 else fill,
                                 outline=_rgba(border) if len(border) == 3 else border, width=max(1, self.s(1.2)))

    def circle(self, cx, cy, r, fill=(255, 255, 255, 20), outline=None, width=1.4):
        box = (self.s(cx - r), self.s(cy - r), self.s(cx + r), self.s(cy + r))
        self.d.ellipse(box, fill=_rgba(fill) if len(fill) == 3 else fill,
                       outline=(_rgba(outline) if len(outline) == 3 else outline) if outline else None,
                       width=max(1, self.s(width)))

    def squircle_icon(self, cx, cy, size, color, kind):
        x0, y0 = cx - size / 2, cy - size / 2
        x1, y1 = cx + size / 2, cy + size / 2
        self.d.rounded_rectangle(
            (self.s(x0), self.s(y0), self.s(x1), self.s(y1)), radius=self.s(size * 0.34),
            fill=_rgba(color, 46), outline=_rgba(color, 110), width=max(1, self.s(1.4)),
        )
        r = size * 0.26
        w = max(2, self.s(size * 0.075))
        col = _rgba(color)
        if kind == "up":  # income arrow (south-west, RTL feel is fine as a symbol)
            self.d.line((self.s(cx + r * 0.6), self.s(cy - r * 0.6), self.s(cx - r * 0.6), self.s(cy + r * 0.6)), fill=col, width=w)
            self.d.line((self.s(cx - r * 0.6), self.s(cy + r * 0.6), self.s(cx - r * 0.6), self.s(cy - r * 0.1)), fill=col, width=w)
            self.d.line((self.s(cx - r * 0.6), self.s(cy + r * 0.6), self.s(cx + r * 0.1), self.s(cy + r * 0.6)), fill=col, width=w)
        elif kind == "down":
            self.d.line((self.s(cx - r * 0.6), self.s(cy - r * 0.6), self.s(cx + r * 0.6), self.s(cy + r * 0.6)), fill=col, width=w)
            self.d.line((self.s(cx + r * 0.6), self.s(cy + r * 0.6), self.s(cx + r * 0.6), self.s(cy - r * 0.1)), fill=col, width=w)
            self.d.line((self.s(cx + r * 0.6), self.s(cy + r * 0.6), self.s(cx - r * 0.1), self.s(cy + r * 0.6)), fill=col, width=w)
        elif kind == "swap":
            self.d.line((self.s(cx - r), self.s(cy - r * 0.35), self.s(cx + r), self.s(cy - r * 0.35)), fill=col, width=w)
            self.d.line((self.s(cx + r), self.s(cy + r * 0.35), self.s(cx - r), self.s(cy + r * 0.35)), fill=col, width=w)
        elif kind == "cash":
            self.d.rounded_rectangle((self.s(cx - r), self.s(cy - r * 0.7), self.s(cx + r), self.s(cy + r * 0.7)),
                                     radius=self.s(r * 0.35), outline=col, width=w)
        elif kind == "coin":
            self.circle(cx, cy, r * 0.9, fill=(0, 0, 0, 0), outline=color, width=size * 0.055)
            self.text((cx, cy - size * 0.005), "$", "latin_bold", size * 0.30, color, anchor="mm", rtl=False)
        elif kind == "chart":
            self.d.line((self.s(cx - r), self.s(cy + r * 0.7), self.s(cx - r), self.s(cy - r * 0.2)), fill=col, width=w)
            self.d.line((self.s(cx), self.s(cy + r * 0.7), self.s(cx), self.s(cy - r * 0.7)), fill=col, width=w)
            self.d.line((self.s(cx + r), self.s(cy + r * 0.7), self.s(cx + r), self.s(cy - r * 0.1)), fill=col, width=w)
        elif kind == "food":
            self.circle(cx, cy, r * 0.75, fill=(0, 0, 0, 0), outline=color, width=size * 0.055)
        elif kind == "home":
            self.d.polygon([(self.s(cx - r), self.s(cy)), (self.s(cx), self.s(cy - r * 0.9)), (self.s(cx + r), self.s(cy))], outline=col, width=w)
            self.d.rectangle((self.s(cx - r * 0.6), self.s(cy), self.s(cx + r * 0.6), self.s(cy + r * 0.8)), outline=col, width=w)
        elif kind == "dot":
            self.circle(cx, cy, r * 0.5, fill=color)
        elif kind == "lock":
            self.d.rounded_rectangle((self.s(cx - r * 0.7), self.s(cy - r * 0.2), self.s(cx + r * 0.7), self.s(cy + r * 0.8)),
                                     radius=self.s(r * 0.25), outline=col, width=w)
            self.d.arc((self.s(cx - r * 0.45), self.s(cy - r * 0.9), self.s(cx + r * 0.45), self.s(cy + r * 0.25)), 180, 360, fill=col, width=w)
        elif kind == "gear":
            self.circle(cx, cy, r * 0.85, fill=(0, 0, 0, 0), outline=color, width=size * 0.055)
            self.circle(cx, cy, r * 0.32, fill=(0, 0, 0, 0), outline=color, width=size * 0.055)
        elif kind == "refresh":
            self.d.arc((self.s(cx - r), self.s(cy - r), self.s(cx + r), self.s(cy + r)), 40, 330, fill=col, width=w)

    def mark(self, cx, cy, size, color=GOLD):
        m = mi.render_mark(self.s(size), scale=0.9)
        if color != GOLD:
            tint = Image.new("RGBA", m.size, _rgba(color, 255))
            alpha = m.getchannel("A")
            tint.putalpha(alpha)
            m = tint
        self.img.paste(m, (self.s(cx - size / 2), self.s(cy - size / 2)), m)
        self.d = ImageDraw.Draw(self.img, "RGBA")

    def arch_watermark(self, cx, cy, size, color=GOLD, alpha=26):
        w = h = self.s(size)
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        for i in range(4):
            k = i * 0.11
            l = (0.06 + k) * w
            r = (0.94 - k) * w
            bottom = (0.98 - i * 0.02) * h
            shoulder = (0.46 + k * 0.5) * h
            apex = (0.10 + k * 0.9) * h
            pts = []
            for j in range(21):
                u = j / 20
                pts.append((l + (w * 0.5 - l) * (u ** 1.8), shoulder - (shoulder - apex) * (1 - (1 - u) ** 2)))
            pts = pts + [(w - x, y) for (x, y) in reversed(pts)]
            ld.line(pts, fill=_rgba(color, alpha if i == 0 else int(alpha * 0.7)), width=max(1, self.s(2 - i * 0.3)))
        self.img.paste(layer, (self.s(cx - size / 2), self.s(cy - size / 2)), layer)
        self.d = ImageDraw.Draw(self.img, "RGBA")

    def bar(self, x0, y0, x1, y1, radius, colors):
        """Horizontal rounded bar with a left-to-right two-colour gradient."""
        w = self.s(x1 - x0)
        h = max(1, self.s(y1 - y0))
        grad = np.zeros((h, w, 4), dtype=np.uint8)
        t = np.linspace(0, 1, w, dtype=np.float32)
        c1 = np.array(colors[0], dtype=np.float32)
        c2 = np.array(colors[1], dtype=np.float32)
        grad[:, :, 0] = (c1[0] * (1 - t) + c2[0] * t)[None, :]
        grad[:, :, 1] = (c1[1] * (1 - t) + c2[1] * t)[None, :]
        grad[:, :, 2] = (c1[2] * (1 - t) + c2[2] * t)[None, :]
        grad[:, :, 3] = 255
        img = Image.fromarray(grad, "RGBA")
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=min(self.s(radius), h // 2), fill=255)
        img.putalpha(mask)
        self.img.paste(img, (self.s(x0), self.s(y0)), img)
        self.d = ImageDraw.Draw(self.img, "RGBA")

    def status_bar(self):
        self.text((112, 74), "۱۵:۱۶", "fa_bold", 30, TEXT, anchor="lm")
        # signal dots + battery
        for i in range(4):
            self.d.rounded_rectangle((self.s(1180 + i * 14), self.s(62 + (3 - i) * 5), self.s(1188 + i * 14), self.s(86)),
                                     radius=self.s(3), fill=_rgba(TEXT, 200))
        self.d.rounded_rectangle((self.s(1250), self.s(62), self.s(1312), self.s(88)), radius=self.s(9), outline=_rgba(TEXT, 180), width=self.s(2))
        self.d.rounded_rectangle((self.s(1256), self.s(68), self.s(1296), self.s(82)), radius=self.s(5), fill=_rgba(MINT, 230))
        # camera punch hole
        self.circle(self.W // 2, 66, 20, fill=(2, 3, 5, 255))

    def dock(self, active=0, add=True):
        x0, y0, x1, y1 = 34, self.H - 236, self.W - 34, self.H - 48
        self.card((x0, y0, x1, y1), radius=80, tint=(30, 40, 58), top_alpha=0.42, border=(255, 255, 255, 34), elevate=True)
        labels = ["خانه", "تراکنش‌ها", "گزارش‌ها", "بودجه‌ها", "بیشتر"]
        kinds = ["home", "cash", "chart", "dot", "gear"]
        cw = (x1 - x0 - 24) / 5
        for i, (lab, kind) in enumerate(zip(labels, kinds)):
            cx = x1 - 12 - cw * (i + 0.5)
            if i == active:
                self.card((cx - cw / 2 + 8, y0 + 14, cx + cw / 2 - 8, y1 - 14), radius=40, tint=GOLD, top_alpha=0.30,
                          border=_rgba(GOLD, 120))
            col = GOLD if i == active else TEXT2
            self.squircle_icon(cx, y0 + 72, 1, col, "dot") if False else None
            self.circle(cx, y0 + 74, 11, fill=_rgba(col, 235))
            self.text((cx, y0 + 118), lab, "fa", 22, col, anchor="mm")
        if add:
            cx, cy, r = x1 - 8, y0 - 34, 66
            self.circle(cx, cy, r + 10, fill=_rgba(GOLD, 46))
            self.circle(cx, cy, r, fill=_rgba(GOLD, 255), outline=(255, 255, 255, 90), width=2.4)
            w = self.s(7)
            self.d.line((self.s(cx - 22), self.s(cy), self.s(cx + 22), self.s(cy)), fill=(23, 16, 7, 255), width=w)
            self.d.line((self.s(cx), self.s(cy - 22), self.s(cx), self.s(cy + 22)), fill=(23, 16, 7, 255), width=w)

    def header(self, title, subtitle=None, right_button="back", extra=None):
        self.status_bar()
        if right_button == "back":
            self.circle(128, 176, 54, fill=(255, 255, 255, 18), outline=(255, 255, 255, 30))
            self.d.line((self.s(144), self.s(160), self.s(118), self.s(186)), fill=_rgba(TEXT), width=self.s(5))
            self.d.line((self.s(118), self.s(186), self.s(144), self.s(212)), fill=_rgba(TEXT), width=self.s(5))
            self.d.line((self.s(118), self.s(186), self.s(160), self.s(186)), fill=_rgba(TEXT), width=self.s(5))
        self.text((self.W - 196, 176), title, "fa_bold", 52, TEXT, anchor="rm")
        if subtitle:
            self.text((self.W - 196, 238), subtitle, "fa", 24, TEXT2, anchor="rm")
        if extra:
            extra()


# ---------------------------------------------------------------- home board

def draw_home() -> Board:
    b = Board()
    b.header("لابی حساب", "دفتر حسابت، آفلاین روی گوشی", right_button=None)
    # brand badge on the right of the header, buttons on the left
    b.card((b.W - 56 - 122, 112, b.W - 56, 234), radius=42, tint=GOLD, top_alpha=0.26, border=_rgba(GOLD, 130))
    b.mark(b.W - 56 - 61, 173, 86)
    b.circle(118, 172, 54, fill=(255, 255, 255, 18), outline=(255, 255, 255, 30))
    _glyph(b, 118, 172, 46, TEXT, "gear")
    b.circle(206, 172, 54, fill=(255, 255, 255, 18), outline=(255, 255, 255, 30))
    _glyph(b, 206, 172, 46, TEXT, "lock")

    # hero card
    hy0, hy1 = 288, 1090
    b.card((48, hy0, b.W - 48, hy1), radius=92, tint=GOLD, top_alpha=0.30, border=_rgba(GOLD, 92), elevate=True)
    b.arch_watermark(300, hy0 + 330, 520, GOLD, 34)
    b.text((b.W - 104, hy0 + 76), "موجودی کل", "fa_bold", 34, TEXT2, anchor="rm")
    b.panel((96, hy0 + 44, 420, hy0 + 110), radius=36, fill=(0, 0, 0, 86), border=(255, 255, 255, 30))
    b.text((258, hy0 + 77), "آذر ۱۴۰۵", "fa_bold", 30, TEXT2, anchor="mm")
    b.text((b.W - 104, hy0 + 210), "۱۲۴,۵۸۰,۰۰۰", "fa_bold", 120, TEXT, anchor="rm")
    b.text((b.W - 104 - 720, hy0 + 226), "تومان", "fa_bold", 40, GOLD, anchor="rm")
    # flow bar
    b.bar(104, hy0 + 330, 760, hy0 + 356, 13, [(31, 169, 122), MINT])
    b.bar(776, hy0 + 330, b.W - 104, hy0 + 356, 13, [(181, 66, 78), RED])
    # three flow chips (RTL order: income on the right)
    chips = [
        ("درآمد", "۴۸,۲۰۰,۰۰۰", MINT, "up"),
        ("هزینه", "۳۲,۷۴۰,۰۰۰", RED, "down"),
        ("تراز این ماه", "+۱۵,۴۶۰,۰۰۰", GOLD, "chart"),
    ]
    cw = (b.W - 104 * 2 - 24 * 2) / 3
    for i, (lab, val, col, kind) in enumerate(chips):
        x1 = b.W - 104 - i * (cw + 24)
        x0 = x1 - cw
        b.panel((x0, hy0 + 412, x1, hy0 + 600), radius=44, fill=(0, 0, 0, 96), border=(255, 255, 255, 34))
        b.circle(x1 - 44, hy0 + 464, 25, fill=_rgba(col, 54))
        _glyph(b, x1 - 44, hy0 + 464, 30, col, kind)
        b.text((x1 - 80, hy0 + 464), lab, "fa_bold", 24, TEXT2, anchor="rm")
        b.text((x1 - 26, hy0 + 540), val, "fa_bold", 36, col, anchor="rm")

    # 7-day strip
    y0 = hy1 + 28
    b.card((48, y0, b.W - 48, y0 + 470), radius=64)
    b.text((b.W - 86, y0 + 62), "۷ روز اخیر", "fa_bold", 30, TEXT2, anchor="rm")
    b.text((86, y0 + 62), "۱,۴۸۰,۰۰۰ تومان", "fa_bold", 30, TEXT, anchor="lm")
    heights = [90, 140, 60, 190, 120, 230, 160]
    days = ["ش", "ی", "د", "س", "چ", "پ", "ج"]
    base_y = y0 + 392
    bw = 64
    for i, (hgt, day) in enumerate(zip(heights, days)):
        x1 = b.W - 86 - i * ((b.W - 172) / 7)
        x0 = x1 - bw
        active = i == 0
        b.bar(x0, base_y - hgt, x1, base_y, 16,
              ([GOLD_DEEP, GOLD] if active else [(255, 255, 255, 46), (255, 255, 255, 70)]))
        b.text(((x0 + x1) / 2, base_y + 36), day, "fa_bold", 22, GOLD if active else MUTED, anchor="mm")

    # quick actions
    y0 += 470 + 28
    b.card((48, y0, b.W - 48, y0 + 232), radius=64)
    acts = [
        ("هزینه", RED, "down"),
        ("درآمد", MINT, "up"),
        ("انتقال", GOLD, "swap"),
        ("نرخ‌ها", GOLD, "coin"),
    ]
    cwa = (b.W - 96) / 4
    for i, (lab, col, kind) in enumerate(acts):
        cx = b.W - 48 - cwa * (i + 0.5)
        b.card((cx - 62, y0 + 34, cx + 62, y0 + 158), radius=44, tint=col, top_alpha=0.28, border=_rgba(col, 120))
        b.squircle_icon(cx, y0 + 96, 1, col, kind) if False else None
        b.circle(cx, y0 + 96, 0.1, fill=_rgba(col))
        b.squircle_icon(cx, y0 + 96, 84, col, kind) if False else None
        # draw the glyph directly in the squircle
        _glyph(b, cx, y0 + 96, 60, col, kind)
        b.text((cx, y0 + 194), lab, "fa", 24, TEXT2, anchor="mm")

    # budgets
    y0 += 232 + 54
    b.text((b.W - 62, y0), "بودجه‌های این ماه", "fa_bold", 34, TEXT, anchor="rm")
    b.text((78, y0), "مدیریت", "fa_bold", 26, GOLD, anchor="lm")
    y0 += 26
    b.card((48, y0, b.W - 48, y0 + 380), radius=64)
    rows = [("خوراک", 0.72, "۷,۲۰۰,۰۰۰ / ۱۰,۰۰۰,۰۰۰", CORAL, "food"),
            ("حمل‌ونقل", 1.12, "بیشتر از سقف: ۳۴۰,۰۰۰ تومان", BLUE, "up")]
    for i, (name, ratio, sub, col, kind) in enumerate(rows):
        ry = y0 + 40 + i * 150
        b.card((b.W - 24 - 140, ry + 2, b.W - 24 - 64, ry + 78), radius=28, tint=col, top_alpha=0.26, border=_rgba(col, 110))
        _glyph(b, b.W - 24 - 102, ry + 40, 42, col, kind)
        b.text((b.W - 228, ry + 22), name, "fa_bold", 32, TEXT, anchor="rm")
        b.text((b.W - 228, ry + 66), sub, "fa", 22, RED if ratio > 1 else TEXT2, anchor="rm")
        b.text((86, ry + 26), "۷۲٪" if ratio <= 1 else "۱۱۲٪", "fa_bold", 28, RED if ratio > 1 else col, anchor="lm")
        track_x0, track_x1 = 86, b.W - 86
        b.bar(track_x0, ry + 108, track_x1, ry + 124, 8, [(255, 255, 255, 28), (255, 255, 255, 44)])
        fill_w = (track_x1 - track_x0) * min(1.0, ratio)
        b.bar(track_x0, ry + 108, track_x0 + fill_w, ry + 124, 8, (RED, RED) if ratio > 1 else (col, col))

    # recent transactions
    y0 += 380 + 54
    b.text((b.W - 62, y0), "آخرین تراکنش‌ها", "fa_bold", 34, TEXT, anchor="rm")
    b.text((78, y0), "همه", "fa_bold", 26, GOLD, anchor="lm")
    y0 += 26
    txs = [
        ("خوراک", "قهوه، کافه لابی، امروز", "- ۱۸۵,۰۰۰", CORAL, "food"),
        ("حقوق", "شرکت، ۱۵ آذر", "+ ۴۸,۲۰۰,۰۰۰", MINT, "up"),
        ("قبوض", "برق، خانه", "- ۴۲۰,۰۰۰", VIOLET, "cash"),
    ]
    b.card((48, y0, b.W - 48, y0 + 3 * 136 + 44), radius=64)
    for i, (name, sub, amt, col, kind) in enumerate(txs):
        ry = y0 + 30 + i * 136
        if i > 0:
            b.d.line((b.s(b.W - 48 - 24), b.s(ry - 6), b.s(48 + 24), b.s(ry - 6)), fill=_rgba((255, 255, 255), 18), width=1)
        b.card((b.W - 48 - 30 - 96, ry + 15, b.W - 48 - 30, ry + 111), radius=32, tint=col, top_alpha=0.26, border=_rgba(col, 110))
        _glyph(b, b.W - 48 - 78, ry + 63, 52, col, kind)
        b.text((b.W - 48 - 150, ry + 38), name, "fa_bold", 32, TEXT, anchor="rm")
        b.text((b.W - 48 - 150, ry + 84), sub, "fa", 24, TEXT2, anchor="rm")
        positive = amt.startswith("+")
        b.text((88, ry + 62), amt, "fa_bold", 32, MINT if positive else TEXT, anchor="lm")

    b.dock(active=0)
    return b


def _glyph(b, cx, cy, size, color, kind):
    """Small symbols drawn beside the squircle for the quick action tiles."""
    r = size * 0.30
    w = max(2, b.s(size * 0.085))
    col = _rgba(color)
    if kind == "up":
        b.d.line((b.s(cx + r * 0.6), b.s(cy - r * 0.6), b.s(cx - r * 0.6), b.s(cy + r * 0.6)), fill=col, width=w)
        b.d.line((b.s(cx - r * 0.6), b.s(cy + r * 0.6), b.s(cx - r * 0.6), b.s(cy - r * 0.05)), fill=col, width=w)
        b.d.line((b.s(cx - r * 0.6), b.s(cy + r * 0.6), b.s(cx + r * 0.05), b.s(cy + r * 0.6)), fill=col, width=w)
    elif kind == "down":
        b.d.line((b.s(cx - r * 0.6), b.s(cy - r * 0.6), b.s(cx + r * 0.6), b.s(cy + r * 0.6)), fill=col, width=w)
        b.d.line((b.s(cx + r * 0.6), b.s(cy + r * 0.6), b.s(cx + r * 0.6), b.s(cy - r * 0.05)), fill=col, width=w)
        b.d.line((b.s(cx + r * 0.6), b.s(cy + r * 0.6), b.s(cx - r * 0.05), b.s(cy + r * 0.6)), fill=col, width=w)
    elif kind == "swap":
        b.d.line((b.s(cx - r), b.s(cy - r * 0.35), b.s(cx + r * 0.9), b.s(cy - r * 0.35)), fill=col, width=w)
        b.d.line((b.s(cx + r), b.s(cy + r * 0.35), b.s(cx - r * 0.9), b.s(cy + r * 0.35)), fill=col, width=w)
    elif kind == "coin":
        b.circle(cx, cy, r * 0.95, fill=(0, 0, 0, 0), outline=color, width=size * 0.07)
        b.text((cx, cy - size * 0.01), "$", "latin_bold", size * 0.36, color, anchor="mm", rtl=False)
    elif kind == "chart":
        for dx, top in ((-r * 0.7, 0.1), (0, -0.7), (r * 0.7, -0.2)):
            b.bar(cx + dx - r * 0.22, cy + r * 0.7 + top * r, cx + dx + r * 0.22, cy + r * 0.7, 4, (color, color))
    elif kind == "food":
        b.circle(cx, cy, r * 0.8, fill=(0, 0, 0, 0), outline=color, width=size * 0.07)
        b.d.line((b.s(cx - r * 0.3), b.s(cy), b.s(cx + r * 0.3), b.s(cy)), fill=col, width=w)
    elif kind == "cash":
        b.d.rounded_rectangle((b.s(cx - r), b.s(cy - r * 0.62), b.s(cx + r), b.s(cy + r * 0.62)), radius=b.s(r * 0.3),
                              outline=col, width=w)
        b.circle(cx, cy, r * 0.3, fill=(0, 0, 0, 0), outline=color, width=w * 0.8)
    elif kind == "dot":
        b.circle(cx, cy, r * 0.5, fill=color)
    elif kind == "gear":
        b.circle(cx, cy, r * 0.72, fill=(0, 0, 0, 0), outline=color, width=size * 0.07)
        b.circle(cx, cy, r * 0.24, fill=(0, 0, 0, 0), outline=color, width=size * 0.06)
    elif kind == "lock":
        b.d.rounded_rectangle((b.s(cx - r * 0.7), b.s(cy - r * 0.2), b.s(cx + r * 0.7), b.s(cy + r * 0.8)),
                              radius=b.s(r * 0.25), outline=col, width=w)
        b.d.arc((b.s(cx - r * 0.45), b.s(cy - r * 0.9), b.s(cx + r * 0.45), b.s(cy + r * 0.25)), 180, 360, fill=col, width=w)
    elif kind == "refresh":
        b.d.arc((b.s(cx - r), b.s(cy - r), b.s(cx + r), b.s(cy + r)), 40, 330, fill=col, width=w)


# --------------------------------------------------------------- rates board

def draw_rates() -> Board:
    b = Board(height=3260)
    b.header("نرخ ارز و رمزارز")
    b.card((b.W - 56 - 108, 122, b.W - 56, 230), radius=40, tint=GOLD, top_alpha=0.26, border=_rgba(GOLD, 110))
    b.circle(128, 170, 50, fill=(255, 255, 255, 16), outline=(255, 255, 255, 26))
    b.squircle_icon(128, 170, 56, GOLD, "refresh")

    # hero
    y0 = 280
    b.card((48, y0, b.W - 48, y0 + 640), radius=92, tint=GOLD, top_alpha=0.32, border=_rgba(GOLD, 96), elevate=True)
    b.arch_watermark(300, y0 + 330, 480, GOLD, 34)
    b.mark(b.W - 110, y0 + 76, 44)
    b.text((b.W - 144, y0 + 76), "بازار امروز", "fa_bold", 30, TEXT2, anchor="rm")
    # live badge
    b.panel((96, y0 + 46, 448, y0 + 108), radius=34, fill=(0, 0, 0, 96), border=_rgba(MINT, 140))
    b.circle(128, y0 + 77, 9, fill=MINT)
    b.text((420, y0 + 77), "نرخ آنلاین فعاله", "fa_bold", 24, MINT, anchor="rm")
    b.text((b.W - 102, y0 + 184), "دلار به تومان", "fa", 28, TEXT2, anchor="rm")
    # market chip
    b.panel((b.W - 420, y0 + 158, b.W - 100, y0 + 212), radius=27, fill=(247, 194, 107, 34), border=_rgba(GOLD, 130))
    b.text((b.W - 260, y0 + 185), "بازار آزاد", "fa_bold", 24, GOLD, anchor="mm")
    b.text((b.W - 102, y0 + 322), "۲۸۶,۵۰۰", "fa_bold", 124, TEXT, anchor="rm")
    b.text((b.W - 102 - 700, y0 + 338), "تومان", "fa_bold", 40, GOLD, anchor="rm")
    b.text((b.W - 102, y0 + 420), "رسمی: ۱۹۰,۶۱۰ تومان", "fa_bold", 28, TEXT2, anchor="rm")
    b.text((b.W - 102, y0 + 488), "زمان دادهٔ منبع: ۲۷ آذر ۱۴۰۵، ۱۶:۴۳", "fa", 26, TEXT2, anchor="rm")
    b.text((104, y0 + 560), "Source: api.bahaa.io + open.er-api.com + CoinGecko", "latin", 20, MUTED, anchor="lm", rtl=False)

    # refresh button
    y0 += 640 + 24
    b.card((48, y0, b.W - 48, y0 + 124), radius=66, tint=GOLD, top_alpha=0.92, border=(255, 255, 255, 90))
    b.text((b.W // 2 + 24, y0 + 62), "به‌روزرسانی نرخ‌ها", "fa_bold", 34, (23, 16, 7), anchor="mm")
    b.squircle_icon(b.W // 2 - 210, y0 + 62, 46, (23, 16, 7), "refresh")

    # fiat card
    y0 += 124 + 46
    b.text((b.W - 62, y0), "ارزها (تومان)", "fa_bold", 34, TEXT, anchor="rm")
    y0 += 30
    fiat = [
        ("دلار (USD)", "رسمی: ۱۹۰,۶۱۰", "۲۸۶,۵۰۰", "D"),
        ("یورو (EUR)", "رسمی: ۲۰۴,۲۱۴", "۳۱۰,۴۲۰", "E"),
        ("درهم (AED)", "رسمی: ۵۱,۹۰۲", "۷۸,۸۸۱", "A"),
        ("لیر ترکیه (TRY)", "رسمی: ۳,۷۰۹", "۵,۶۴۰", "T"),
    ]
    b.card((48, y0, b.W - 48, y0 + 4 * 132 + 24), radius=64)
    for i, (name, sub, val, letter) in enumerate(fiat):
        ry = y0 + 12 + i * 132
        if i > 0:
            b.d.line((b.s(b.W - 72), b.s(ry), b.s(72), b.s(ry)), fill=_rgba((255, 255, 255), 18), width=1)
        b.card((b.W - 68 - 92, ry + 18, b.W - 68, ry + 110), radius=30, tint=GOLD, top_alpha=0.26, border=_rgba(GOLD, 100))
        b.text((b.W - 68 - 46, ry + 64), letter, "latin_bold", 40, GOLD, anchor="mm", rtl=False)
        b.text((b.W - 176, ry + 42), name, "fa_bold", 31, TEXT, anchor="rm")
        b.text((b.W - 176, ry + 84), sub, "fa", 22, MUTED, anchor="rm")
        b.text((86, ry + 42), val, "fa_bold", 36, TEXT, anchor="lm")
        b.text((86, ry + 84), "تومان", "fa", 22, MINT, anchor="lm")

    # crypto card
    y0 += 4 * 132 + 24 + 46
    b.text((b.W - 62, y0), "رمزارزها", "fa_bold", 34, TEXT, anchor="rm")
    y0 += 30
    coins = [
        ("بیت‌کوین", "BTC  $43,975", "۱۲٫۶ میلیارد", GOLD, "B"),
        ("اتریوم", "ETH  $1,428", "۴۰۹٫۲ میلیون", VIOLET, "E"),
        ("تتر", "USDT  $0.999", "۲۹۳,۸۲۵", MINT, "T"),
        ("تون‌کوین", "TON  $0.74", "۲۱۲,۷۵۵", BLUE, "N"),
    ]
    b.card((48, y0, b.W - 48, y0 + 4 * 132 + 24), radius=64)
    for i, (name, sub, val, col, letter) in enumerate(coins):
        ry = y0 + 12 + i * 132
        if i > 0:
            b.d.line((b.s(b.W - 72), b.s(ry), b.s(72), b.s(ry)), fill=_rgba((255, 255, 255), 18), width=1)
        b.card((b.W - 68 - 92, ry + 18, b.W - 68, ry + 110), radius=30, tint=col, top_alpha=0.26, border=_rgba(col, 110))
        b.text((b.W - 68 - 46, ry + 64), letter, "latin_bold", 40, col, anchor="mm", rtl=False)
        b.text((b.W - 176, ry + 42), name, "fa_bold", 31, TEXT, anchor="rm")
        b.text((b.W - 176, ry + 84), sub, "latin", 22, MUTED, anchor="rm", rtl=False)
        b.text((86, ry + 42), val, "fa_bold", 34, TEXT, anchor="lm")
        b.text((86, ry + 84), "تومان", "fa", 22, MUTED, anchor="lm")

    # gold card
    y0 += 4 * 132 + 24 + 46
    b.text((b.W - 62, y0), "طلا (تومان)", "fa_bold", 34, TEXT, anchor="rm")
    y0 += 30
    gold = [
        ("سکه بهار آزادی", "۲۴۸٫۶ میلیون", GOLD, "B"),
        ("سکه امامی", "۲۵۳٫۹ میلیون", (255, 231, 189), "E"),
        ("طلای ۱۸ عیار، هر گرم", "۲۵٫۱ میلیون", CORAL, "G"),
    ]
    b.card((48, y0, b.W - 48, y0 + 3 * 124 + 24), radius=64)
    for i, (name, val, col, letter) in enumerate(gold):
        ry = y0 + 12 + i * 124
        if i > 0:
            b.d.line((b.s(b.W - 72), b.s(ry), b.s(72), b.s(ry)), fill=_rgba((255, 255, 255), 18), width=1)
        b.card((b.W - 68 - 88, ry + 16, b.W - 68, ry + 104), radius=30, tint=col, top_alpha=0.26, border=_rgba(col, 110))
        b.text((b.W - 68 - 44, ry + 60), letter, "latin_bold", 36, col, anchor="mm", rtl=False)
        b.text((b.W - 172, ry + 58), name, "fa_bold", 30, TEXT, anchor="rm")
        b.text((86, ry + 44), val, "fa_bold", 34, TEXT, anchor="lm")
        b.text((86, ry + 86), "تومان", "fa", 22, MUTED, anchor="lm")

    # auto switch card
    y0 += 3 * 124 + 24 + 36
    b.card((48, y0, b.W - 48, y0 + 230), radius=52)
    b.text((b.W - 86, y0 + 62), "دریافت خودکار نرخ‌ها", "fa_bold", 32, TEXT, anchor="rm")
    b.text((b.W - 86, y0 + 116), "وقتی نرخ‌های ذخیره‌شده قدیمی شن، خودکار به‌روز می‌شن.", "fa", 24, TEXT2, anchor="rm")
    b.text((b.W - 86, y0 + 164), "این صفحه تنها بخشیه که از اینترنت استفاده می‌کنه.", "fa", 22, MUTED, anchor="rm")
    b.card((84, y0 + 72, 232, y0 + 152), radius=40, tint=MINT, top_alpha=0.9, border=(255, 255, 255, 80))
    b.circle(190, y0 + 112, 28, fill=(255, 255, 255, 255))
    return b


# ---------------------------------------------------------------- tools board

def draw_tools() -> Board:
    b = Board(height=3120)
    b.header("ابزارها")
    # intro card
    y0 = 280
    b.card((48, y0, b.W - 48, y0 + 210), radius=84, tint=GOLD, top_alpha=0.30, border=_rgba(GOLD, 90), elevate=True)
    b.arch_watermark(250, y0 + 110, 300, GOLD, 30)
    b.mark(b.W - 104, y0 + 72, 44)
    b.text((b.W - 150, y0 + 72), "ابزارها", "fa_bold", 44, TEXT, anchor="rm")
    b.text((b.W - 150, y0 + 138), "تبدیل ارز و ماشین‌حساب‌ها", "fa", 28, TEXT2, anchor="rm")

    # converter hero
    y0 += 210 + 36
    b.card((48, y0, b.W - 48, y0 + 760), radius=84, tint=GOLD, top_alpha=0.22, border=_rgba(GOLD, 80), elevate=True)
    b.text((b.W - 96, y0 + 78), "مبلغ", "fa_bold", 28, TEXT2, anchor="rm")
    b.panel((96, y0 + 108, b.W - 96, y0 + 230), radius=40, fill=(255, 255, 255, 16), border=(255, 255, 255, 36))
    b.text((b.W - 132, y0 + 170), "100", "latin_bold", 56, TEXT, anchor="rm", rtl=False)
    # from / to boxes with swap
    by0 = y0 + 270
    b.card((96, by0, b.W // 2 - 70, by0 + 168), radius=40, tint=GOLD, top_alpha=0.14, border=(255, 255, 255, 30))
    b.text((b.W // 2 - 104, by0 + 48), "از", "fa", 22, TEXT2, anchor="rm")
    b.text((b.W // 2 - 104, by0 + 102), "HKD", "latin_bold", 34, TEXT, anchor="rm", rtl=False)
    b.text((b.W // 2 - 104, by0 + 140), "Hong Kong Dollar", "latin", 16, MUTED, anchor="rm", rtl=False)
    b.card((b.W // 2 + 70, by0, b.W - 96, by0 + 168), radius=40, tint=VIOLET, top_alpha=0.14, border=(255, 255, 255, 30))
    b.text((b.W - 132, by0 + 48), "به", "fa", 22, TEXT2, anchor="rm")
    b.text((b.W - 132, by0 + 102), "USD", "latin_bold", 34, VIOLET, anchor="rm", rtl=False)
    b.text((b.W - 132, by0 + 140), "United States Dollar", "latin", 16, MUTED, anchor="rm", rtl=False)
    b.circle(b.W // 2, by0 + 84, 52, fill=(255, 255, 255, 18), outline=(255, 255, 255, 34))
    b.squircle_icon(b.W // 2, by0 + 84, 52, GOLD, "refresh")
    # result
    b.text((b.W - 96, y0 + 510), "نتیجه", "fa", 26, TEXT2, anchor="rm")
    b.text((b.W - 96, y0 + 600), "12.89 USD", "latin_bold", 88, TEXT, anchor="rm", rtl=False)
    b.text((96, y0 + 668), "1 HKD = 0.12890 USD", "latin", 26, MUTED, anchor="lm", rtl=False)

    # tool list
    y0 += 760 + 36
    rows = [
        ("تبدیل ارز", "هر جفتی: ارز، رمزارز یا تومان، با نرخ زنده", GOLD, "C"),
        ("وام و قسط", "قسط، سود ساده و هدف پس‌انداز", VIOLET, "L"),
        ("درصد", "درصد از یک عدد و تغییر درصدی", BLUE, "P"),
        ("هدف پس‌انداز", "قسط، سود ساده و هدف پس‌انداز", MINT, "S"),
        ("نرخ ارز و رمزارز", "قیمت بازار آزاد دلار، درهم، لیر، طلا و رمزارزها", CORAL, "R"),
    ]
    b.card((48, y0, b.W - 48, y0 + len(rows) * 128 + 24), radius=64)
    for i, (name, sub, col, letter) in enumerate(rows):
        ry = y0 + 12 + i * 128
        if i > 0:
            b.d.line((b.s(b.W - 72), b.s(ry), b.s(72), b.s(ry)), fill=_rgba((255, 255, 255), 18), width=1)
        b.card((b.W - 68 - 88, ry + 18, b.W - 68, ry + 106), radius=30, tint=col, top_alpha=0.26, border=_rgba(col, 110))
        b.text((b.W - 68 - 44, ry + 62), letter, "latin_bold", 36, col, anchor="mm", rtl=False)
        b.text((b.W - 176, ry + 44), name, "fa_bold", 31, TEXT, anchor="rm")
        b.text((b.W - 176, ry + 88), sub, "fa", 21, TEXT2, anchor="rm")
    return b


# ------------------------------------------------------------- reports board

def draw_reports() -> Board:
    b = Board()
    b.header("گزارش‌ها", "آذر ۱۴۰۵", right_button="back")
    # period switcher
    b.card((48, 292, b.W - 48, 416), radius=62)
    for i, lab in enumerate(["ماه", "سال"]):
        x0 = b.W - 60 - (i + 1) * ((b.W - 120) / 2)
        x1 = x0 + (b.W - 120) / 2
        if i == 0:
            b.card((x0 + 6, 300, x1 - 6, 408), radius=54, tint=GOLD, top_alpha=0.34, border=_rgba(GOLD, 120))
        b.text(((x0 + x1) / 2, 354), lab, "fa_bold", 32, GOLD if i == 0 else TEXT2, anchor="mm")

    # summary hero
    y0 = 448
    b.card((48, y0, b.W - 48, y0 + 470), radius=92, tint=GOLD, top_alpha=0.28, border=_rgba(GOLD, 88), elevate=True)
    b.arch_watermark(300, y0 + 260, 440, GOLD, 30)
    b.text((b.W - 102, y0 + 78), "خالص این ماه", "fa_bold", 32, TEXT2, anchor="rm")
    b.text((b.W - 102, y0 + 200), "+۱۵,۴۶۰,۰۰۰", "fa_bold", 96, TEXT, anchor="rm")
    b.text((b.W - 102 - 600, y0 + 214), "تومان", "fa_bold", 36, GOLD, anchor="rm")
    b.bar(104, y0 + 296, 760, y0 + 322, 13, [(31, 169, 122), MINT])
    b.bar(776, y0 + 296, b.W - 104, y0 + 322, 13, [(181, 66, 78), RED])
    b.text((b.W - 104, y0 + 386), "درآمد ۴۸,۲۰۰,۰۰۰", "fa", 28, MINT, anchor="rm")
    b.text((104, y0 + 386), "هزینه ۳۲,۷۴۰,۰۰۰", "fa", 28, RED, anchor="lm")

    # donut card
    y0 += 470 + 28
    b.card((48, y0, b.W - 48, y0 + 620), radius=64)
    b.text((b.W - 88, y0 + 66), "هزینه بر اساس دسته", "fa_bold", 32, TEXT, anchor="rm")
    cx, cy, rad, stroke = b.W - 420, y0 + 360, 200, 62
    slices = [(0.34, CORAL), (0.22, BLUE), (0.16, VIOLET), (0.14, GOLD), (0.14, MINT)]
    start = -90.0
    box = (b.s(cx - rad), b.s(cy - rad), b.s(cx + rad), b.s(cy + rad))
    for frac, col in slices:
        end = start + frac * 360
        b.d.arc(box, start, end - 2.5, fill=_rgba(col), width=b.s(stroke))
        start = end
    b.text((cx, cy - 26), "۳۲,۷۴۰,۰۰۰", "fa_bold", 44, TEXT, anchor="mm")
    b.text((cx, cy + 34), "هزینه", "fa", 26, TEXT2, anchor="mm")
    legend = [("خوراک", "34٪", CORAL), ("حمل‌ونقل", "22٪", BLUE), ("قبوض", "16٪", VIOLET), ("خانه", "14٪", GOLD), ("سایر", "14٪", MINT)]
    ly = y0 + 150
    for name, pct, col in legend:
        lx1 = cx - rad - 90
        b.circle(lx1 - 10, ly + 18, 12, fill=col)
        b.text((lx1 - 34, ly + 2), name, "fa_bold", 30, TEXT, anchor="rm")
        b.text((lx1 - 34, ly + 40), pct, "fa", 24, TEXT2, anchor="rm")
        ly += 88

    # six-month bars
    y0 += 620 + 28
    b.card((48, y0, b.W - 48, y0 + 520), radius=64)
    b.text((b.W - 88, y0 + 66), "روند شش ماهه", "fa_bold", 34, TEXT, anchor="rm")
    months = ["تیر", "مرداد", "شهریور", "مهر", "آبان", "آذر"]
    vals = [58, 72, 64, 88, 76, 92]
    base_y = y0 + 400
    step = (b.W - 96 - 80) / 6
    for i, (m, v) in enumerate(zip(months, vals)):
        x1 = b.W - 88 - i * step
        x0 = x1 - 70
        middle = base_y - (v / 100) * 260
        col = GOLD if i == 0 else VIOLET
        b.bar(x0, middle, x1, base_y, 18, (col, col))
        b.bar(x0, middle, x1, base_y, 18, (col, col))
        b.text(((x0 + x1) / 2, base_y + 38), m, "fa", 24, GOLD if i == 0 else TEXT2, anchor="mm")
    b.d.line((b.s(84), b.s(base_y), b.s(b.W - 84), b.s(base_y)), fill=_rgba((255, 255, 255), 24), width=2)

    b.dock(active=2)
    return b


def frame_board(board: Board, path: str, frame_w=1440, frame_h=3120):
    """Wrap a rendered screen in the titanium handset frame and save."""
    W, H = frame_w, frame_h
    img = board.img.convert("RGBA").resize((W, H), Image.LANCZOS)
    # rounded screen corners
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, W - 1, H - 1), radius=118, fill=255)
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    # rim
    d = ImageDraw.Draw(out)
    for i, (ins, alpha) in enumerate(((0, 170), (3, 90))):
        d.rounded_rectangle((ins, ins, W - 1 - ins, H - 1 - ins), radius=118 - ins,
                            outline=(233, 236, 240, alpha), width=3)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    out.save(path, "PNG")
    print("wrote", os.path.relpath(path, ROOT), out.size)


def make_hero():
    board = draw_home()
    frame_board(board, os.path.join(ROOT, "docs", "lobby-ledger-hero.png"), 1440, 2800)


def main():
    args = sys.argv[1:]
    only = None
    if "--only" in args:
        only = args[args.index("--only") + 1]
    if only in (None, "home"):
        make_hero()
        frame_board(draw_home(), os.path.join(ROOT, "docs", "design", "home.png"), 1440, 3120)
    if only in (None, "rates"):
        frame_board(draw_rates(), os.path.join(ROOT, "docs", "design", "rates.png"), 1440, 3260)
    if only in (None, "tools"):
        frame_board(draw_tools(), os.path.join(ROOT, "docs", "design", "tools.png"), 1440, 3120)
    if only in (None, "reports"):
        frame_board(draw_reports(), os.path.join(ROOT, "docs", "design", "reports.png"), 1440, 3120)


if __name__ == "__main__":
    main()
