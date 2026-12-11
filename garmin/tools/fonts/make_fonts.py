#!/usr/bin/env python3
"""Make the Connect IQ bitmap fonts (BMFont text .fnt + .png) from Inter SemiBold.

Each font's line height is exactly the cap height of its glyphs, so drawing with
TEXT_JUSTIFY_VCENTER centers the digits themselves, not the digits plus empty
descender space. Run from garmin/: python3 tools/fonts/make_fonts.py
"""
import os
from PIL import Image, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
TTF = os.path.join(HERE, "Inter-SemiBold-subset.ttf")
ROOT = os.path.dirname(os.path.dirname(HERE))

DIGITS = "0123456789"
VALUE = "0123456789.:%-k°"
TINY = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"

# Font em sizes in px for each screen. resources/ holds the 260x260 set; the other
# sizes override it. Numeral tiers follow the spec's scale (see source/ClockMath.mc).
SCREENS = {
    "resources": {"NumS": 15, "NumM": 20, "NumL": 26, "NumXL": 34, "Value": 19, "Tiny": 13},
    "resources-round-240x240": {"NumS": 14, "NumM": 18, "NumL": 24, "NumXL": 31, "Value": 17, "Tiny": 12},
    "resources-round-280x280": {"NumS": 16, "NumM": 22, "NumL": 28, "NumXL": 37, "Value": 20, "Tiny": 14},
}
CHARSETS = {"NumS": DIGITS, "NumM": DIGITS, "NumL": DIGITS, "NumXL": DIGITS, "Value": VALUE, "Tiny": TINY}


def make_font(name, size, chars, out_dir):
    font = ImageFont.truetype(TTF, size)
    # Glyph boxes relative to the baseline (anchor 'ls').
    boxes = {ch: font.getbbox(ch, anchor="ls") for ch in chars}
    cap_top = min(b[1] for b in boxes.values())          # negative: above baseline
    bottom = max(0, max(b[3] for b in boxes.values()))    # descent below baseline, if any
    line_h = bottom - cap_top
    base = -cap_top

    pad = 2
    x = pad
    placed = []
    for ch in chars:
        l, t, r, b = boxes[ch]
        w, h = max(1, r - l), max(1, b - t)
        placed.append((ch, x, w, h, l, t))
        x += w + pad
    page_w = 1
    while page_w < x:
        page_w *= 2
    page_h = 1
    while page_h < line_h + 2 * pad:
        page_h *= 2

    cov = Image.new("L", (page_w, page_h), 0)
    lines = []
    for ch, gx, w, h, l, t in placed:
        glyph = Image.new("L", (w, h), 0)
        from PIL import ImageDraw
        ImageDraw.Draw(glyph).text((-l, -t), ch, font=font, fill=255, anchor="ls")
        cov.paste(glyph, (gx, pad))
        adv = round(font.getlength(ch))
        lines.append(
            f"char id={ord(ch)} x={gx} y={pad} width={w} height={h} xoffset={l} "
            f"yoffset={t - cap_top} xadvance={adv} page=0 chnl=15"
        )
    # White glyphs on an opaque black page: Connect IQ anti-aliases custom fonts from a
    # black background, and renders a transparent one with jagged edges.
    page = Image.merge("RGB", (cov, cov, cov))
    png = f"{name.lower()}.png"
    page.save(os.path.join(out_dir, png))
    with open(os.path.join(out_dir, f"{name.lower()}.fnt"), "w") as f:
        f.write(f'info face="Inter SemiBold" size={size} bold=0 italic=0 charset="" unicode=1 '
                f"stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing={pad},{pad}\n")
        f.write(f"common lineHeight={line_h} base={base} scaleW={page_w} scaleH={page_h} pages=1 packed=0\n")
        f.write(f'page id=0 file="{png}"\n')
        f.write(f"chars count={len(chars)}\n")
        f.write("\n".join(lines) + "\n")


def main():
    for folder, sizes in SCREENS.items():
        out = os.path.join(ROOT, folder, "fonts")
        os.makedirs(out, exist_ok=True)
        xml = ["<fonts>"]
        for name, size in sizes.items():
            make_font(name, size, CHARSETS[name], out)
            xml.append(f'    <font id="{name}" filename="{name.lower()}.fnt" antialias="true"/>')
        xml.append("</fonts>")
        with open(os.path.join(out, "fonts.xml"), "w") as f:
            f.write("\n".join(xml) + "\n")
        print("wrote", out)


if __name__ == "__main__":
    main()
