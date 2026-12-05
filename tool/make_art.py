"""Builds every image asset of Floe Post (DESIGN_LANGUAGE §7) except the icon.

Objects are rendered in 3D by tool/render3d/render.mjs (see there); this
script turns those raw passes into the shipped sprites and masks, and draws
the flat art (sea and aurora backgrounds, route postcards, logo) with Pillow.

Re-run from the project folder:
    node tool/render3d/render.mjs --deps <npm folder> --out <raw folder>
    python tool/make_art.py --raw <raw folder>

Sprite convention (for painters): 128 px per tile, tile centre at 50% across
and 72% down the image, so a 256 sprite is drawn two tiles wide and a 128
parcel one tile wide. Mask PNGs are white; their alpha holds coverage times a
little of the lighting, so a mask tinted with BlendMode.srcIn and drawn over
the sprite keeps soft shading.
"""
import argparse
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..'))
IMG = os.path.join(ROOT, 'assets', 'images')
FONT = os.path.join(ROOT, 'assets', 'fonts', 'AsapCondensed-Bold.ttf')


def hexrgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], dtype=np.float32)


P = {k: hexrgb(v) for k, v in {
    'paper': '#E9EFF0', 'paperShade': '#D3DEE1', 'ink': '#1E2E3C', 'inkSoft': '#4C6172',
    'sea': '#14304A', 'seaSwell': '#1C3F5E', 'iceTop': '#F3F8FA', 'iceSide': '#A9C7D4',
    'survey': '#E0662F', 'aurora': '#6FD3C1', 'plum': '#7A4877',
}.items()}


def down(path, size):
    """Loads a supersampled RGBA render and box-filters it to `size`
    with premultiplied alpha (no dark fringes)."""
    im = Image.open(path).convert('RGBA')
    return im.convert('RGBa').resize(size, Image.Resampling.BOX).convert('RGBA')


def edge_fade(im, px=None):
    """Fades alpha to zero at the border so a long cast shadow never ends in
    a hard cut. Only translucent (shadow) pixels are faded."""
    px = px or max(6, min(im.size) // 16)
    a = np.asarray(im, dtype=np.float32).copy()
    h, w = a.shape[:2]
    ry = np.clip(np.minimum(np.arange(h), h - 1 - np.arange(h)) / px, 0, 1)
    rx = np.clip(np.minimum(np.arange(w), w - 1 - np.arange(w)) / px, 0, 1)
    ramp = np.minimum.outer(ry, rx) ** 1.5
    shadow = a[..., 3] < 150  # shadows are translucent; solid objects are left alone
    a[..., 3] = np.where(shadow, a[..., 3] * ramp, a[..., 3])
    return Image.fromarray(a.round().astype(np.uint8), 'RGBA')


def save(im, *parts):
    path = os.path.join(IMG, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path, optimize=True)
    return path


def mask_from(base, id_path):
    """White mask: alpha = part coverage x (0.55 .. 0.95 by lighting)."""
    idim = Image.open(id_path).convert('RGBA')
    idim = idim.convert('RGBa').resize(base.size, Image.Resampling.BOX)
    cov = np.asarray(idim, dtype=np.float32)[..., 0] / 255.0  # premultiplied white = coverage
    rgb = np.asarray(base, dtype=np.float32)[..., :3]
    lum = rgb @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    sel = cov > 0.6
    ref = np.percentile(lum[sel], 95) if sel.any() else 255.0
    shade = np.clip(lum / max(ref, 1.0), 0, 1)
    alpha = cov * np.clip(0.55 + 0.4 * shade, 0, 0.95)
    out = np.zeros(base.size[::-1] + (4,), dtype=np.uint8)
    out[..., :3] = 255
    out[..., 3] = np.round(alpha * 255).astype(np.uint8)
    out[..., 3][out[..., 3] < 3] = 0
    return Image.fromarray(out, 'RGBA')


def sprites(raw):
    made = []
    for who in ('pip', 'juno'):
        for d in range(4):
            name = f'sled_{who}_{d}'
            base = edge_fade(down(os.path.join(raw, name + '.png'), (256, 256)))
            made.append(save(base, 'sprites', name + '.png'))
            for part in ('harness', 'paint', 'bag'):
                m = mask_from(base, os.path.join(raw, f'{name}__id_{part}.png'))
                made.append(save(m, 'sprites', f'sled_mask_{who}_{part}_{d}.png'))
    simple = [(f'igloo_{n}', (256, 256)) for n in (1, 2, 3)]
    simple += [(f'rock_{v}', (256, 256)) for v in 'abc']
    simple += [('block', (256, 256)), ('snow_mound', (256, 128))]
    simple += [(f'parcel_{n}', (128, 128)) for n in (1, 2, 3)]
    for name, size in simple:
        made.append(save(edge_fade(down(os.path.join(raw, name + '.png'), size)), 'sprites', name + '.png'))
    for a in range(8):
        name = f'pip_turntable_{a}'
        base = edge_fade(down(os.path.join(raw, name + '.png'), (512, 512)))
        made.append(save(base, 'sprites', name + '.png'))
        for part in ('harness', 'paint', 'bag'):
            m = mask_from(base, os.path.join(raw, f'{name}__id_{part}.png'))
            made.append(save(m, 'sprites', f'pip_turntable_mask_{part}_{a}.png'))
    return made


# ---------- flat art ----------
def dither(h, w, seed):
    return np.random.default_rng(seed).uniform(-0.6, 0.6, (h, w, 1)).astype(np.float32)


def sea_field(w, h, seed=3):
    """Deep sea: seaSwell where the water is lit near the middle, falling off
    to sea at the edges and the bottom, with soft swell bands."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    nx, ny = (x - w * 0.5) / w, (y - h * 0.42) / h
    light = np.clip(1.0 - np.sqrt(nx * nx * 1.6 + ny * ny * 1.1) * 1.7, 0, 1) ** 1.4
    rng = np.random.default_rng(seed)
    bands = np.zeros_like(x)
    for k in range(7):
        ph, f, amp = rng.uniform(0, 6.28), rng.uniform(5, 9), rng.uniform(0.25, 0.5)
        yy = h * (0.08 + 0.13 * k) + 18 * np.sin(x / w * f + ph)
        bands += amp * np.exp(-((y - yy) / (h * 0.012)) ** 2)
    t = np.clip(light * 0.85 + bands * 0.35, 0, 1)[..., None]
    return P['sea'] * (1 - t) + P['seaSwell'] * t


def make_sea():
    w, h = 1080, 1920
    rgb = sea_field(w, h) + dither(h, w, 1)
    return save(Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), 'RGB'), 'bg', 'sea.png')


def aurora_field(w, h, seed=5):
    """Night sea under an aurora: the curtains are real light, so they get a
    gradient (bright lower hem, rays fading upward); the sea reflects a
    faint, broken band of it."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = x / w
    base = sea_field(w, h, seed) * 0.5 + P['ink'] * 0.5
    rng = np.random.default_rng(seed)

    def wobble(n, amp):
        out = np.zeros_like(u)
        for k in range(n):
            f, ph = rng.uniform(2, 9) * (k + 1) ** 0.6, rng.uniform(0, 6.28)
            out += np.sin(u * f + ph) / (k + 1)
        return out * amp

    def rays():
        r = np.zeros_like(u)
        for k in range(5):
            f, ph = rng.uniform(25, 90), rng.uniform(0, 6.28)
            r += np.sin(u * f + ph + 0.8 * np.sin(u * 4 + k)) ** 2 / 5
        return 0.55 + 0.45 * r

    glow = np.zeros_like(u)
    for hem, height, strength in ((0.24, 0.13, 0.75), (0.15, 0.08, 0.4)):
        cy = h * hem + h * wobble(3, 0.025)
        d = (y - cy) / (h * height)  # negative above the hem
        curtain = np.where(d < 0, np.exp(d * 2.2), np.exp(-(d * 9) ** 2))
        glow += curtain * rays() * strength * (0.6 + 0.4 * np.sin(u * 3.1 + hem * 20) ** 2)
    top = np.exp(-((y - h * 0.06) / (h * 0.08)) ** 2) * 0.28
    refl_y = h * 0.6 + h * wobble(2, 0.01)
    refl = np.exp(-((y - refl_y) / (h * 0.025)) ** 2) * rays() * 0.16
    a = np.clip(glow * 0.7 + refl, 0, 0.85)[..., None]
    p = top[..., None]
    rgb = base * (1 - p) + P['plum'] * p
    return rgb * (1 - a) + P['aurora'] * a


def make_aurora():
    w, h = 1080, 1920
    rgb = aurora_field(w, h) + dither(h, w, 2)
    return save(Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), 'RGB'), 'bg', 'aurora.png')


