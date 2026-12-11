"""Renders the JSON drawing commands from `preview draw` into a PNG.

Usage: python3 render.py commands.jsonl out.png W H --round --color --scale 3

Approximates a Pebble screen: draws at 4x, scales down, then reduces to Pebble's
64-color palette (or black and white). The numerals use the same bundled
Inter font as the watch; Gothic (Pebble's system font) is approximated with DejaVu Sans Bold.
"""
import argparse
import json
import os

from PIL import Image, ImageDraw, ImageFont

SS = 4  # supersampling factor
FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
FONT_PX = {'GOTHIC_14_BOLD': 14, 'GOTHIC_18_BOLD': 18, 'GOTHIC_24_BOLD': 24, 'GOTHIC_28_BOLD': 28}
INTER = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'resources', 'fonts',
                     'Inter-SemiBold-digits.ttf')


def render(cmds, w, h, round_, color, scale):
    img = Image.new('RGB', (w * SS, h * SS), 'black')
    d = ImageDraw.Draw(img)
    stroke, fill, text_color, width = (255, 255, 255), (255, 255, 255), (255, 255, 255), 1
    S = lambda v: v * SS + SS // 2  # pixel center in supersampled space

    for c in cmds:
        op = c['op']
        if op == 'stroke':
            stroke = tuple(c['rgb'])
        elif op == 'fill':
            fill = tuple(c['rgb'])
        elif op == 'text_color':
            text_color = tuple(c['rgb'])
        elif op == 'width':
            width = c['w']
        elif op == 'fill_rect':
            x, y, rw, rh = c['r']
            d.rectangle([x * SS, y * SS, (x + rw) * SS - 1, (y + rh) * SS - 1], fill=fill)
        elif op == 'line':
            (ax, ay), (bx, by) = c['a'], c['b']
            lw = width * SS
            d.line([S(ax), S(ay), S(bx), S(by)], fill=stroke, width=lw)
            if width > 1:  # Pebble's thick lines have round ends
                for px, py in ((ax, ay), (bx, by)):
                    r = lw / 2
                    d.ellipse([S(px) - r, S(py) - r, S(px) + r, S(py) + r], fill=stroke)
        elif op == 'circle':
            (cx, cy), r = c['c'], c['r']
            d.ellipse([S(cx) - r * SS, S(cy) - r * SS, S(cx) + r * SS, S(cy) + r * SS],
                      outline=stroke, width=max(1, width) * SS)
        elif op == 'disc':
            (cx, cy), r = c['c'], c['r']
            r = (r + 0.5) * SS
            d.ellipse([S(cx) - r, S(cy) - r, S(cx) + r, S(cy) + r], fill=fill)
        elif op == 'poly':
            d.polygon([(S(px), S(py)) for px, py in c['pts']], fill=fill)
        elif op == 'text' and c['font'].startswith('INTER_'):
            # Bundled font: digits centered 0.6 of the size below the box top (see face.c).
            x, y, bw, _ = c['r']
            px = int(c['font'][6:])
            font = ImageFont.truetype(INTER, px * SS)
            d.text(((x + bw / 2) * SS, (y + px * 0.6) * SS + SS / 2), c['s'], fill=text_color, font=font,
                   anchor='mm')
        elif op == 'text':
            x, y, bw, _ = c['r']
            px = FONT_PX[c['font']]
            cap = px * 0.6                       # assumed digit height on Pebble
            font = ImageFont.truetype(FONT, int(round(cap / 0.73 * SS)))
            cx = (x + bw / 2) * SS
            baseline = (y + px * 5 / 8 + cap / 2) * SS
            d.text((cx, baseline), c['s'], fill=text_color, font=font, anchor='ms')

    img = img.resize((w, h), Image.LANCZOS)
    if round_:
        mask = Image.new('L', (w, h), 0)
        ImageDraw.Draw(mask).ellipse([0, 0, w - 1, h - 1], fill=255)
        img = Image.composite(img, Image.new('RGB', (w, h), 'black'), mask)
    if color:
        q = lambda v: min(3, (v + 42) // 85) * 85
        img = img.point(q)
    else:
        img = img.convert('L').point(lambda v: 255 if v >= 128 else 0).convert('RGB')
    if scale > 1:
        img = img.resize((w * scale, h * scale), Image.NEAREST)
    return img


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('commands')
    ap.add_argument('out')
    ap.add_argument('w', type=int)
    ap.add_argument('h', type=int)
    ap.add_argument('--round', action='store_true')
    ap.add_argument('--color', action='store_true')
    ap.add_argument('--scale', type=int, default=3)
    a = ap.parse_args()
    with open(a.commands) as f:
        cmds = [json.loads(line) for line in f if line.strip()]
    render(cmds, a.w, a.h, a.round, a.color, a.scale).save(a.out)


if __name__ == '__main__':
    main()
