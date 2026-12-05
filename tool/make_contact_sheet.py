"""Renders docs/art_contact_sheet.png: every image asset on paper (#E9EFF0)
and on sea (#14304A), the sled and turntable masks tinted with non-default
Kennel colours (to check sprite/mask alignment), a 40 px read test of the
teams, the backgrounds, route art, logo and icon.

Run from the project folder after make_art.py and make_store_art.py:
    python tool/make_contact_sheet.py
"""
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..'))
SPR = os.path.join(ROOT, 'assets', 'images', 'sprites')
PAPER, SEA, INK, ICE = (0xE9, 0xEF, 0xF0), (0x14, 0x30, 0x4A), (0x1E, 0x2E, 0x3C), (0xF3, 0xF8, 0xFA)
FONT = ImageFont.truetype(os.path.join(ROOT, 'assets', 'fonts', 'AsapCondensed-Medium.ttf'), 18)
HEAD = ImageFont.truetype(os.path.join(ROOT, 'assets', 'fonts', 'AsapCondensed-Bold.ttf'), 30)
# Kennel tints that are not the defaults (lib/state/kennel_catalog.dart)
TINT = {'harness': (0x2E, 0x6F, 0xA3), 'paint': (0x7A, 0x48, 0x77), 'bag': (0xB9, 0x8A, 0x1F)}

W = 2400


def load(name):
    return Image.open(os.path.join(SPR, name + '.png')).convert('RGBA')


def tinted(base, masks):
    out = base.copy()
    for part, m in masks.items():
        layer = Image.new('RGBA', m.size, TINT[part] + (0,))
        layer.putalpha(m.getchannel('A'))
        out.alpha_composite(layer)
    return out


class Sheet:
    def __init__(self):
        self.rows = []

    def row(self, title, items, cell):
        """items: list of (label, image). Drawn twice: paper strip, sea strip."""
        self.rows.append((title, items, cell))

    def render(self):
        pad, lab = 14, 26
        heights = []
        for title, items, cell in self.rows:
            per = max(1, (W - pad) // (cell[0] + pad))
            lines = (len(items) + per - 1) // per
            heights.append(44 + lines * 2 * (cell[1] + lab + pad))
        im = Image.new('RGB', (W, sum(heights) + pad), PAPER)
        d = ImageDraw.Draw(im)
        y = pad
        for (title, items, cell), h in zip(self.rows, heights):
            d.text((pad, y), title, font=HEAD, fill=INK)
            y += 44
            per = max(1, (W - pad) // (cell[0] + pad))
            for start in range(0, len(items), per):
                chunk = items[start:start + per]
                for bg, fg in ((PAPER, INK), (SEA, ICE)):
                    d.rectangle([0, y, W, y + cell[1] + lab + pad], fill=bg)
                    x = pad
                    for label, img in chunk:
                        pic = img.copy()
                        pic.thumbnail(cell, Image.Resampling.LANCZOS)
                        tile = Image.new('RGBA', pic.size, bg + (255,))
                        tile.alpha_composite(pic)
                        im.paste(tile.convert('RGB'), (x + (cell[0] - pic.width) // 2, y + 4))
                        d.text((x, y + cell[1] + 6), label, font=FONT, fill=fg)
                        x += cell[0] + pad
                    y += cell[1] + lab + pad
        return im


def main():
    s = Sheet()
    teams = []
    for who in ('pip', 'juno'):
        for dd in range(4):
            teams.append((f'sled_{who}_{dd}', load(f'sled_{who}_{dd}')))
    s.row('Teams (256): Pip and Juno, directions 0 up · 1 right · 2 down · 3 left', teams, (256, 256))
    masks = []
    for who in ('pip', 'juno'):
        for dd in range(4):
            m = {p: load(f'sled_mask_{who}_{p}_{dd}') for p in TINT}
            masks.append((f'{who}_{dd} tinted', tinted(load(f'sled_{who}_{dd}'), m)))
    s.row('Masks check: harness Fjord Blue, paint Plum, bag Ochre over the sprite', masks, (256, 256))
    raw = []
    for who in ('pip', 'juno'):
        for p in TINT:
            raw.append((f'mask {who} {p} 1', load(f'sled_mask_{who}_{p}_1')))
    s.row('Mask files (white on transparency), direction 1', raw, (256, 256))
    small = [(f'{n} @88', load(n).resize((88, 88), Image.Resampling.LANCZOS))
             for n in ('sled_pip_1', 'sled_pip_2', 'sled_juno_3', 'sled_juno_0', 'igloo_1', 'igloo_2', 'igloo_3', 'rock_a', 'block')]
    small += [(f'parcel_{n} @44', load(f'parcel_{n}').resize((44, 44), Image.Resampling.LANCZOS)) for n in (1, 2, 3)]
    s.row('At game size (2-tile sprites at 88 px: tile 44 px, dog about 40 px long)', small, (100, 100))
    objs = [(f'igloo_{n}', load(f'igloo_{n}')) for n in (1, 2, 3)]
    objs += [(f'rock_{v}', load(f'rock_{v}')) for v in 'abc'] + [('block', load('block'))]
    s.row('Igloos, rocks, ice block (256)', objs, (256, 256))
    s.row('Parcels (128), snow mound (256×128)',
          [(f'parcel_{n}', load(f'parcel_{n}')) for n in (1, 2, 3)] + [('snow_mound', load('snow_mound'))], (256, 128))
    tt = [(f'pip_turntable_{a}', load(f'pip_turntable_{a}')) for a in range(8)]
    s.row('Kennel turntable (512), 8 angles', tt, (280, 280))
    ttm = [(f'angle {a} tinted', tinted(load(f'pip_turntable_{a}'), {p: load(f'pip_turntable_mask_{p}_{a}') for p in TINT}))
           for a in range(0, 8, 2)]
    s.row('Turntable masks check (same tints)', ttm, (280, 280))
    img = os.path.join(ROOT, 'assets', 'images')
    routes = [(f'route_{n}', Image.open(os.path.join(img, 'ui', f'route_{n}.png')).convert('RGBA')) for n in range(1, 6)]
    s.row('Route art (1080, shown at 440)', routes, (440, 440))
    misc = [('sea.png', Image.open(os.path.join(img, 'bg', 'sea.png')).convert('RGBA')),
            ('aurora.png', Image.open(os.path.join(img, 'bg', 'aurora.png')).convert('RGBA')),
            ('logo.png', Image.open(os.path.join(img, 'logo.png')).convert('RGBA')),
            ('app_icon', Image.open(os.path.join(ROOT, 'assets', 'icon', 'app_icon.png')).convert('RGBA')),
            ('icon foreground', Image.open(os.path.join(ROOT, 'assets', 'icon', 'app_icon_foreground.png')).convert('RGBA'))]
    s.row('Backgrounds (1080×1920), logo (1200×600), launcher icon', misc, (420, 420))
    icons = [(f'icon {k}', Image.open(os.path.join(ROOT, 'assets', 'icon', 'app_icon.png')).convert('RGBA').resize((k, k), Image.Resampling.LANCZOS)) for k in (48, 72, 96)]
    s.row('Icon at launcher sizes', icons, (100, 100))
    out = os.path.join(ROOT, 'docs', 'art_contact_sheet.png')
    s.render().save(out, optimize=True)
    print('wrote', out)


if __name__ == '__main__':
    main()
