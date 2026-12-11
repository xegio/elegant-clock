#!/usr/bin/env python3
"""Desktop preview of the Garmin face, and a check of its clock math.

Connect IQ code can't run without Garmin's SDK, so this is a line-by-line Python mirror
of source/ClockMath.mc and source/ElegantClockView.mc. It draws with the face's own
bitmap fonts (resources/*/fonts), so it also checks that the fonts are sound.

    python3 tools/preview/preview.py            # math check + screenshots/preview-sheet.png
    python3 tools/preview/preview.py --check    # math check only

Needs Python 3 and Pillow. Run from garmin/.
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SS = 4                      # supersampling
NUMERAL_R, FIELD_R = 0.82, 0.47

# ---------------------------------------------------------------------------------------
# ClockMath.mc, mirrored.


def norm(a):
    while a < 0.0:
        a += 360.0
    while a >= 360.0:
        a -= 360.0
    return a


def ang_dist(a, b):
    d = norm(abs(a - b))
    return 360.0 - d if d > 180.0 else d


def clamp(v, lo, hi):
    return lo if v < lo else (hi if v > hi else v)


def state(h, m, s):
    st = {}
    total = h + m / 60.0 + s / 3600.0
    st["hourA"] = norm(15.0 * total)
    st["minA"] = norm(15.0 * total + 6.0 * (m + s / 60.0))
    st["secA"] = norm(15.0 * total + 6.0 * s)
    st["dialA"] = norm(-15.0 * total)
    mf = m + s / 60.0
    if mf > 30.0:
        mf = 60.0 - mf
    st["glow"] = 1.0 - mf if mf <= 1.0 else 0.0
    st["glowGB"] = int(255.0 - 185.0 * st["glow"])
    st["num"] = []
    for n in range(1, 13):
        a = norm(n * 30.0 + st["dialA"])
        d = ang_dist(a, st["hourA"])
        base = int(85.0 + 35.0 * math.cos(math.radians(d)))
        boost = drop = 0.0
        if d <= 60.0:
            boost = 135.0 * (1.0 - d / 60.0)
            drop = 50.0 * (1.0 - d / 60.0)
        scale = 1.0 - d / 180.0 * 0.85
        st["num"].append({"angle": a, "r": clamp(int(base + boost), 50, 255),
                          "gb": clamp(int(base - drop), 50, 255), "scale": max(scale, 0.15)})
    return st


def check_math():
    vectors = json.load(open(os.path.join(ROOT, "..", "core", "test-vectors.json")))
    worst_a = worst_c = worst_g = 0.0
    for e in vectors:
        st = state(*e["t"])
        for k in ("hourA", "minA", "secA", "dialA"):
            worst_a = max(worst_a, ang_dist(st[k], e[k]))
        worst_g = max(worst_g, abs(st["glowGB"] - e["glowGB"]))
        for mine, ref in zip(st["num"], e["numerals"]):
            worst_a = max(worst_a, ang_dist(mine["angle"], ref["angle"]))
            worst_c = max(worst_c, abs(mine["r"] - ref["rgb"][0]), abs(mine["gb"] - ref["rgb"][1]))
    meet = all(ang_dist(state(h, 0, 0)["minA"], state(h, 0, 0)["hourA"]) < 1e-6 and
               ang_dist(state(h, 0, 0)["num"][(h % 12 or 12) - 1]["angle"], state(h, 0, 0)["hourA"]) < 1e-6
               for h in range(24))
    ok = worst_a < 0.02 and worst_c <= 1 and worst_g <= 1 and meet
    print(f"math: {len(vectors)} times, worst angle error {worst_a:.4f} deg, worst color error "
          f"{worst_c:.0f}, worst glow error {worst_g:.0f}, hands meet at all 24 hours: {meet}. "
          f"{'PASS' if ok else 'FAIL'}")
    return ok

# ---------------------------------------------------------------------------------------
# Bitmap fonts (BMFont text format), as the watch draws them.


class BMFont:
    def __init__(self, path):
        self.chars = {}
        folder = os.path.dirname(path)
        for line in open(path):
            parts = line.split()
            if not parts:
                continue
            kv = dict(p.split("=", 1) for p in parts[1:] if "=" in p)
            if parts[0] == "common":
                self.line_h = int(kv["lineHeight"])
            elif parts[0] == "page":
                self.page = Image.open(os.path.join(folder, kv["file"].strip('"'))).convert("L")
            elif parts[0] == "char":
                self.chars[chr(int(kv["id"]))] = {k: int(v) for k, v in kv.items()}

    def width(self, text):
        return sum(self.chars[ch]["xadvance"] for ch in text if ch in self.chars)

    def draw(self, img, x, y, text, color):
        """Center and vcenter at (x, y) in screen px; img is supersampled by SS."""
        pen = x - self.width(text) / 2.0
        top = y - self.line_h / 2.0
        for ch in text:
            g = self.chars.get(ch)
            if g is None:
                raise KeyError(f"font has no glyph for {ch!r}")
            mask = self.page.crop((g["x"], g["y"], g["x"] + g["width"], g["y"] + g["height"]))
            mask = mask.resize((g["width"] * SS, g["height"] * SS), Image.BILINEAR)
            ox = round((pen + g["xoffset"]) * SS)
            oy = round((top + g["yoffset"]) * SS)
            img.paste(Image.new("RGB", mask.size, color), (ox, oy), mask)
            pen += g["xadvance"]


def load_fonts(size):
    names = ["nums", "numm", "numl", "numxl", "value", "tiny"]
    folder = "resources" if size == 260 else f"resources-round-{size}x{size}"
    return {n: BMFont(os.path.join(ROOT, folder, "fonts", n + ".fnt")) for n in names}

# ---------------------------------------------------------------------------------------
# ElegantClockView.mc, mirrored.


def level(v):
    q = ((int(v) + 42) // 85) * 85
    return clamp(q, 0, 255)


def rgb(r, g, b):
    return (level(r), level(g), level(b))


SAMPLE = {1: ("62", None), 2: ("8432", None), 3: ("78%", 78), 4: ("64", 64), 5: ("23", None),
          6: ("1840", None), 7: ("12", None), 8: ("145", None), 9: ("11", "THU"), 10: ("71°", None),
          11: ("5:31", None), 12: ("1083", None), 13: ("3", None), 14: ("14", None), 15: ("97%", None),
          16: ("14", None), 17: ("42%", None), 18: ("6.4", None)}


class Face:
    def __init__(self, size, settings):
        self.size = size
        self.cx = self.cy = size // 2
        self.r = size // 2 - 2
        self.fonts = load_fonts(size)
        self.set = settings
        self.img = Image.new("RGB", (size * SS, size * SS), (0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def at(self, a, r, w):
        rad = math.radians(a)
        return (self.cx + math.sin(rad) * r + math.cos(rad) * w, self.cy - math.cos(rad) * r + math.sin(rad) * w)

    def S(self, p):
        return (p[0] * SS, p[1] * SS)

    def line(self, p, q, width, color):
        self.d.line([self.S(p), self.S(q)], fill=color, width=width * SS)
        for e in (p, q):   # round caps, as the watch draws wide lines
            self.disc(e[0], e[1], width / 2.0, color)

    def disc(self, x, y, r, color):
        self.d.ellipse([(x - r) * SS, (y - r) * SS, (x + r) * SS, (y + r) * SS], fill=color)

    def poly(self, pts, color):
        self.d.polygon([self.S(p) for p in pts], fill=color)

    def blade(self, a, length, tail, shoulder, w, lit, shade):
        tip, back = self.at(a, length, 0), self.at(a, -tail, 0)
        self.poly([back, self.at(a, shoulder, -w), tip], lit)
        self.poly([back, self.at(a, shoulder, w), tip], shade)

    def draw(self, h, m, s, awake):
        st = state(h, m, s)
        show_sec = awake and self.set["SecondHand"] == 1
        converging = m in (59, 0)
        R = float(self.r)
        big = self.r >= 125
        self.d.ellipse([(self.cx - R) * SS, (self.cy - R) * SS, (self.cx + R) * SS, (self.cy + R) * SS],
                       outline=rgb(85, 85, 85), width=SS)
        for bi in range(12):
            ba = st["dialA"] + 30.0 * bi
            nm = st["num"][(bi + 11) % 12]
            col = rgb(nm["r"], nm["gb"], nm["gb"]) if nm["scale"] >= 0.9 else rgb(170, 170, 170)
            self.line(self.at(ba, R * 0.93, 0), self.at(ba, R * 0.975, 0), 3 if big else 2, col)
        tiers = ["nums", "numm", "numl", "numxl"]
        for n in range(1, 13):
            nm = st["num"][n - 1]
            sc = nm["scale"]
            tier = 3 if sc >= 0.9 else (2 if sc >= 0.7 else (1 if sc >= 0.5 else 0))
            p = self.at(nm["angle"], R * NUMERAL_R, 0)
            font = self.fonts[tiers[tier]]
            if tier == 3:
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        if dx or dy:
                            font.draw(self.img, p[0] + dx, p[1] + dy, str(n), rgb(85, 0, 0))
            font.draw(self.img, p[0], p[1], str(n), rgb(nm["r"], nm["gb"], nm["gb"]))

        shown = self.fields(st, converging, R)

        g, gb = st["glow"], st["glowGB"]
        hand_lit = rgb(255, gb, gb)
        hand_shade = rgb(170 + int(85 * g), gb * 2 // 3, gb * 2 // 3)
        arm = rgb(170 + int(85 * g), 170 - int(100 * g), 170 - int(100 * g))
        red, red_shade = rgb(255, 0, 0), rgb(170, 0, 0)
        for k in range(1, 4):
            qa = norm(st["hourA"] + 90.0 * k)
            outer = R * 0.72
            for si in range(8):
                if shown[si] and ang_dist(qa, si * 45.0) < 18.0:
                    outer = R * (FIELD_R - 0.13)
            self.line(self.at(qa, 9.0 if big else 8.0, 0), self.at(qa, outer, 0), 1, arm)
        hw = 6.0 if big else 5.0
        self.blade(st["hourA"], R * 0.58, hw, R * 0.12, hw, red, red_shade)
        self.blade(st["minA"], R * 0.78, R * 0.14, R * 0.10, 4.0 if big else 3.5, hand_lit, hand_shade)
        if show_sec:
            self.line(self.at(st["secA"], -R * 0.18, 0), self.at(st["secA"], R * 0.9, 0), 1, hand_lit)
            cw = self.at(st["secA"], -R * 0.14, 0)
            self.disc(cw[0], cw[1], 3 if big else 2, hand_lit)
        cap = 7 if big else 6
        self.disc(self.cx, self.cy, cap, red_shade)
        self.disc(self.cx, self.cy, cap - 2, red)
        # Glass bead: a soft pink catch-light up and to the left, a white glint inside it.
        self.disc(self.cx - 1.5, self.cy - 1.5, 2, rgb(255, 170, 170))
        self.disc(self.cx - 2, self.cy - 2, 1, (255, 255, 255))
        return self.finish()

    def fields(self, st, converging, R):
        shown = [False] * 8
        fc = self.set["FieldColor"]
        value_col = rgb(255, 255, 255) if fc == 1 else (rgb(255, 85, 85) if fc == 2 else rgb(170, 170, 170))
        icon_col = rgb(170, 0, 0) if fc == 2 else rgb(170, 170, 170)
        faded = rgb(85, 85, 85)
        icon_s = R * 0.07
        value_h = self.fonts["value"].line_h
        slots = self.set["slots"]
        crowded = any(slots[i] and slots[(i + 1) % 8] for i in range(8))
        glass = self.set["FieldStyle"] == 0 and not crowded   # tiles only when each field has room
        for i in range(8):
            kind = self.set["slots"][i]
            if kind == 0:
                continue
            a = i * 45.0
            near_hour = ang_dist(a, st["hourA"])
            near_hand = min(near_hour, ang_dist(a, st["minA"]))
            crossed = near_hand < 26.0
            if (converging and near_hour < 35.0) or (crossed and self.set["FieldDodge"] == 1):
                continue
            fade = converging or crossed
            shown[i] = True
            p = self.at(a, R * FIELD_R, 0)
            x, y = int(p[0]), int(p[1])
            text, extra = SAMPLE[kind]
            icon_y = y - (value_h // 2) - 2 - int(icon_s)
            value_y = y + int(icon_s / 2)
            if glass:
                top_w = self.fonts["tiny"].width(extra) if kind == 9 else int(2 * icon_s)
                self.tile(x, icon_y - int(icon_s), value_y + value_h // 2,
                          max(self.fonts["value"].width(text), top_w), R, fade)
            if kind == 9:
                self.fonts["tiny"].draw(self.img, x, icon_y, extra, faded if fade else icon_col)
            else:
                self.icon(kind, x, icon_y, icon_s, faded if fade else icon_col, extra)
            self.fonts["value"].draw(self.img, x, value_y, text, faded if fade else value_col)
        return shown

    def tile(self, x, top, bottom, content_w, R, fade):
        """Glass tile behind a field: black body that hides what's behind, a fine rim,
        and a short bright edge along the top left, like light catching glass."""
        pad_x, pad_y = int(R * 0.06), int(R * 0.035)
        w = content_w + 2 * pad_x
        h = bottom - top + 2 * pad_y
        left, t = x - w // 2, top - pad_y
        r = min(int(R * 0.09), h // 2)
        self.d.rounded_rectangle([left * SS, t * SS, (left + w) * SS, (t + h) * SS], radius=r * SS,
                                 fill=(0, 0, 0), outline=rgb(85, 85, 85), width=SS)
        if not fade:
            self.line((left + r, t), (left + w * 0.55, t), 1, rgb(170, 170, 170))

    def icon(self, kind, x, y, s, col, extra):
        P = lambda pts: self.poly([(x + px * s, y + py * s) for px, py in pts], col)
        pen = 2 if s >= 7.0 else 1

        def L(pts):
            for a, b in zip(pts, pts[1:]):
                self.line((x + a[0] * s, y + a[1] * s), (x + b[0] * s, y + b[1] * s), pen, col)

        def ell(cx, cy, a, b):
            self.d.ellipse([(cx - a) * SS, (cy - b) * SS, (cx + a) * SS, (cy + b) * SS], fill=col)

        if kind == 1:
            self.disc(x - 0.45 * s, y - 0.3 * s, 0.52 * s, col)
            self.disc(x + 0.45 * s, y - 0.3 * s, 0.52 * s, col)
            P([(-0.96, -0.12), (0.96, -0.12), (0.0, 0.95)])
        elif kind == 2:
            ell(x - 0.45 * s, y - 0.38 * s, 0.3 * s, 0.45 * s)
            ell(x - 0.45 * s, y + 0.38 * s, 0.24 * s, 0.22 * s)
            ell(x + 0.45 * s, y - 0.12 * s, 0.3 * s, 0.45 * s)
            ell(x + 0.45 * s, y + 0.64 * s, 0.24 * s, 0.22 * s)
        elif kind in (3, 4):
            self.d.rounded_rectangle([(x - 0.95 * s) * SS, (y - 0.5 * s) * SS, (x + 0.8 * s) * SS, (y + 0.5 * s) * SS],
                                     radius=0.2 * s * SS, outline=col, width=SS)
            self.d.rectangle([(x + 0.8 * s) * SS, (y - 0.22 * s) * SS, (x + 0.98 * s) * SS, (y + 0.22 * s) * SS], fill=col)
            if kind == 4:
                P([(0.1, -0.42), (-0.35, 0.08), (-0.02, 0.08), (-0.12, 0.42), (0.33, -0.08), (0.0, -0.08)])
            else:
                w = 1.55 * s * clamp(extra or 0, 0, 100) / 100.0
                if w >= 1.0:
                    self.d.rectangle([(x - 0.85 * s) * SS, (y - 0.38 * s) * SS, (x - 0.85 * s + w) * SS, (y + 0.38 * s) * SS], fill=col)
        elif kind == 5:
            L([(-1.0, 0.2), (-0.55, -0.55), (-0.1, 0.55), (0.35, -0.55), (0.75, 0.25), (1.0, 0.0)])
        elif kind == 6:
            P([(0.0, -1.0), (0.3, -0.45), (0.55, -0.75), (0.72, 0.0), (0.6, 0.6), (0.3, 0.95),
               (-0.3, 0.95), (-0.6, 0.6), (-0.66, 0.05), (-0.35, -0.4)])
        elif kind == 7:
            P([(-1.0, 0.9), (-1.0, 0.35), (-0.35, 0.35), (-0.35, -0.25), (0.3, -0.25), (0.3, -0.85), (1.0, -0.85), (1.0, 0.9)])
        elif kind == 8:
            P([(0.25, -1.0), (-0.6, 0.15), (-0.05, 0.15), (-0.25, 1.0), (0.6, -0.2), (0.05, -0.2)])
        elif kind == 10:
            self.d.rounded_rectangle([(x - 0.2 * s) * SS, (y - 1.0 * s) * SS, (x + 0.2 * s) * SS, (y + 0.4 * s) * SS],
                                     radius=0.2 * s * SS, fill=col)
            self.disc(x, y + 0.55 * s, 0.42 * s, col)
        elif kind in (11, 17):
            self.disc(x, y, 0.42 * s, col)
            for k in range(8):
                a = math.radians(k * 45.0)
                self.line((x + math.sin(a) * 0.65 * s, y - math.cos(a) * 0.65 * s),
                          (x + math.sin(a) * 0.98 * s, y - math.cos(a) * 0.98 * s), pen, col)
        elif kind == 12:
            P([(-1.0, 0.8), (-0.25, -0.8), (0.5, 0.8)])
            P([(0.1, 0.8), (0.55, -0.15), (1.0, 0.8)])
        elif kind == 13:
            self.d.rectangle([(x - 0.95 * s) * SS, (y - 0.62 * s) * SS, (x + 0.95 * s) * SS, (y + 0.62 * s) * SS], outline=col, width=SS)
            L([(-0.95, -0.62), (0.0, 0.15), (0.95, -0.62)])
        elif kind == 14:
            P([(-0.7, -1.0), (0.7, -1.0), (0.0, 0.0)])
            P([(-0.7, 1.0), (0.7, 1.0), (0.0, 0.0)])
        elif kind == 15:
            self.disc(x, y + 0.35 * s, 0.6 * s, col)
            P([(-0.56, 0.2), (0.56, 0.2), (0.0, -1.0)])
        elif kind == 16:
            L([(-1.0, -0.55), (0.55, -0.55)])
            L([(-1.0, 0.0), (1.0, 0.0)])
            L([(-1.0, 0.55), (0.35, 0.55)])
        elif kind == 18:
            L([(-0.6, 1.0), (-0.6, -1.0)])
            P([(-0.6, -1.0), (0.9, -0.55), (-0.6, -0.1)])

    def finish(self):
        img = self.img.resize((self.size, self.size), Image.LANCZOS)
        # The watch shows 64 colors: round every pixel to levels 0, 85, 170, 255.
        img = img.point(lambda v: ((v + 42) // 85) * 85)
        mask = Image.new("L", img.size, 0)
        ImageDraw.Draw(mask).ellipse([0, 0, self.size - 1, self.size - 1], fill=255)
        out = Image.new("RGB", img.size, (24, 24, 28))
        out.paste(img, (0, 0), mask)
        return out


DEFAULT = {"slots": [9, 0, 2, 0, 3, 0, 1, 0], "FieldDodge": 0, "FieldColor": 0, "FieldStyle": 0, "SecondHand": 1}

SHOTS = [
    # (file, size, time, awake, settings changes, label)
    ("fenix7_1008", 260, (10, 8, 20), False, {}, "Fenix 7, 10:08"),
    ("fenix7_0959_45", 260, (9, 59, 45), True, {}, "9:59:45, fields fade"),
    ("fenix7_1000", 260, (10, 0, 0), True, {}, "10:00:00, hands meet"),
    ("fenix7_1415_white", 260, (14, 15, 30), True,
     {"slots": [9, 4, 2, 6, 3, 15, 1, 10], "FieldColor": 1}, "14:15, eight fields, white"),
    ("fenix7s_2137_red", 240, (21, 37, 0), False,
     {"slots": [11, 0, 2, 0, 4, 0, 1, 0], "FieldColor": 2}, "Fenix 7S, 21:37, hour red"),
    ("fenix7x_0642_hide", 280, (6, 42, 10), False,
     {"slots": [9, 0, 2, 0, 3, 0, 1, 0], "FieldDodge": 1, "FieldStyle": 1}, "Fenix 7X, 6:42, hide, plain"),
]


def main():
    ok = check_math()
    if "--check" in sys.argv:
        sys.exit(0 if ok else 1)
    out_dir = os.path.join(ROOT, "screenshots", "preview")
    os.makedirs(out_dir, exist_ok=True)
    tiles = []
    for name, size, t, awake, changes, label in SHOTS:
        settings = dict(DEFAULT, **changes)
        img = Face(size, settings).draw(*t, awake)
        img.save(os.path.join(out_dir, name + ".png"))
        tiles.append((img, label))

    scale, pad, label_h = 2, 24, 40
    cell = 280 * scale
    sheet = Image.new("RGB", (3 * cell + 4 * pad, 2 * (cell + label_h) + 3 * pad), (24, 24, 28))
    dr = ImageDraw.Draw(sheet)
    try:
        lf = ImageFont.truetype("DejaVuSans.ttf", 22)
    except OSError:
        lf = ImageFont.load_default()
    for k, (img, label) in enumerate(tiles):
        col, row = k % 3, k // 3
        big = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
        x0 = pad + col * (cell + pad) + (cell - big.width) // 2
        y0 = pad + row * (cell + label_h + pad) + (cell - big.height) // 2
        sheet.paste(big, (x0, y0))
        dr.text((pad + col * (cell + pad) + cell / 2, pad + row * (cell + label_h + pad) + cell + 22),
                label, fill=(200, 200, 200), font=lf, anchor="mm")
    sheet.save(os.path.join(ROOT, "screenshots", "preview-sheet.png"))
    print("wrote screenshots/preview-sheet.png and", len(tiles), "renders")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
