"""Builds the Gilt card-part textures (UI redesign, owner 5 Dec 2026) from the owner's card-elements.

Run:  uv run --no-project --with pillow --with numpy python -I tools/card_parts/build_card_parts.py \
          [--src ~/Pictures/legion/card-elements] [--pennant <crimson pennant png>] [--override <dir>] \
          [--only border,name_bg,...]
`--only` rebuilds just the named parts (and their tinted variants), leaving every other file as it is.
`--retint` re-tints the category variants from the base parts already in the output folder (border.png,
name_bg.png, category_line.png) without rebuilding those bases. The shipped bases are the design's exact crops
(built with `--override`), so a colour change (owner, 7 Dec 2026, G9: Fusion purple, Arcane blue) re-tints
them rather than re-cropping the sources. 7 Dec 2026 build:
    build_card_parts.py --retint --only cost_gem_arcane,pennant,race,type
8 Dec 2026 build (Power / Arcane swap; `tints` names no part, so only the tinted variants are written):
    build_card_parts.py --retint --only tints

Writes legion/assets/art/card_parts/:
- trimmed parts (alpha bounding box): border, name_bg, category_line, cost_gem, cost_gem_fusion,
  cost_gem_spirit, cost_gem_arcane (the grey stone rune, owner 7 Dec 2026, O20), atk_badge, def_badge,
  type_ring, pennant and pennant_plain (both the owner's grey race pennant: owner, 7 Dec 2026, O22 "the race
  pennant on cards is grey, not red"; `--pennant` still overrides pennant.png with another cloth);
- tinted variants of the parts that follow the card category (border, name_bg, category_line):
  <part>_<category>.png for spell, trap, power, fusion, arcane, spirit (units/basics stay gold);
- race/<race>.png and type/<type>.png icons, cleaned (clean_icon: the near-invisible haze and stray specks
  some sources carry are cleared, so the trim frames the glyph itself: O21, the Warrior helmet sat ~10% left
  of centre because specks widened its box), trimmed and fitted centred into a square.

The border's gilt line is thickened by BORDER_GROW texture px (owner, 6 Dec 2026: "coloured borders slightly
thicker"; ~1.5x the line's coverage, so ~1.5x its visible weight at every card size) before it is tinted.

The tint is a gradient map applied only to warm, saturated (gold) pixels, so the dark band of the
name banner stays dark while its gold lines take the category colour.
"""
from __future__ import annotations

import argparse
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "legion", "assets", "art", "card_parts")

# Owner, 5 Dec 2026: Spell green, Trap red, Spirit white; owner, 7 Dec 2026 (G9): Fusion purple; owner,
# 8 Dec 2026: Power dark blue and Arcane light blue (the two swapped). Values are Gilt.CATEGORY_COLORS (UIStyle's lifted for thin gilt
# lines: a 1 px line in the darker UIStyle blue vanishes).
TINTS = {
    "spell": (63, 179, 96),
    "trap": (208, 72, 60),
    "power": (70, 104, 222),
    "fusion": (155, 95, 230),
    "arcane": (110, 198, 240),
    "spirit": (232, 234, 240),
}
TINTED_PARTS = ["border", "name_bg", "category_line"]
## Owner, 6 Dec 2026 (C1): the border line grows by this many texture px on each side (fractional: a blend
## towards a 1 px dilation). The source line is ~2.9 px of coverage; 0.8 a side makes it ~4.4 px (1.5x).
BORDER_GROW = 0.8