def make_routes(raw):
    made = []
    for n in range(1, 6):
        if n == 5:
            field = aurora_field(1080, 1920)[200:1280]
        else:
            field = sea_field(1080, 1080, seed=10 + n)
        bg = Image.fromarray(np.clip(field + dither(1080, 1080, n), 0, 255).astype(np.uint8), 'RGB').convert('RGBA')
        art = down(os.path.join(raw, f'route_{n}.png'), (1080, 1080))
        bg.alpha_composite(art)
        made.append(save(bg.convert('RGB'), 'ui', f'route_{n}.png'))
    return made


def make_logo():
    W, H = 1200, 600
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ink = tuple(int(v) for v in P['ink'])
    font = ImageFont.truetype(FONT, 230)
    text = 'FLOE POST'
    track = int(230 * 0.04)
    widths = [d.textlength(ch, font=font) for ch in text]
    total = sum(widths) + track * (len(text) - 1)
    x = (W - total) / 2
    top = 10
    for ch, cw in zip(text, widths):
        d.text((x, top), ch, font=font, fill=ink)
        x += cw + track
    # ice slab with the Kennel view of Pip's team on it, under the wordmark
    slab_y = 520
    x0, x1 = W * 0.5 - 380, W * 0.5 + 380
    side = tuple(int(v) for v in P['iceSide'])
    topc = tuple(int(v) for v in P['iceTop'])
    d.polygon([(x0 + 6, slab_y), (x1 - 6, slab_y), (x1 - 26, slab_y + 56), (x0 + 26, slab_y + 56)], fill=side)
    d.rounded_rectangle([x0, slab_y - 34, x1, slab_y + 10], radius=14, fill=topc, outline=side, width=3)
    team = Image.open(os.path.join(IMG, 'sprites', 'pip_turntable_1.png')).convert('RGBA')
    team = team.crop(team.getbbox())
    k = 520 / team.width
    team = team.convert('RGBa').resize((520, round(team.height * k)), Image.Resampling.LANCZOS).convert('RGBA')
    im.alpha_composite(team, (int(W * 0.5 - 260), slab_y - team.height + 22))
    return save(im, 'logo.png')


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--raw', required=True, help='folder written by tool/render3d/render.mjs')
    args = ap.parse_args()
    files = sprites(args.raw)
    files += [make_sea(), make_aurora()]
    files += make_routes(args.raw)
    files.append(make_logo())
    print(f'wrote {len(files)} images')
