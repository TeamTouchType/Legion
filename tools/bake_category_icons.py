"""Bake the owner's category icons into the game (owner, 8 Dec 2026).

Reads <source>/<name>.png (unit, basic, spell, trap, power, fusion, arcane, spirit; any size) and writes
legion/assets/art/card_parts/category/<cat>.png ("basic" -> basic_unit.png): every icon trimmed to what it
draws (alpha above ALPHA_CUT; fainter pixels are cleared), scaled to GLYPH_H px tall (or to the full SIDE width
when it would be wider than the square at that height) and centred on a transparent SIDE x SIDE square, so every
category icon is the same height wherever it shows (owner, 8 Dec 2026: scaled by the longer side, the wide icons
came out too small next to the units).

Usage (needs Pillow; tools/card-art-studio/.venv has it):
  tools/card-art-studio/.venv/bin/python -I tools/bake_category_icons.py ~/Pictures/legion/card-elements/category-icons
"""

import sys
if sys.argv[1:] in (["-h"], ["--help"]):   # help first: nothing runs and no library below is needed
    print(__doc__)
    sys.exit(0)
import os
import sys

from PIL import Image

SIDE = 256
GLYPH_H = 200           # every icon's height (78% of the square)
# Optical corrections (owner, 8 Dec 2026, later): most of the spell star's height is its thin points, so at the same
# height its body looked smaller than the other icons'; it is drawn this many times taller.
OPTICAL = {"spell": 1.28}
# Stroke thickening (texture px at SIDE, after scaling) for icons whose thin lines fade at small sizes (the spell
# star's points and ring; owner: still "definitely smaller than the swords" at 1.25).
THICKEN = {"spell": 4}
ALPHA_CUT = 8           # alpha at or below this is background haze, cleared
NAMES = {"unit": "unit", "basic": "basic_unit", "spell": "spell", "trap": "trap", "power": "power",
         "fusion": "fusion", "arcane": "arcane", "spirit": "spirit"}
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "legion", "assets", "art", "card_parts", "category")


def thicken(im, px):
    """`im` with its strokes grown by `px` px on every side: a max filter on the premultiplied colour, so the
    grown edge keeps the stroke's own colour."""
    from PIL import ImageFilter, ImageChops
    r, g, b, a = im.split()
    pm = [ImageChops.multiply(c, a) for c in (r, g, b)]
    size = 2 * px + 1
    grown = [c.filter(ImageFilter.MaxFilter(size)) for c in pm + [a]]
    ga = grown[3]
    # Un-premultiply: colour / alpha where alpha > 0.
    def unpm(cv, av):
        return Image.frombytes("L", cv.size, bytes(min(255, (x * 255) // y) if y else 0 for x, y in zip(cv.tobytes(), av.tobytes())))
    return Image.merge("RGBA", [unpm(c, ga) for c in grown[:3]] + [ga])


def bake(src_path, out_path, optical=1.0, grow=0):
    im = Image.open(src_path).convert("RGBA")
    a = im.getchannel("A").point(lambda v: 0 if v <= ALPHA_CUT else v)
    im.putalpha(a)
    bb = a.getbbox()
    if bb is None:
        raise SystemExit("%s draws nothing" % src_path)
    im = im.crop(bb)
    k = GLYPH_H * optical / im.height
    k = min(k, SIDE / im.width, SIDE / im.height)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    if grow > 0:
        pad = Image.new("RGBA", (im.width + 2 * grow, im.height + 2 * grow), (0, 0, 0, 0))
        pad.alpha_composite(im, (grow, grow))
        im = thicken(pad, grow).crop((grow, grow, grow + im.width, grow + im.height))
    out = Image.new("RGBA", (SIDE, SIDE), (0, 0, 0, 0))
    out.alpha_composite(im, ((SIDE - im.width) // 2, (SIDE - im.height) // 2))
    out.save(out_path, optimize=True)
    return im.size


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    src = os.path.expanduser(sys.argv[1])
    for name, cat in NAMES.items():
        p = os.path.join(src, name + ".png")
        if not os.path.exists(p):
            raise SystemExit("missing " + p)
    for name, cat in NAMES.items():
        size = bake(os.path.join(src, name + ".png"), os.path.join(OUT, cat + ".png"), OPTICAL.get(name, 1.0), THICKEN.get(name, 0))
        print("%-10s -> %s.png  glyph %dx%d" % (name, cat, size[0], size[1]))


if __name__ == "__main__":
    main()