# Part name -> (source file, longest side in px after trimming).
PARTS = {
    "border": ("card-parts/card-border.png", 1480),
    "name_bg": ("card-parts/name-background.png", 1400),
    "category_line": ("card-parts/category-lines.png", 1400),
    "cost_gem": ("card-parts/cost-gem.png", 512),
    "cost_gem_fusion": ("card-parts/fusion-cost-gem.png", 512),
    "cost_gem_spirit": ("card-parts/spirit-cost-gem.png", 512),
    "cost_gem_arcane": ("card-parts/arcane-cost-gem.png", 512),
    "atk_badge": ("card-parts/atk-icon.png", 512),
    "def_badge": ("card-parts/def-icon.png", 512),
    "type_ring": ("card-parts/type-icon.png", 384),
    "pennant_plain": ("card-parts/race-pennant.png", 512),
    "pennant": ("card-parts/race-pennant.png", 512),
}
RACES = ["beast", "dragon", "god", "mage", "monster", "warrior"]
TYPES = ["dark", "earth", "fire", "light", "lightning", "physical", "water"]


def trim(im: Image.Image, pad: int = 2) -> Image.Image:
    im = im.convert("RGBA")
    a = np.asarray(im)[:, :, 3]
    ys, xs = np.where(a > 8)
    if len(xs) == 0:
        return im
    x0, x1 = max(0, xs.min() - pad), min(im.width, xs.max() + 1 + pad)
    y0, y1 = max(0, ys.min() - pad), min(im.height, ys.max() + 1 + pad)
    return im.crop((x0, y0, x1, y1))


def fit(im: Image.Image, longest: int) -> Image.Image:
    k = longest / max(im.width, im.height)
    if k >= 1.0:
        return im
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


def square(im: Image.Image, side: int) -> Image.Image:
    im = fit(im, side)
    out = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    out.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
    return out


def clean_icon(im: Image.Image, floor: int = 24, core: int = 128, pad: int = 8) -> Image.Image:
    """A glyph with its haze and specks cleared: alpha at or under `floor` (an invisible shadow remnant or
    noise) becomes 0, and everything outside the box of the solid glyph (alpha >= `core`), grown by `pad`
    px for its anti-aliased edge, is cleared. trim() then frames the glyph itself, so square() centres it."""
    arr = np.asarray(im.convert("RGBA")).copy()
    a = arr[:, :, 3]
    a[a <= floor] = 0
    ys, xs = np.where(a >= core)
    if len(xs):
        x0, x1 = max(0, xs.min() - pad), min(a.shape[1], xs.max() + 1 + pad)
        y0, y1 = max(0, ys.min() - pad), min(a.shape[0], ys.max() + 1 + pad)
        keep = np.zeros_like(a, dtype=bool)
        keep[y0:y1, x0:x1] = True
        a[~keep] = 0
    arr[:, :, 3] = a
    return Image.fromarray(arr, "RGBA")


# Race icons whose halo (the thin ring over the glyph's top) is grown by this many texture px at 256, so it still
# reads as a ring at chip size (~14 px) instead of a bar over a torch (owner, 9 Dec 2026, batch 4; design review
# m23). Only the halo band is grown: the glyph under it keeps the owner's exact shape.
HALO_GROW = {"god": 3}


