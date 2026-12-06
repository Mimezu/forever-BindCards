"""Binding panel art (look A) and the smooth icons.

    python tools/clean_panel_art.py                  write Assets/Clean/Panel and Assets/Clean/Icons
    python tools/clean_panel_art.py --preview DIR    also composite the panel into DIR/preview-panel-*.png

Every image is power-of-two RGBA with anti-aliased alpha. Tintable art is white
(or grey where shading is baked in); the parchment cap carries its own colours.
Stretchable shapes are sliced in BindPanelA.lua with SetTexCoord: SHAPES below is
the same table as SHAPES there (texels: canvas w,h; the shape's box l,t,r,b; the
corner piece `cap`, measured inward from the box; rows 1 = three pieces across at
the frame's height, rows 3 = nine pieces at half a pixel per texel).
"""
import math
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
PANEL = os.path.join(ROOT, "Assets", "Clean", "Panel")
ICONS = os.path.join(ROOT, "Assets", "Clean", "Icons")

SHAPES = {
    "Cap":       dict(w=128, h=256, l=24, t=8, r=104, b=122, cap=16, rows=1),
    "CapDim":    dict(w=128, h=256, l=24, t=8, r=104, b=122, cap=16, rows=1),
    "Pill":      dict(w=128, h=64, l=0, t=0, r=128, b=64, cap=40, rows=1),
    "PillRim":   dict(w=128, h=64, l=0, t=0, r=128, b=64, cap=40, rows=1),
    "PillGlow":  dict(w=256, h=128, l=64, t=32, r=192, b=96, cap=40, rows=1),
    "Round":     dict(w=128, h=64, l=0, t=0, r=128, b=64, cap=24, rows=1),
    "RoundGrad": dict(w=128, h=64, l=0, t=0, r=128, b=64, cap=24, rows=1),
    "RoundRim":  dict(w=128, h=64, l=0, t=0, r=128, b=64, cap=24, rows=1),
    "Box":       dict(w=128, h=128, l=0, t=0, r=128, b=128, cap=48, rows=3),
    "BoxRim":    dict(w=128, h=128, l=0, t=0, r=128, b=128, cap=48, rows=3),
    "BoxShade":  dict(w=128, h=128, l=0, t=0, r=128, b=128, cap=48, rows=3),
    "BoxGlowIn": dict(w=128, h=128, l=0, t=0, r=128, b=128, cap=48, rows=3),
    "BoxGlow":   dict(w=128, h=128, l=40, t=40, r=88, b=88, cap=16, rows=3),
}


