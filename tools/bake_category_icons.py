"""Bake the owner's category icons into the game (owner, 8 Dec 2026).

Reads <source>/<name>.png (unit, basic, spell, trap, power, fusion, arcane, spirit; any size) and writes
legion/assets/art/card_parts/category/<cat>.png ("basic" -> basic_unit.png): every icon trimmed to what it
draws (alpha above ALPHA_CUT; fainter pixels are cleared), scaled so its longer side is GLYPH_PX and
centred on a transparent SIDE x SIDE square, so every category icon is the same size wherever it shows.

Usage (needs Pillow; tools/card-art-studio/.venv has it):
  tools/card-art-studio/.venv/bin/python -I tools/bake_category_icons.py ~/Pictures/legion/card-elements/category-icons
"""
import os
import sys

from PIL import Image

SIDE = 256
GLYPH_PX = 208          # the icon's longer side (81% of the square; the old line icons spanned 72-79%)
ALPHA_CUT = 8           # alpha at or below this is background haze, cleared
NAMES = {"unit": "unit", "basic": "basic_unit", "spell": "spell", "trap": "trap", "power": "power",
         "fusion": "fusion", "arcane": "arcane", "spirit": "spirit"}
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "legion", "assets", "art", "card_parts", "category")


def bake(src_path, out_path):
    im = Image.open(src_path).convert("RGBA")
    a = im.getchannel("A").point(lambda v: 0 if v <= ALPHA_CUT else v)
    im.putalpha(a)
    bb = a.getbbox()
    if bb is None:
        raise SystemExit("%s draws nothing" % src_path)
    im = im.crop(bb)
    k = GLYPH_PX / max(im.size)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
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
        size = bake(os.path.join(src, name + ".png"), os.path.join(OUT, cat + ".png"))
        print("%-10s -> %s.png  glyph %dx%d" % (name, cat, size[0], size[1]))


if __name__ == "__main__":
    main()