def bold_halo(im: Image.Image, grow: int) -> Image.Image:
    """`im` (a squared icon) with the strokes of its halo band grown by `grow` px: the band runs from the glyph's
    top down to the last row at least half as wide as the halo's widest row (in its top 80 rows); the rest of the
    glyph is drawn back over the grown band unchanged, then the icon is re-squared."""
    from PIL import ImageChops, ImageFilter
    arr = np.asarray(im.convert("RGBA"))
    a = arr[:, :, 3]
    rows = np.where(a.max(axis=1) > 8)[0]
    if len(rows) == 0:
        return im
    top = int(rows[0])
    widths = [(a[y] > 128).sum() for y in range(a.shape[0])]
    mx = max(widths[top:top + 60])
    end = top
    for y in range(top, min(a.shape[0], top + 80)):
        if widths[y] > mx * 0.5:
            end = y
    band = arr.copy()
    band[end + 3:, :, 3] = 0
    pad = Image.new("RGBA", (im.width + 2 * grow, im.height + 2 * grow), (0, 0, 0, 0))
    pad.alpha_composite(Image.fromarray(band, "RGBA"), (grow, grow))
    r, g, b, al = pad.split()
    pm = [ImageChops.multiply(c, al) for c in (r, g, b)]
    size = 2 * grow + 1
    grown = [c.filter(ImageFilter.MaxFilter(size)) for c in pm + [al]]
    ga = np.asarray(grown[3]).astype(np.int32)
    chans = []
    for c in grown[:3]:
        cv = np.asarray(c).astype(np.int32)
        chans.append(np.where(ga > 0, np.minimum(255, cv * 255 // np.maximum(ga, 1)), 0).astype(np.uint8))
    thick = Image.fromarray(np.dstack(chans + [ga.astype(np.uint8)]), "RGBA").crop((grow, grow, grow + im.width, grow + im.height))
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.alpha_composite(thick)
    out.alpha_composite(im.convert("RGBA"))
    return square(trim(out), im.width)


def strip_halo(im: Image.Image) -> Image.Image:
    """Removes a dark soft backdrop around a light glyph (god.png ships with a grey disc behind it):
    alpha follows brightness, so only the light glyph stays."""
    arr = np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0
    lum = arr[:, :, :3] @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    keep = np.clip((lum - 0.35) / 0.3, 0.0, 1.0)
    arr[:, :, 3] = arr[:, :, 3] * keep
    return Image.fromarray((arr * 255.0 + 0.5).astype(np.uint8), "RGBA")


def grow_line(im: Image.Image, px: float) -> Image.Image:
    """Thickens thin lines by `px` (0..2) texture px on each side: a max filter on the premultiplied colour,
    blended in by the fractional part, so a sub-pixel growth stays smooth and the colour stays the line's."""
    if px <= 0.0:
        return im
    arr = np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0
    a = arr[:, :, 3:4]
    pm = np.concatenate([arr[:, :, :3] * a, a], axis=2)

    def dilate(src: np.ndarray, r: int) -> np.ndarray:
        out = src.copy()
        h, w = src.shape[:2]
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if dx * dx + dy * dy > r * r + r:   # a round footprint
                    continue
                sh = np.zeros_like(src)
                ys0, ys1 = max(0, dy), h + min(0, dy)
                xs0, xs1 = max(0, dx), w + min(0, dx)
                sh[ys0:ys1, xs0:xs1] = src[ys0 - dy:ys1 - dy, xs0 - dx:xs1 - dx]
                out = np.maximum(out, sh)
        return out

    lo = int(np.floor(px))
    f = px - lo
    base = dilate(pm, lo) if lo > 0 else pm
    res = base if f <= 1e-4 else base + (dilate(pm, lo + 1) - base) * f
    al = res[:, :, 3:4]
    rgb = np.where(al > 1e-4, res[:, :, :3] / np.maximum(al, 1e-4), 0.0)
    out = np.concatenate([np.clip(rgb, 0.0, 1.0), np.clip(al, 0.0, 1.0)], axis=2)
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGBA")


def tint(im: Image.Image, rgb: tuple[int, int, int]) -> Image.Image:
    arr = np.asarray(im.convert("RGBA")).astype(np.float32) / 255.0
    rgbv = arr[:, :, :3]
    mx = rgbv.max(axis=2)
    mn = rgbv.min(axis=2)
    sat = np.where(mx > 1e-4, (mx - mn) / np.maximum(mx, 1e-4), 0.0)
    warm = (rgbv[:, :, 0] >= rgbv[:, :, 2]).astype(np.float32)
    w = np.clip((sat - 0.12) / 0.22, 0.0, 1.0) * np.clip(mx / 0.22, 0.0, 1.0) * warm
    # Bright gold highlights are almost white: treat them as gilt too.
    w = np.maximum(w, np.clip((mx - 0.82) / 0.12, 0.0, 1.0) * np.clip(1.0 - sat * 0.0, 0.0, 1.0) * warm)
    lum = rgbv @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    v = np.clip(lum / 0.72, 0.0, 1.4)   # 0.72 ~ luminance of the mid gold (#D4AF6A)
    t = np.array(rgb, dtype=np.float32) / 255.0
    low = t[None, None, :] * np.clip(v, 0.0, 1.0)[:, :, None]
    hi_k = np.clip(v - 1.0, 0.0, 0.4)[:, :, None] / 0.4 * 0.75
    mapped = low * (1.0 - hi_k) + hi_k
    out = rgbv * (1.0 - w[:, :, None]) + mapped * w[:, :, None]
    arr[:, :, :3] = np.clip(out, 0.0, 1.0)
    return Image.fromarray((arr * 255.0 + 0.5).astype(np.uint8), "RGBA")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.expanduser("~/Pictures/legion/card-elements"))
    ap.add_argument("--pennant", default="", help="crimson race pennant (the design's unit pennant)")
    ap.add_argument("--override", default="", help="folder of already-trimmed parts, by source file name, that "
                    "replace the originals (the exact crops the design HTML uses, so the design rects fit)")
    ap.add_argument("--only", default="", help="comma-separated part names to rebuild (default: every part)")
    ap.add_argument("--retint", action="store_true", help="re-tint the category variants from the base parts "
                    "already in the output folder (keeps their design crops)")
    ap.add_argument("--out", default=OUT, help="output folder (default: legion/assets/art/card_parts)")
    a = ap.parse_args()
    out_dir = a.out
    only = {n.strip() for n in a.only.split(",") if n.strip()}
    os.makedirs(os.path.join(out_dir, "race"), exist_ok=True)
    os.makedirs(os.path.join(out_dir, "type"), exist_ok=True)
    built: dict[str, Image.Image] = {}
    for name, (rel, longest) in PARTS.items():
        if only and name not in only:
            continue
        ov = os.path.join(a.override, os.path.basename(rel)) if a.override else ""
        if ov and os.path.exists(ov):
            im = fit(Image.open(ov).convert("RGBA"), longest)
        else:
            im = fit(trim(Image.open(os.path.join(a.src, rel))), longest)
        if name == "border":
            im = grow_line(im, BORDER_GROW)
        built[name] = im
        im.save(os.path.join(out_dir, name + ".png"), optimize=True)
    if a.pennant and (not only or "pennant" in only):
        im = trim(Image.open(a.pennant))
        # Same frame as the plain pennant so either drops into one rect.
        im = im.resize(built["pennant_plain"].size, Image.LANCZOS)
        im.save(os.path.join(out_dir, "pennant.png"), optimize=True)
    if a.retint:
        for part in TINTED_PARTS:
            if part not in built:
                built[part] = Image.open(os.path.join(out_dir, part + ".png")).convert("RGBA")
    for part in TINTED_PARTS:
        if part not in built:
            continue
        for cat, rgb in TINTS.items():
            tint(built[part], rgb).save(os.path.join(out_dir, f"{part}_{cat}.png"), optimize=True)
    if only and not only & {"race", "type"}:
        print("wrote", out_dir, sorted(built))
        return 0
    for r in RACES:
        p = os.path.join(a.src, "race-icons", r + ".png")
        if not os.path.exists(p):
            print("missing race icon", r, file=sys.stderr)
            continue
        # Owner, 7 Dec 2026 (O23): god.png is the new God glyph without its shadow (the old one needed
        # strip_halo for the grey disc behind it); every icon goes through clean_icon alone now.
        im = clean_icon(Image.open(p))
        im = square(trim(im), 256)
        if r in HALO_GROW:
            im = bold_halo(im, HALO_GROW[r])
        im.save(os.path.join(out_dir, "race", r + ".png"), optimize=True)
    for t in TYPES:
        im = clean_icon(Image.open(os.path.join(a.src, "type-icons", t + ".png")))
        square(trim(im), 256).save(os.path.join(out_dir, "type", t + ".png"), optimize=True)
    print("wrote", out_dir)
    return 0


if __name__ == "__main__":
    sys.exit(main())
