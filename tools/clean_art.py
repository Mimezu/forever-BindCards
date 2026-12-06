"""Clean Forever skin art for BindCards (Assets/Clean/Skin).

    python tools/clean_art.py                  # write the PNGs
    python tools/clean_art.py --preview X.png  # also composite a mock window

Every image is a power-of-two 9-slice: fixed corners of `margin` texels,
stretchable edges and centre. Vertical gradients live only between the top and
bottom margins, so stretching never bends them. Sizes, margins and outsets
must match the ART table in CleanSkin.lua (tests/ForeverCleanSkin.lua checks
the sizes). "Neutral" pieces are grey ramps tinted by vertex colour in game.
"""
import os
import sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

SS = 8  # supersampling
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Assets", "Clean", "Skin")


def rgb(hex_):
    return tuple(int(hex_[i:i + 2], 16) for i in (0, 2, 4))


# Tokens (docs/CLEAN-SKIN.md)
WINDOW_TOP, WINDOW_BOTTOM = rgb("261910"), rgb("17100A")
WELL_TOP, WELL_BOTTOM = rgb("0F0A06"), rgb("150E09")
BUTTON_TOP, BUTTON_BOTTOM = rgb("6B4A1C"), rgb("3F2A10")
GOLD = rgb("F2CC6B")
GOLD_TOP, GOLD_BOTTOM = rgb("FFF1A8"), rgb("E09A2B")
TOP_LIGHT = (255, 225, 160)

# name -> (size, margin, outset); mirrored by ART in CleanSkin.lua
SPEC = {
    "window": (64, 12, 0), "panel": (64, 8, 0), "well": (64, 8, 0), "edit": (64, 8, 0),
    "tile": (64, 6, 0), "button": (64, 6, 0), "button_down": (64, 6, 0),
    "button_gold": (64, 6, 0), "tab": (64, 6, 0), "tab_selected": (64, 10, 0),
    "rim8": (64, 12, 0), "rim6": (64, 8, 0), "rim5": (64, 6, 0), "rim3": (64, 6, 0),
    "glow": (64, 22, 14), "shadow": (128, 48, 24),
}


def shape(size, inset, radius, dy=0.0):
    """Anti-aliasing source: a rounded rectangle mask at SS resolution."""
    mask = Image.new("L", (size * SS, size * SS), 0)
    a, b = inset * SS, (size - inset) * SS - 1
    ImageDraw.Draw(mask).rounded_rectangle(
        (a, a + dy * SS, b, b + dy * SS), radius=max(0, radius) * SS, fill=255)
    return mask


def ramp(size, margin, top, bottom):
    """Vertical gradient: flat inside the margins, linear between them."""
    image = Image.new("RGB", (size * SS, size * SS))
    draw = ImageDraw.Draw(image)
    first, last = margin * SS, (size - margin) * SS
    for y in range(size * SS):
        t = min(1.0, max(0.0, (y - first) / float(last - first)))
        draw.line((0, y, size * SS, y),
                  fill=tuple(int(round(top[i] + (bottom[i] - top[i]) * t)) for i in range(3)))
    return image


def flat(size, color):
    return Image.new("RGB", (size * SS, size * SS), color)


def scale(mask, factor):
    return mask.point(lambda v: int(v * factor))


def blur(mask, radius):
    return mask.filter(ImageFilter.GaussianBlur(radius * SS))


