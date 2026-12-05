"""Launcher icon for Floe Post (DESIGN_LANGUAGE §9).

Background sea #14304A; foreground: one tilted ice slab with the
survey-orange sled, Pip and a small white parcel (rendered by
tool/render3d from the same models as the sprites, job `icon_fg`) inside a
soft radial glow.

Re-run from the project folder:
    node tool/render3d/render.mjs --deps <npm folder> --out <raw folder> --only icon
    python tool/make_store_art.py --raw <raw folder>
    dart run flutter_launcher_icons
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..'))
OUT = os.path.join(ROOT, 'assets', 'icon')
SEA = (0x14, 0x30, 0x4A)
GLOW = np.array([0xA9, 0xC7, 0xD4], dtype=np.float32)  # iceSide light


def glow_layer(size, strength=0.42, radius=0.40):
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    r = np.hypot(x - size / 2, y - size * 0.52) / size
    a = strength * np.clip(1 - r / radius, 0, 1) ** 2.2
    out = np.zeros((size, size, 4), dtype=np.uint8)
    out[..., :3] = GLOW.astype(np.uint8)
    out[..., 3] = np.round(a * 255).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')


PAPER = (0xE9, 0xEF, 0xF0)
GRID = (0xD3, 0xDE, 0xE1)
INK = (0x1E, 0x2E, 0x3C)


def store_kit():
    """store/icon-512.png and store/feature-graphic.png (1024x500)."""
    out = os.path.join(ROOT, 'store')
    os.makedirs(out, exist_ok=True)
    icon = Image.open(os.path.join(OUT, 'app_icon.png')).convert('RGB')
    icon.resize((512, 512), Image.Resampling.LANCZOS).save(os.path.join(out, 'icon-512.png'), optimize=True)

    W, H = 1024, 500
    fg = Image.new('RGBA', (W, H), PAPER + (255,))
    d = ImageDraw.Draw(fg)
    for x in range(0, W, 40):  # chart grid
        d.line([(x, 0), (x, H)], fill=GRID, width=1)
    for y in range(10, H, 40):
        d.line([(0, y), (W, y)], fill=GRID, width=1)
    # route art in a dial circle on the right, a sea ring around it
    cx, cy, r = 770, 250, 205
    d.ellipse([cx - r - 14, cy - r - 14, cx + r + 14, cy + r + 14], fill=SEA)
    art = Image.open(os.path.join(ROOT, 'assets', 'images', 'ui', 'route_3.png')).convert('RGBA')
    k = (2 * r) / (art.width * 0.8)
    art = art.resize((round(art.width * k), round(art.height * k)), Image.Resampling.LANCZOS)
    m = (art.width - 2 * r) // 2
    art = art.crop((m, m, m + 2 * r, m + 2 * r))
    mask = Image.new('L', (2 * r, 2 * r), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, 2 * r - 1, 2 * r - 1], fill=255)
    fg.paste(art, (cx - r, cy - r), mask)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=INK, width=4)
    # logo lockup on the left
    logo = Image.open(os.path.join(ROOT, 'assets', 'images', 'logo.png')).convert('RGBA')
    logo = logo.crop(logo.getbbox())
    k = 500 / logo.width
    logo = logo.resize((round(logo.width * k), round(logo.height * k)), Image.Resampling.LANCZOS)
    fg.alpha_composite(logo, (40, (H - logo.height) // 2))
    fg.convert('RGB').save(os.path.join(out, 'feature-graphic.png'), optimize=True)
    print('wrote store/icon-512.png and store/feature-graphic.png')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--raw')
    ap.add_argument('--store', action='store_true')
    args = ap.parse_args()
    if args.store:
        return store_kit()
    if not args.raw:
        ap.error('--raw is required unless --store')
    S = 1024
    render = Image.open(os.path.join(args.raw, 'icon_fg.png')).convert('RGBA')
    art = render.crop(render.getbbox())  # fit the real content, centred

    def fitted(frac):
        k = frac * S / max(art.width, art.height)
        im = art.convert('RGBa').resize((round(art.width * k), round(art.height * k)), Image.Resampling.LANCZOS)
        return im.convert('RGBA')

    os.makedirs(OUT, exist_ok=True)
    # adaptive foreground: art inside the 66% safe circle, on transparency
    fg = glow_layer(S)
    small = fitted(0.64)
    fg.alpha_composite(small, ((S - small.width) // 2, (S - small.height) // 2 + 10))
    fg.save(os.path.join(OUT, 'app_icon_foreground.png'), optimize=True)

    # full icon: sea, glow, art large so it reads at 48 px
    full = Image.new('RGBA', (S, S), SEA + (255,))
    full.alpha_composite(glow_layer(S, 0.5, 0.5))
    big = fitted(0.9)
    full.alpha_composite(big, ((S - big.width) // 2, (S - big.height) // 2 + 14))
    full.convert('RGB').save(os.path.join(OUT, 'app_icon.png'), optimize=True)
    print('wrote assets/icon/app_icon.png and app_icon_foreground.png')


if __name__ == '__main__':
    main()