def rgb(hex_):
    hex_ = hex_.lstrip("#")
    return tuple(int(hex_[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return x + 0.5, y + 0.5


def sd_round(x, y, l, t, r, b, radius):
    """Signed distance to a rounded rectangle (negative inside)."""
    cx, cy = (l + r) / 2.0, (t + b) / 2.0
    qx = np.abs(x - cx) - ((r - l) / 2.0 - radius)
    qy = np.abs(y - cy) - ((b - t) / 2.0 - radius)
    outside = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0))
    return outside + np.minimum(np.maximum(qx, qy), 0) - radius


def cover(sd):
    return np.clip(0.5 - sd, 0, 1)


def image(color, alpha):
    """RGBA from an (h, w, 3) or 3-tuple colour and an (h, w) alpha, all 0..1."""
    h, w = alpha.shape
    out = np.zeros((h, w, 4), dtype=np.float64)
    out[..., :3] = np.asarray(color, dtype=np.float64)
    out[..., 3] = alpha
    return out


def over(dst, src):
    """Straight-alpha src over dst."""
    sa, da = src[..., 3:4], dst[..., 3:4]
    oa = sa + da * (1 - sa)
    color = (src[..., :3] * sa + dst[..., :3] * da * (1 - sa)) / np.maximum(oa, 1e-6)
    # Clear pixels keep the colour beside them, so filtering never fringes.
    color = np.where(oa > 0, color, np.where(sa + da > 0, color, src[..., :3]))
    return np.concatenate([color, oa], axis=-1)


def save(folder, name, data):
    os.makedirs(folder, exist_ok=True)
    arr = np.clip(np.rint(data * 255), 0, 255).astype(np.uint8)
    Image.fromarray(arr, "RGBA").save(os.path.join(folder, name + ".png"), optimize=True)


def vertical(top, bottom, y, y0, y1):
    t = np.clip((y - y0) / float(y1 - y0), 0, 1)[..., None]
    return np.asarray(top) * (1 - t) + np.asarray(bottom) * t


# Surfaces ------------------------------------------------------------------------
def cap_art(name, parchment):
    s = SHAPES[name]
    x, y = grid(s["w"], s["h"])
    l, t, r = s["l"], s["t"], s["r"]
    face_b = s["b"] - 10          # 5 px bottom edge at two texels a pixel
    radius = 12
    face = sd_round(x, y, l, t, r, face_b, radius)
    edge = sd_round(x, y, l, t + 10, r, s["b"], radius)
    # 0 8px 10px rgba(0,0,0,.7) under the cap.
    shadow = sd_round(x, y, l, t + 16, r, face_b + 16, radius)
    soft = np.where(shadow > 0, np.exp(-(shadow / 13.0) ** 2), 1.0)
    out = image((0, 0, 0), soft * (0.70 if parchment else 0.50))
    if parchment:
        out = over(out, image(rgb("#7A5F33"), cover(edge)))
        out = over(out, image(vertical(rgb("#F6E9C8"), rgb("#D6BD8A"), y, t, face_b), cover(face)))
        ring = cover(face) - cover(face + 2)
        out = over(out, image(rgb("#FFF6DC"), ring))
    else:
        grey = lambda v: (v, v, v)
        out = over(out, image(grey(0.42), cover(edge)))
        out = over(out, image(vertical(grey(0.80), grey(0.66), y, t, face_b), cover(face)))
        ring = cover(face) - cover(face + 2)
        out = over(out, image(grey(1.0), ring * 0.55))
    save(PANEL, name, out)


def white(alpha):
    return image((1, 1, 1), alpha)


def surfaces():
    cap_art("Cap", True)
    cap_art("CapDim", False)

    # Pills: chips, Friendly / Hostile, Bar 1-3.
    s = SHAPES["Pill"]
    x, y = grid(s["w"], s["h"])
    sd = sd_round(x, y, 0, 0, s["w"], s["h"], 32)
    shade = vertical((1, 1, 1), (0.78, 0.78, 0.78), y, 0, s["h"])
    save(PANEL, "Pill", image(shade, cover(sd)))
    save(PANEL, "PillRim", white(cover(sd) - cover(sd + 2.67)))
    s = SHAPES["PillGlow"]
    x, y = grid(s["w"], s["h"])
    sd = sd_round(x, y, s["l"], s["t"], s["r"], s["b"], 32)
    save(PANEL, "PillGlow", white(np.where(sd > 0, np.exp(-(sd / 13.0) ** 2), np.exp(-(sd / 5.0) ** 2))))

    # Rounded bars: the mode tray and its selected segment.
    s = SHAPES["Round"]
    x, y = grid(s["w"], s["h"])
    sd = sd_round(x, y, 0, 0, s["w"], s["h"], 9)
    save(PANEL, "Round", white(cover(sd)))
    save(PANEL, "RoundGrad", image(vertical((1, 1, 1), (0.60, 0.60, 0.60), y, 0, s["h"]), cover(sd)))
    save(PANEL, "RoundRim", white(cover(sd) - cover(sd + 2.2)))

    # Boxes: the well, the lock bar.
    s = SHAPES["Box"]
    x, y = grid(s["w"], s["h"])
    sd = sd_round(x, y, 0, 0, s["w"], s["h"], 8)
    save(PANEL, "Box", white(cover(sd)))
    save(PANEL, "BoxRim", white(cover(sd) - cover(sd + 2)))
    # inset 0 2px 10px rgba(0,0,0,.8): deeper under the top edge.
    lowered = sd_round(x, y, 0, 4, s["w"], s["h"] + 4, 8)
    depth = np.maximum(-np.maximum(sd, lowered), 0)
    save(PANEL, "BoxShade", image((0, 0, 0), cover(sd) * 0.80 * np.exp(-(depth / 13.0) ** 2)))
    depth = np.maximum(-sd, 0)
    save(PANEL, "BoxGlowIn", white(cover(sd) * np.exp(-(depth / 14.0) ** 2)))
    s = SHAPES["BoxGlow"]
    sd = sd_round(x, y, s["l"], s["t"], s["r"], s["b"], 8)
    save(PANEL, "BoxGlow", white(np.where(sd > 0, np.exp(-(sd / 15.0) ** 2), np.exp(-(sd / 4.0) ** 2))))

    # The dashed square: the add chip and the empty cap.
    size = 64
    x, y = grid(size, size)
    inset, radius = 2.5, 9.0
    path = []
    lo, hi = inset, size - inset
    corners = [(hi - radius, lo + radius, -90), (hi - radius, hi - radius, 0),
               (lo + radius, hi - radius, 90), (lo + radius, lo + radius, 180)]
    start = (lo + radius, lo)
    path.append(start)
    for cx, cy, a0 in corners:
        for step in range(0, 13):
            a = math.radians(a0 + 90.0 * step / 12)
            path.append((cx + radius * math.cos(a), cy + radius * math.sin(a)))
    path.append(start)
    lengths = [math.dist(path[i], path[i + 1]) for i in range(len(path) - 1)]
    total = sum(lengths)
    dashes, fill = 12, 0.56
    period = total / dashes
    # A dash sits centred on each corner: two more fit along every side.
    offset = (hi - lo - 2 * radius) + (math.pi * radius / 4) - period * fill / 2

    def at(d):
        d %= total
        for i, seg in enumerate(lengths):
            if d <= seg:
                k = d / seg if seg else 0
                return (path[i][0] + (path[i + 1][0] - path[i][0]) * k, path[i][1] + (path[i + 1][1] - path[i][1]) * k)
            d -= seg
        return path[-1]

    lines = []
    for n in range(dashes):
        a = offset + n * period
        lines.append([at(a + period * fill * k / 8.0) for k in range(9)])
    save(PANEL, "Dash", white(stroke(lines, size, size, 2.6, butt=True)))

    # The target circle: a ring, its two halves, the dark eye.
    size = 64
    x, y = grid(size, size)
    d = np.hypot(x - 32, y - 32)
    ring = np.clip(0.5 - (np.abs(d - 24.6) - 5.4), 0, 1)
    save(PANEL, "Ring", white(ring))
    save(PANEL, "RingLeft", white(ring * np.clip(32.5 - x, 0, 1)))
    save(PANEL, "RingRight", white(ring * np.clip(x - 31.5, 0, 1)))
    save(PANEL, "RingBack", image(rgb("#06100C"), np.clip(0.5 - (d - 27), 0, 1) * 0.94))


# Icons: the mockups' 24-unit SVG strokes -----------------------------------------
def rect(x, y, w, h, rx):
    return ("M%g %gh%ga%g %g 0 0 1 %g %gv%ga%g %g 0 0 1 %g %gh%ga%g %g 0 0 1 %g %gv%ga%g %g 0 0 1 %g %gz" % (
        x + rx, y, w - 2 * rx, rx, rx, rx, rx, h - 2 * rx, rx, rx, -rx, rx,
        -(w - 2 * rx), rx, rx, -rx, -rx, -(h - 2 * rx), rx, rx, rx, -rx))


ICON_PATHS = {
    "Key": rect(2, 6, 20, 12, 2) + "M6 10h.01M10 10h.01M14 10h.01M18 10h.01M7 14h10",
    "Click": rect(2, 5, 14, 8, 1) + "M4.5 10h7M14 12l7 3-3 1-1 3z",
    "Pad": "M7 8h10a5 5 0 0 1 5 5v2a3 3 0 0 1-5.2 2L15 15H9l-1.8 2A3 3 0 0 1 2 15v-2a5 5 0 0 1 5-5z"
           "M7 10.5v3M5.5 12h3M16.5 12h.01",
    "Image": rect(4, 4, 16, 16, 2) + "M4 16l5-4 4 3 3-2 4 3",
    "Macro": "M6 4h9l3 3v13H6zM9 11h6M9 15h6",
    "Rank": "M6 11l6-6 6 6M6 18l6-6 6 6",
    "Trash": "M5 7h14M9 7V5h6v2M7 7l1 13h8l1-13",
    "Plus": "M12 5v14M5 12h14",
    "Close": "M6 6l12 12M18 6L6 18",
    "Lock": rect(5, 11, 14, 9, 2) + "M8 11V8a4 4 0 0 1 8 0v3",
}
# Stroke in 24-unit space: the large file (shown near 24 px), the small one (10-16 px).
ICON_STROKE = {"Plus": (2.2, 2.6), "Close": (2.2, 2.6), "Rank": (1.9, 2.2)}


def arc_points(x1, y1, rx, ry, large, sweep, x2, y2):
    if rx == 0 or ry == 0 or (x1 == x2 and y1 == y2):
        return [(x2, y2)]
    dx, dy = (x1 - x2) / 2.0, (y1 - y2) / 2.0
    scale = (dx * dx) / (rx * rx) + (dy * dy) / (ry * ry)
    if scale > 1:
        rx, ry = rx * math.sqrt(scale), ry * math.sqrt(scale)
    num = rx * rx * ry * ry - rx * rx * dy * dy - ry * ry * dx * dx
    den = rx * rx * dy * dy + ry * ry * dx * dx
    k = math.sqrt(max(0.0, num / den)) * (-1 if large == sweep else 1)
    cxp, cyp = k * rx * dy / ry, -k * ry * dx / rx
    cx, cy = cxp + (x1 + x2) / 2.0, cyp + (y1 + y2) / 2.0
    a1 = math.atan2((dy - cyp) / ry, (dx - cxp) / rx)
    a2 = math.atan2((-dy - cyp) / ry, (-dx - cxp) / rx)
    da = a2 - a1
    if sweep and da < 0:
        da += 2 * math.pi
    elif not sweep and da > 0:
        da -= 2 * math.pi
    steps = max(4, int(abs(da) / (math.pi / 24)))
    return [(cx + rx * math.cos(a1 + da * i / steps), cy + ry * math.sin(a1 + da * i / steps))
            for i in range(1, steps + 1)]


def parse_path(d):
    """SVG path (M L H V A Z, either case) as a list of polylines."""
    tokens = re.findall(r"[MmLlHhVvAaZz]|-?(?:\d+\.?\d*|\.\d+)", d)
    lines, line = [], []
    x = y = sx = sy = 0.0
    i, cmd = 0, None
    need = {"M": 2, "L": 2, "H": 1, "V": 1, "A": 7}
    while i < len(tokens):
        if re.match(r"[A-Za-z]", tokens[i]):
            cmd = tokens[i]
            i += 1
            if cmd in "Zz":
                if line:
                    line.append((sx, sy))
                    lines.append(line)
                line, x, y = [], sx, sy
                continue
        n = need[cmd.upper()]
        args = [float(v) for v in tokens[i:i + n]]
        i += n
        rel = cmd.islower()
        up = cmd.upper()
        if up == "M":
            if line:
                lines.append(line)
            x, y = (x + args[0], y + args[1]) if rel else (args[0], args[1])
            sx, sy = x, y
            line = [(x, y)]
            cmd = "l" if rel else "L"
        elif up == "L":
            x, y = (x + args[0], y + args[1]) if rel else (args[0], args[1])
            line.append((x, y))
        elif up == "H":
            x = x + args[0] if rel else args[0]
            line.append((x, y))
        elif up == "V":
            y = y + args[0] if rel else args[0]
            line.append((x, y))
        elif up == "A":
            ex, ey = (x + args[5], y + args[6]) if rel else (args[5], args[6])
            if not line:
                line = [(x, y)]
            line.extend(arc_points(x, y, args[0], args[1], int(args[3]), int(args[4]), ex, ey))
            x, y = ex, ey
    if line:
        lines.append(line)
    return lines


def stroke(lines, w, h, width, butt=False):
    """Coverage of round-capped strokes (texel units) along polylines."""
    x, y = grid(w, h)
    best = np.full((h, w), 1e9)
    for line in lines:
        if len(line) == 1:
            line = [line[0], line[0]]
        for (ax, ay), (bx, by) in zip(line, line[1:]):
            vx, vy = bx - ax, by - ay
            length = vx * vx + vy * vy
            if length == 0:
                d = np.hypot(x - ax, y - ay)
            else:
                t = np.clip(((x - ax) * vx + (y - ay) * vy) / length, 0, 1)
                d = np.hypot(x - (ax + vx * t), y - (ay + vy * t))
            best = np.minimum(best, d)
    return np.clip(width / 2.0 + 0.5 - best, 0, 1)


def icons():
    for name, d in ICON_PATHS.items():
        lines = parse_path(d)
        big, small = ICON_STROKE.get(name, (1.6, 2.0))
        for suffix, size, units in (("", 64, big), ("S", 32, small)):
            k = size / 24.0
            scaled = [[(px * k, py * k) for px, py in line] for line in lines]
            save(ICONS, name + suffix, white(stroke(scaled, size, size, units * k)))


# Preview: the panel composited from the files above ------------------------------
Z = 2  # preview pixels per panel pixel


def load(folder, name):
    return np.asarray(Image.open(os.path.join(folder, name + ".png")).convert("RGBA"), dtype=np.float64) / 255.0


class Canvas:
    def __init__(self, w, h, back):
        self.w, self.h = w, h
        self.px = image(rgb(back), np.ones((h * Z, w * Z)))
        self.cache = {}

    def art(self, folder, name):
        key = folder + name
        if key not in self.cache:
            self.cache[key] = load(folder, name)
        return self.cache[key]

    def paste(self, src, x, y, w, h, tint=(1, 1, 1), alpha=1.0):
        """A texel block stretched over a panel-pixel rectangle, vertex-tinted."""
        x0, y0 = int(round(x * Z)), int(round(y * Z))
        x1, y1 = int(round((x + w) * Z)), int(round((y + h) * Z))
        if x1 <= x0 or y1 <= y0 or src.shape[0] == 0 or src.shape[1] == 0:
            return
        im = Image.fromarray(np.clip(np.rint(src * 255), 0, 255).astype(np.uint8), "RGBA")
        block = np.asarray(im.resize((x1 - x0, y1 - y0), Image.BILINEAR), dtype=np.float64) / 255.0
        block[..., :3] *= np.asarray(tint[:3])
        block[..., 3] *= alpha
        cx0, cy0 = max(x0, 0), max(y0, 0)
        cx1, cy1 = min(x1, self.w * Z), min(y1, self.h * Z)
        if cx1 <= cx0 or cy1 <= cy0:
            return
        part = block[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0]
        self.px[cy0:cy1, cx0:cx1] = over(self.px[cy0:cy1, cx0:cx1], part)

    def solid(self, x, y, w, h, color, alpha=1.0):
        self.paste(np.ones((2, 2, 4)), x, y, w, h, color, alpha)

    def slice(self, name, x, y, w, h, tint=(1, 1, 1), alpha=1.0):
        """The same cut as Slice:Fit in BindPanelA.lua."""
        s, src = SHAPES[name], self.art(PANEL, name)
        rows = s["rows"]
        f = h / float(s["b"] - s["t"]) if rows == 1 else 0.5
        us = [0, s["l"] + s["cap"], s["r"] - s["cap"], s["w"]]
        xs = [x - s["l"] * f, x + s["cap"] * f, x + w - s["cap"] * f, x + w + (s["w"] - s["r"]) * f]
        if rows == 1:
            vs = [0, s["h"]]
            ys = [y - s["t"] * f, y + h + (s["h"] - s["b"]) * f]
        else:
            vs = [0, s["t"] + s["cap"], s["b"] - s["cap"], s["h"]]
            ys = [y - s["t"] * f, y + s["cap"] * f, y + h - s["cap"] * f, y + h + (s["h"] - s["b"]) * f]
        for r in range(len(vs) - 1):
            for c in range(3):
                self.paste(src[vs[r]:vs[r + 1], us[c]:us[c + 1]], xs[c], ys[r], xs[c + 1] - xs[c], ys[r + 1] - ys[r],
                           tint, alpha)

    def icon(self, name, x, y, size, tint, alpha=1.0, folder=ICONS):
        self.paste(self.art(folder, name), x, y, size, size, tint, alpha)

    def text(self, words, x, y, size, color, anchor="la", alpha=1.0):
        im = Image.fromarray(np.clip(np.rint(self.px * 255), 0, 255).astype(np.uint8), "RGBA")
        layer = Image.new("RGBA", im.size, (0, 0, 0, 0))
        draw = ImageDraw.Draw(layer)
        c = tuple(int(round(v * 255)) for v in color[:3]) + (int(round(alpha * 255)),)
        draw.text((x * Z, y * Z), words, font=font(size), fill=c, anchor=anchor)
        self.px = np.asarray(Image.alpha_composite(im, layer), dtype=np.float64) / 255.0

    def save(self, path):
        Image.fromarray(np.clip(np.rint(self.px * 255), 0, 255).astype(np.uint8), "RGBA").convert("RGB").save(path)


_fonts = {}


def font(size):
    if size not in _fonts:
        for path in (r"C:\Windows\Fonts\georgia.ttf", "DejaVuSerif.ttf"):
            try:
                _fonts[size] = ImageFont.truetype(path, int(round(size * Z)))
                break
            except OSError:
                continue
        else:
            _fonts[size] = ImageFont.load_default()
    return _fonts[size]


def text_width(words, size):
    return font(size).getlength(words) / Z


# The clean theme's palette (docs/CLEAN-SKIN.md), as UI.Kit.C would hold it.
P = dict(window1=rgb("#261910"), window2=rgb("#17100A"), slot=rgb("#0F0A06"), raised=rgb("#2A1D10"),
         border=rgb("#5A4326"), faint=rgb("#4A3620"), amber=rgb("#F2CC6B"), amberMuted=rgb("#8A6A34"),
         text=rgb("#F0E2C4"), title=rgb("#FFF3D6"), muted=rgb("#B8A584"), red=rgb("#FF9AA8"),
         friendly=rgb("#33937F"), hostile=rgb("#C2414F"), ink=rgb("#2A1A0C"))


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


BRIGHT = mix(P["amber"], (1, 1, 1), 0.45)
W, PAD = 340, 14
INNER = W - PAD * 2
WELL_H, CHIP_H, CHIP_GAP, TOOL_H = 124, 24, 6, 46
TIERS = dict(big=dict(h=52, font=22, pad=16, min=52, drop=5, gap=22),
             mid=dict(h=40, font=17, pad=12, min=40, drop=4, gap=18),
             small=dict(h=28, font=12, pad=8, min=28, drop=3, gap=13))


def ring(c, x, y, size, scope):
    c.icon("RingBack", x, y, size, (1, 1, 1), folder=PANEL)
    if scope == "ANY":
        c.icon("RingLeft", x, y, size, P["friendly"], folder=PANEL)
        c.icon("RingRight", x, y, size, P["hostile"], folder=PANEL)
    else:
        c.icon("Ring", x, y, size, P["friendly"] if scope == "HELP" else P["hostile"], folder=PANEL)


def cap(c, words, x, y, tier, look):
    width = max(tier["min"], math.ceil(text_width(words, tier["font"])) + tier["pad"] * 2)
    height = tier["h"] + tier["drop"]
    if look == "lit":
        c.slice("Cap", x, y, width, height)
        ink = P["ink"]
    elif look == "dim":
        c.slice("CapDim", x, y, width, height, mix(P["raised"], P["muted"], 0.18))
        ink = P["muted"]
    else:
        c.paste(c.art(PANEL, "Dash"), x, y, width, tier["h"], P["amberMuted"])
        ink = P["amber"]
    c.text(words, x + width / 2.0, y + tier["h"] / 2.0, tier["font"], ink, "mm")
    return width


def cap_width(words, tier):
    return max(tier["min"], math.ceil(text_width(words, tier["font"])) + tier["pad"] * 2)


def panel(state):
    """One panel state, laid out as Refresh does in BindPanelA.lua."""
    mode = state["mode"]
    chips = state["chips"]
    rows_h = 58 + 34 + 10 + (30 if mode in ("click", "pad") else 0) + WELL_H + 10 + CHIP_H + 12 + TOOL_H + 4
    margin = 26
    c = Canvas(W + margin * 2, rows_h + margin * 2, "#0B0806")
    ox, oy = margin, margin
    H = rows_h
    # The shell (the skin's job in game): window gradient, rims, the engine's close.
    grad = np.ones((64, 2, 4))
    grad[..., :3] = vertical(P["window1"], P["window2"], np.arange(64)[:, None] * np.ones((1, 2)), 0, 63)
    c.solid(ox - 2, oy - 2, W + 4, H + 4, (0, 0, 0))
    c.solid(ox - 1, oy - 1, W + 2, H + 2, rgb("#7A5C2E"))
    c.paste(grad, ox, oy, W, H)
    c.solid(ox, oy, W, 1, (1, 0.88, 0.63), 0.10)
    c.slice("Round", ox + W - 26, oy + 4, 22, 22, rgb("#1C130C"))
    c.slice("RoundRim", ox + W - 26, oy + 4, 22, 22, P["border"])
    c.icon("CloseS", ox + W - 21, oy + 9, 12, P["text"])

    # Header.
    c.solid(ox + PAD - 1, oy + 11, 38, 38, rgb("#7A5C2E"))
    c.solid(ox + PAD, oy + 12, 36, 36, (0, 0, 0))
    icon = np.ones((34, 34, 4))
    t = (np.arange(34)[:, None] + np.arange(34)[None, :]) / 66.0
    icon[..., :3] = np.asarray(rgb("#FFF1A8")) * (1 - t[..., None]) + np.asarray(rgb("#E09A2B")) * t[..., None]
    c.paste(icon, ox + PAD + 1, oy + 13, 34, 34)
    c.text(state["name"], ox + PAD + 46, oy + 13, 16, P["title"])
    c.text(state["rank"], ox + PAD + 46, oy + 33, 11, P["muted"])

    # Mode tray: three icons, the picked one gold.
    y = 58
    c.slice("Round", ox + PAD, oy + y, 148, 34, P["slot"])
    c.slice("RoundRim", ox + PAD, oy + y, 148, 34, P["border"])
    for i, (m, file, label) in enumerate((("key", "Key", "Key"), ("click", "Click", "Click-cast"), ("pad", "Pad", "Gamepad"))):
        sx, sy = ox + PAD + 3 + i * 48, oy + y + 3
        on = m == mode
        if on:
            c.slice("RoundGrad", sx, sy, 46, 28, mix(P["raised"], P["amber"], 0.36))
            c.slice("RoundRim", sx, sy, 46, 28, P["amber"])
            c.text(label, ox + PAD + 148 + 12, oy + y + 17, 14, P["amber"], "lm")
        c.icon(file, sx + 11, sy + 2, 24, BRIGHT if on else P["muted"])
    y += 34 + 10

    # Friendly / Hostile, or Bar 1-3.
    def pill(x, words, w, on, color, solid):
        if on:
            c.slice("Pill", x, oy + y, w, 22, color if solid else mix(P["raised"], color, 0.24), 0.92 if solid else 1)
            c.slice("PillRim", x, oy + y, w, 22, mix(color, (1, 1, 1), 0.25) if solid else color)
            c.text(words, x + w / 2.0, oy + y + 11, 11, (1, 1, 1) if solid else BRIGHT, "mm")
        else:
            c.slice("Pill", x, oy + y, w, 22, P["raised"], 0.78)
            c.slice("PillRim", x, oy + y, w, 22, P["border"])
            c.text(words, x + w / 2.0, oy + y + 11, 11, P["muted"], "mm")

    if mode == "click":
        scope = state["scope"]
        pill(ox + PAD, "Friendly", 84, scope != "HARM", P["friendly"], True)
        pill(ox + PAD + 90, "Hostile", 84, scope != "HELP", P["hostile"], True)
        y += 30
    elif mode == "pad":
        for bar in range(3):
            pill(ox + PAD + bar * 60, "Bar %d" % (bar + 1), 54, bar + 1 == state.get("bar", 1), P["amber"], False)
        y += 30

    # The well.
    wx, wy = ox + PAD, oy + y
    listening = state.get("listening")
    if listening:
        c.slice("BoxGlow", wx, wy, INNER, WELL_H, P["amber"], 0.34)
    c.slice("Box", wx, wy, INNER, WELL_H, P["slot"])
    c.slice("BoxShade", wx, wy, INNER, WELL_H, (0, 0, 0), 1.0)
    if listening:
        c.slice("BoxGlowIn", wx, wy, INNER, WELL_H, P["amber"], 0.15)
    c.slice("BoxRim", wx, wy, INNER, WELL_H, P["amber"] if listening else P["border"])
    cy = wy + WELL_H / 2.0
    if listening:
        tier = TIERS["mid"]
        items = [("Shift", "lit" if "Shift" in listening else "dim"), ("Ctrl", "dim"), ("Alt", "dim")]
        total = sum(cap_width(w_, tier) for w_, _ in items) + 6 * (len(items) - 1)
        x = wx + (INNER - total) / 2.0
        for words, look in items:
            x += cap(c, words, x, cy - 32 - (tier["h"] + tier["drop"]) / 2.0, tier, look) + 6
        c.text(state["prompt"], wx + INNER / 2.0, cy + 6, 14, BRIGHT, "mm")
        small = TIERS["small"]
        esc = cap_width("Esc", small)
        total = esc + 6 + text_width("Cancel", 11)
        x = wx + (INNER - total) / 2.0
        cap(c, "Esc", x, wy + WELL_H - 8 - (small["h"] + small["drop"]), small, "dim")
        c.text("Cancel", x + esc + 6, wy + WELL_H - 8 - (small["h"] + small["drop"]) / 2.0 - 1, 11, P["muted"], "lm")
    else:
        tier = TIERS["big"]
        words = state["caps"]
        total = sum(cap_width(w_, tier) for w_ in words) + tier["gap"] * (len(words) - 1)
        x = wx + (INNER - total) / 2.0
        top = cy - 10 - (tier["h"] + tier["drop"]) / 2.0
        first = x
        for i, w_ in enumerate(words):
            x += cap(c, w_, x, top, tier, "lit")
            if i < len(words) - 1:
                c.text("+", x + tier["gap"] / 2.0, top + tier["h"] / 2.0, tier["font"] - 4, P["muted"], "mm")
            x += tier["gap"]
        if mode == "click":
            ring(c, first - 7, top + tier["h"] + tier["drop"] - 13, 20, state["scope"])
        c.text("REBIND", wx + INNER / 2.0, wy + WELL_H - 17, 10, P["muted"], "mm")
    y += WELL_H + 10

    # Chips.
    c.text("Bindings", ox + PAD, oy + y + 12, 11, P["muted"], "lm")
    x = math.ceil(text_width("Bindings", 11)) + 10
    for chip in chips:
        words, kind, selected = chip["text"], chip["kind"], chip.get("selected")
        width = 26 + math.ceil(text_width(words, 11)) + 4 + 20 + 3
        cx, cy = ox + PAD + x, oy + y
        if selected:
            c.slice("PillGlow", cx, cy, width, CHIP_H, P["amber"], 0.55)
            c.slice("Pill", cx, cy, width, CHIP_H, mix(P["raised"], P["amber"], 0.24))
            c.slice("PillRim", cx, cy, width, CHIP_H, P["amber"])
        else:
            c.slice("Pill", cx, cy, width, CHIP_H, P["raised"])
            c.slice("PillRim", cx, cy, width, CHIP_H, P["border"])
        tint = BRIGHT if selected else P["muted"]
        if kind == "click":
            ring(c, cx + 8, cy + 6, 12, chip["scope"])
        else:
            c.icon("KeyS" if kind == "key" else "PadS", cx + 7, cy + 5, 14, tint)
        c.text(words, cx + 26, cy + 12, 11, BRIGHT if selected else P["text"], "lm")
        c.icon("CloseS", cx + width - 3 - 15, cy + 7, 10, P["muted"], 0.9)
        x += width + CHIP_GAP
    adding = listening and state.get("adding")
    c.paste(c.art(PANEL, "Dash"), ox + PAD + x, oy + y, CHIP_H, CHIP_H, BRIGHT if adding else P["amberMuted"])
    c.icon("PlusS", ox + PAD + x + 6, oy + y + 6, 12, BRIGHT if adding else P["amber"])
    y += CHIP_H + 12

    # Toolbar: Icon, Macro, Highest rank, Remove.
    c.solid(ox + 4, oy + y, W - 8, H - y - 4, (0, 0, 0), 0.28)
    c.solid(ox + 4, oy + y, W - 8, 1, P["faint"])
    cells = [("ImageS", "Icon", 1, P["text"], 0.85), ("MacroS", "Macro", 1, P["text"], 0.85),
             ("RankS", "Highest rank", 1.3, BRIGHT, 1), ("TrashS", "Remove", 1, P["red"], 1)]
    unit = (W - 8) / sum(cell[2] for cell in cells)
    x = ox + 4
    for i, (file, words, weight, color, alpha) in enumerate(cells):
        width = unit * weight
        if i > 0:
            c.solid(x, oy + y + 1, 1, TOOL_H - 1, P["faint"], 0.6)
        if words == "Highest rank":
            c.solid(x + width / 2.0 - 9, oy + y + 1, 18, 2, P["amber"])
        c.icon(file, x + width / 2.0 - 8, oy + y + 8, 16, color, alpha)
        c.text(words, x + width / 2.0, oy + y + 33, 11, color, "mm", alpha)
        x += width
    return c


def preview(folder):
    os.makedirs(folder, exist_ok=True)
    states = {
        "key": dict(mode="key", name="Holy Light", rank="Rank 4", caps=["Shift", "2"],
                    chips=[dict(text="S-2", kind="key", selected=True), dict(text="M3", kind="click", scope="HELP"),
                           dict(text="LT+South  B2", kind="pad")]),
        "click-both": dict(mode="click", name="Holy Light", rank="Rank 4", caps=["Shift", "Middle"], scope="ANY",
                           chips=[dict(text="S-2", kind="key"), dict(text="S-M3", kind="click", scope="ANY", selected=True),
                                  dict(text="M4", kind="click", scope="HARM")]),
        "listening": dict(mode="key", name="Holy Light", rank="Rank 4", listening=["Shift"], adding=True,
                          prompt="Press a key",
                          chips=[dict(text="S-2", kind="key"), dict(text="M3", kind="click", scope="HELP")]),
    }
    for name, state in states.items():
        path = os.path.join(folder, "preview-panel-%s.png" % name)
        panel(state).save(path)
        print("wrote", path)


if __name__ == "__main__":
    surfaces()
    icons()
    print("wrote", PANEL)
    print("wrote", ICONS)
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])