def paint(base, color, mask):
    """Composite a solid colour through a mask onto an RGB image."""
    base.paste(flat(base.size[0] // SS, color), (0, 0), mask)


def finish(rgb_image, alpha):
    image = rgb_image.convert("RGBA")
    image.putalpha(alpha)
    return image.resize((image.size[0] // SS, image.size[1] // SS), Image.BOX)


def inner_shadow(size, inset, radius, dy, sigma, strength):
    """Soft shadow cast by the rim onto the inside (CSS inset shadow)."""
    inside = shape(size, inset, radius)
    hole = ImageChops.invert(shape(size, inset, radius, dy))
    return scale(ImageChops.multiply(blur(hole, sigma), inside), strength)


def top_light(size, inset, radius):
    """One-pixel crescent that follows the top edge."""
    return ImageChops.subtract(shape(size, inset, radius), shape(size, inset, radius, 1))


def gray(v):
    c = int(round(v * 255))
    return (c, c, c)


def surface(name, radius, top, bottom, edge=True, light=None, shadow=None, glow=None):
    """A filled piece: optional 1 px black outer edge, gradient, light, shadows."""
    size, margin, _ = SPEC[name]
    inset = 1 if edge else 0
    fill = shape(size, inset, radius - inset)
    # Colour under the anti-aliased rim: black edge, or the fill itself (no fringe).
    image = flat(size, (0, 0, 0)) if edge else ramp(size, margin, top, bottom)
    image.paste(ramp(size, margin, top, bottom), (0, 0), fill)
    if glow:      # warm glow from the rim inwards
        color, sigma, strength = glow
        paint(image, color, inner_shadow(size, inset, radius - inset, 0, sigma, strength))
    if shadow:    # dark inner shadow from the top
        dy, sigma, strength = shadow
        paint(image, (0, 0, 0), inner_shadow(size, inset, radius - inset, dy, sigma, strength))
    if light:
        color, strength = light
        paint(image, color, scale(top_light(size, inset + 1, radius - inset - 1), strength))
    return finish(image, shape(size, 0, radius))


def rim(name, radius, inset):
    size = SPEC[name][0]
    ring = ImageChops.subtract(shape(size, inset, radius - inset),
                               shape(size, inset + 1, radius - inset - 1))
    return finish(flat(size, (255, 255, 255)), ring)


def glow():
    size, _, outset = SPEC["glow"]
    body = shape(size, outset, 6)
    halo = blur(body, 5.0)
    ring = blur(ImageChops.subtract(shape(size, outset - 2, 8), shape(size, outset + 1, 5)), 0.6)
    return finish(flat(size, (255, 255, 255)), ImageChops.lighter(halo, scale(ring, 0.9)))


def drop_shadow():
    size, _, outset = SPEC["shadow"]
    return finish(flat(size, (0, 0, 0)), scale(blur(shape(size, outset, 8, 5), 7.0), 0.75))


def close():
    size = 32
    mask = Image.new("L", (size * SS, size * SS), 0)
    draw = ImageDraw.Draw(mask)
    a, b, w = 9.5 * SS, 22.5 * SS, int(2.6 * SS)
    for line in ((a, a, b, b), (b, a, a, b)):
        draw.line(line, fill=255, width=w)
        for x, y in (line[:2], line[2:]):
            draw.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)
    return finish(flat(size, (255, 255, 255)), mask)


def build():
    art = {
        # Window: token gradient, black outer edge, warm light under the rim.
        "window": surface("window", 8, WINDOW_TOP, WINDOW_BOTTOM, light=(TOP_LIGHT, 0.10)),
        # Neutral panel/card: tinted in game with the colour the addon asks for.
        "panel": surface("panel", 6, gray(0.88), gray(0.80), light=((255, 255, 255), 1.0)),
        "well": surface("well", 5, WELL_TOP, WELL_BOTTOM, edge=False, shadow=(1.5, 2.2, 0.80)),
        "edit": surface("edit", 5, WELL_TOP, WELL_BOTTOM, edge=False, shadow=(1.5, 2.0, 0.70)),
        "tile": surface("tile", 3, WELL_TOP, WELL_BOTTOM, shadow=(1.0, 1.6, 0.70)),
        # Neutral raised control: 0.88 -> 0.52 is the token button gradient
        # around its middle colour (CleanSkin scales the tint by 1 / 0.70).
        "button": surface("button", 5, gray(0.88), gray(0.52), edge=False,
                          light=((255, 255, 255), 0.45)),
        "button_down": surface("button_down", 5, gray(0.50), gray(0.60), edge=False,
                               shadow=(1.5, 1.6, 0.55)),
        "button_gold": surface("button_gold", 5, GOLD_TOP, GOLD_BOTTOM, edge=False,
                               light=((255, 252, 232), 0.85)),
        "tab": surface("tab", 5, gray(0.92), gray(0.80), edge=False, light=((255, 255, 255), 0.5)),
        "tab_selected": surface("tab_selected", 5, BUTTON_TOP, BUTTON_BOTTOM, edge=False,
                                glow=(GOLD, 3.0, 0.30), light=(TOP_LIGHT, 0.25)),
        "rim8": rim("rim8", 8, 1), "rim6": rim("rim6", 6, 1),
        "rim5": rim("rim5", 5, 0), "rim3": rim("rim3", 3, 1),
        "glow": glow(), "shadow": drop_shadow(), "close": close(),
    }
    os.makedirs(OUT, exist_ok=True)
    for name, image in art.items():
        image.save(os.path.join(OUT, name + ".png"), optimize=True)
    return art


# Preview ---------------------------------------------------------------------
# Composites the pieces the way CleanSkin.lua does (same slices and tints).
def tinted(image, color):
    r, g, b = [min(1.0, c) for c in color[:3]]
    a = color[3] if len(color) > 3 else 1.0
    bands = image.split()
    return Image.merge("RGBA", (bands[0].point(lambda v: int(v * r)), bands[1].point(lambda v: int(v * g)),
                                bands[2].point(lambda v: int(v * b)), bands[3].point(lambda v: int(v * a))))


def nine(canvas, art, name, x, y, w, h, color=(1, 1, 1, 1), hollow=False):
    size, margin, outset = SPEC[name]
    image = tinted(art[name], color)
    x, y, w, h = x - outset, y - outset, w + 2 * outset, h + 2 * outset
    m = int(min(margin, w // 2, h // 2))
    xs = ((0, m, 0, margin), (m, w - 2 * m, margin, size - margin), (w - m, m, size - margin, size))
    ys = ((0, m, 0, margin), (m, h - 2 * m, margin, size - margin), (h - m, m, size - margin, size))
    for row, (dy, dh, v0, v1) in enumerate(ys):
        for col, (dx, dw, u0, u1) in enumerate(xs):
            if dw <= 0 or dh <= 0 or (hollow and row == 1 and col == 1):
                continue
            piece = image.crop((u0, v0, u1, v1)).resize((dw, dh), Image.BILINEAR)
            canvas.alpha_composite(piece, (x + dx, y + dy))


def hexc(hex_, alpha=1.0):
    return tuple(c / 255.0 for c in rgb(hex_)) + (alpha,)


def preview(art, path):
    scale_up = 2
    W, H = 660, 430
    canvas = Image.new("RGBA", (W, H), rgb("0B0806") + (255,))
    draw = ImageDraw.Draw(canvas)

    def font(size):
        for name in ("georgia.ttf", "segoeui.ttf", "arial.ttf"):
            try:
                return ImageFont.truetype(name, size)
            except OSError:
                pass
        return ImageFont.load_default()

    def text(x, y, value, color, size=12, anchor="la"):
        draw.text((x, y), value, fill=rgb(color), font=font(size), anchor=anchor)

    gold, line, strong = hexc("F2CC6B"), hexc("4A3620"), hexc("5A4326")
    raised, hover, panel = hexc("2A1D11"), hexc("4F3614"), hexc("1C130C")

    def tint(color, k):
        return tuple(min(1.0, c * k) for c in color[:3]) + (color[3],)

    def button(x, y, w, h, label, state="normal", kind=None):
        if kind == "primary":
            shade = {"hover": 1.0, "pressed": 0.80, "disabled": 0.55}.get(state, 0.93)
            if state == "hover":
                nine(canvas, art, "glow", x, y, w, h, hexc("F2CC6B", 0.40), hollow=True)
            nine(canvas, art, "button_gold", x, y, w, h, (shade, shade, shade, 1))
            nine(canvas, art, "rim5", x, y, w, h, hexc("FFF6DC", 0.85), hollow=True)
            text(x + w // 2, y + h // 2, label, "2A1A0C", 12, "mm")
            return
        fill = hover if state in ("hover", "pressed", "selected") else raised
        if state == "disabled":
            fill = tint(raised, 0.6)
        if state == "selected":
            nine(canvas, art, "glow", x, y, w, h, hexc("F2CC6B", 0.80), hollow=True)
        elif state == "hover":
            nine(canvas, art, "glow", x, y, w, h, hexc("F2CC6B", 0.35), hollow=True)
        nine(canvas, art, "button_down" if state == "pressed" else "button", x, y, w, h, tint(fill, 1 / 0.70))
        edge = gold if state in ("hover", "pressed", "selected") else strong
        if kind == "danger" and state == "normal":
            edge = hexc("8E444C")
        nine(canvas, art, "rim5", x, y, w, h, edge if state != "disabled" else hexc("5A4326", 0.5), hollow=True)
        ink = {"disabled": "8F7D60", "selected": "FFE7A6", "hover": "FFF3D6"}.get(state, "F0E2C4")
        text(x + w // 2, y + h // 2, label, "FF9AA8" if kind == "danger" else ink, 12, "mm")

    def tab(x, y, w, h, label, selected=False):
        if selected:
            nine(canvas, art, "glow", x, y, w, h, hexc("F2CC6B", 0.80), hollow=True)
            nine(canvas, art, "tab_selected", x, y, w, h)
            nine(canvas, art, "rim5", x, y, w, h, gold, hollow=True)
        else:
            nine(canvas, art, "tab", x, y, w, h, tint(hexc("150E09"), 1.12))
            nine(canvas, art, "rim5", x, y, w, h, strong, hollow=True)
        text(x + w // 2, y + h // 2, label, "FFE7A6" if selected else "B8A584", 12, "mm")

    # Window with drop shadow.
    wx, wy, ww, wh = 30, 24, 600, 380
    nine(canvas, art, "shadow", wx, wy, ww, wh)
    nine(canvas, art, "window", wx, wy, ww, wh)
    nine(canvas, art, "rim8", wx, wy, ww, wh, hexc("7A5C2E"), hollow=True)
    # Header row.
    text(wx + 16, wy + 13, "BindCards", "FFF3D6", 17)
    button(wx + 120, wy + 11, 60, 24, "+ Card", kind="primary")
    button(wx + 188, wy + 12, 52, 22, "Binder", "selected")
    button(wx + 246, wy + 12, 48, 22, "Panel")
    button(wx + 420, wy + 11, 52, 24, "Spells", "hover")
    button(wx + 478, wy + 11, 52, 24, "Menu")
    # Close: hovered plate with the smooth cross.
    nine(canvas, art, "button", wx + 562, wy + 11, 24, 24, tint(raised, 1 / 0.70))
    nine(canvas, art, "rim5", wx + 562, wy + 11, 24, 24, strong, hollow=True)
    cross = tinted(art["close"], hexc("D9C7A3")).resize((14, 14), Image.LANCZOS)
    canvas.alpha_composite(cross, (wx + 567, wy + 16))
    # Card stack panel with nav rows.
    nx, ny, nw, nh = wx + 12, wy + 50, 150, 318
    nine(canvas, art, "panel", nx, ny, nw, nh, tint(panel, 1 / 0.84))
    nine(canvas, art, "rim6", nx, ny, nw, nh, line, hollow=True)
    text(nx + 12, ny + 11, "CARD STACK", "B8A584", 10)
    for i, (label, state) in enumerate((("Paladin", "normal"), ("Holy", "selected"), ("Mounted", "normal"))):
        ry = ny + 40 + i * 30
        if state == "selected":
            nine(canvas, art, "glow", nx + 8, ry, nw - 16, 24, hexc("F2CC6B", 0.80), hollow=True)
        nine(canvas, art, "button", nx + 8, ry, nw - 16, 24, tint(raised if state == "selected" else panel, 1 / 0.70))
        nine(canvas, art, "rim5", nx + 8, ry, nw - 16, 24, gold if state == "selected" else line, hollow=True)
        text(nx + 30, ry + 12, label, "F0E2C4" if state == "selected" else "B8A584", 12, "lm")
        draw.ellipse((nx + 16, ry + 9, nx + 22, ry + 15), fill=rgb("4FB39C" if i < 2 else "8F7D60"))
    # Tabs above a card.
    cx, cy, cw, ch = wx + 174, wy + 82, 414, 190
    tab(cx + 8, cy - 30, 86, 26, "Paladin", True)
    tab(cx + 100, cy - 30, 74, 26, "Holy")
    tab(cx + 180, cy - 30, 86, 26, "Mounted")
    nine(canvas, art, "panel", cx, cy, cw, ch, tint(panel, 1 / 0.84))
    nine(canvas, art, "rim6", cx, cy, cw, ch, line, hollow=True)
    text(cx + 14, cy + 12, "PALADIN", "B8A584", 10)
    icons = (("9FC4D8", "35566B"), ("FFF1A8", "E09A2B"), ("E8772E", "6B1D0C"), ("FFE9A0", "C9841C"),
             None, ("7F8FD6", "2B2F6E"), ("FFF6DC", "D8B98A"), None)
    keys = ("1", "S-2", "3", "E", "", "F1", "M3", "")
    for i, pair in enumerate(icons):
        tx, ty = cx + 14 + (i % 6) * 64, cy + 34 + (i // 6) * 64
        selected = i == 1
        if selected:
            nine(canvas, art, "glow", tx, ty, 54, 54, hexc("F2CC6B", 0.80), hollow=True)
        nine(canvas, art, "tile", tx, ty, 54, 54)
        nine(canvas, art, "rim3", tx, ty, 54, 54, gold if selected else (line if pair else hexc("2A1E12")), hollow=True)
        if pair:
            a, b = rgb(pair[0]), rgb(pair[1])
            art_icon = Image.new("RGB", (44, 44))
            art_icon.putdata([tuple(int(a[k] + (b[k] - a[k]) * (px + py) / 86.0) for k in range(3))
                              for py in range(44) for px in range(44)])
            canvas.paste(art_icon, (tx + 5, ty + 5))
            draw.text((tx + 48, ty + 5), keys[i], fill=rgb("FFF3D6"), font=font(13), anchor="ra",
                      stroke_width=1, stroke_fill=(0, 0, 0))
        else:
            text(tx + 27, ty + 27, "+", "8F7D60", 14, "mm")
    # Inset well with an edit box and buttons.
    ex, ey = cx, cy + ch + 12
    nine(canvas, art, "well", ex, ey, cw, 84)
    nine(canvas, art, "rim5", ex, ey, cw, 84, hexc("3A2A18"), hollow=True)
    text(ex + 14, ey + 12, "Name", "B8A584", 12)
    nine(canvas, art, "glow", ex + 60, ey + 8, 180, 24, hexc("F2CC6B", 0.50), hollow=True)
    nine(canvas, art, "edit", ex + 60, ey + 8, 180, 24)
    nine(canvas, art, "rim5", ex + 60, ey + 8, 180, 24, gold, hollow=True)
    text(ex + 70, ey + 20, "Holy Light", "F0E2C4", 12, "lm")
    nine(canvas, art, "edit", ex + 250, ey + 8, 150, 24)
    nine(canvas, art, "rim5", ex + 250, ey + 8, 150, 24, strong, hollow=True)
    text(ex + 260, ey + 20, "Search", "8F7D60", 12, "lm")
    button(ex + 14, ey + 46, 74, 26, "Save", kind="primary")
    button(ex + 96, ey + 46, 74, 26, "Hover", "hover", kind="primary")
    button(ex + 178, ey + 46, 64, 26, "Icon")
    button(ex + 248, ey + 46, 64, 26, "Pressed", "pressed")
    button(ex + 318, ey + 46, 30, 26, "Off", "disabled")
    button(ex + 354, ey + 46, 50, 26, "Remove", kind="danger")

    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    canvas = canvas.convert("RGB")
    canvas.save(path)
    root, ext = os.path.splitext(path)
    canvas.resize((W * scale_up, H * scale_up), Image.BICUBIC).save(root + "@2x" + ext)


if __name__ == "__main__":
    pieces = build()
    print("wrote %d images to %s" % (len(pieces), os.path.normpath(OUT)))
    if "--preview" in sys.argv:
        target = sys.argv[sys.argv.index("--preview") + 1]
        preview(pieces, target)
        print("preview " + target)
