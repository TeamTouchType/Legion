"""Campaign map art (owner feedback, 10 Dec 2026): "the map background of the campaign should have
transparency where the edges are furled/curled, and behind it should be a wooden texture".

Writes two files from the untouched original, so a re-run always gives the same result:

  * legion/assets/art/campaign/map_parchment.webp: the parchment of tools/art_sources/map_background.webp with its torn and
    curled edges truly transparent. The original sits on a flat, semi-transparent grey (about RGB 72,71,69 at
    alpha 0.28) that showed as a grey band round the map. Every pixel is un-mixed from that grey: a pixel of
    alpha a holds a share f = (a - A_BG) / (1 - A_BG) of parchment over the grey, so its new alpha is f and its
    colour the parchment's own, (C * a - (1 - f) * A_BG * C_BG) / f. Pure grey becomes fully transparent and the
    anti-aliased rim keeps a clean edge with no grey fringe.
  * legion/assets/art/campaign/wood_table.webp: a dark wooden table of horizontal planks cut from the project's
    grain map (legion/assets/art/materials/wood.png), with seams, end joints and a tone per plank, from a fixed
    seed and seamless both ways, so the map screen tiles it behind the map.

    uv run --no-project --python 3.12 --with pillow --with numpy python -I tools/gen_campaign_map_art.py
"""
from __future__ import annotations

import sys
if sys.argv[1:] in (["-h"], ["--help"]):   # help first: nothing runs and no library below is needed
    print(__doc__)
    sys.exit(0)

import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "legion", "assets", "art", "campaign")
# The untouched original: an input of this script only, kept outside the game project.
SRC = os.path.join(ROOT, "tools", "art_sources", "map_background.webp")
OUT_MAP = os.path.join(ART, "map_parchment.webp")
OUT_WOOD = os.path.join(ART, "wood_table.webp")
# The grain the planks are cut from (the project wood material, greyscale relief).
GRAIN = os.path.join(ROOT, "legion", "assets", "art", "materials", "wood.png")

# The original's backdrop: its grey and its alpha (measured over every pixel of alpha < 100).
C_BG = np.array([72.0, 71.0, 69.0])
A_BG = 72.0 / 255.0
# Shares of parchment below this are dropped (noise in the grey: its alpha runs from about 0.2 to 0.36).
F_MIN = 0.12

# The wood: tile size, planks per tile, seed, and its palette (dark to light).
WOOD = 1024
PLANKS = 8
SEED = 1210
DARK = np.array([22.0, 13.0, 8.0])
LIGHT = np.array([92.0, 58.0, 34.0])


def parchment() -> None:
    im = np.asarray(Image.open(SRC).convert("RGBA")).astype(np.float64)
    c = im[:, :, :3]
    a = im[:, :, 3:4] / 255.0
    f = np.clip((a - A_BG) / (1.0 - A_BG), 0.0, 1.0)
    f = np.where(f < F_MIN, 0.0, f)
    safe = np.maximum(f, 1e-6)
    col = (c * a - (1.0 - f) * A_BG * C_BG) / safe
    col = np.where(f > 0.0, np.clip(col, 0.0, 255.0), 0.0)
    out = np.concatenate([col, f * 255.0], axis=2)
    Image.fromarray(np.round(out).astype(np.uint8), "RGBA").save(OUT_MAP, "WEBP", quality=90, method=6, exact=False)


def _aniso_noise(rng: np.random.Generator, n: int, sx: float, sy: float) -> np.ndarray:
    """Seamless noise stretched along x: white noise low-passed by a Gaussian of widths sx, sy (pixels) in the
    frequency domain. Scaled to -1..1."""
    w = rng.standard_normal((n, n))
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    g = np.exp(-2.0 * (np.pi ** 2) * ((fx * sx) ** 2 + (fy * sy) ** 2))
    out = np.real(np.fft.ifft2(np.fft.fft2(w) * g))
    out -= out.mean()
    return out / (np.abs(out).max() + 1e-9)


def wood() -> None:
    """Planks WOOD / 2 long and WOOD / PLANKS high, each cut from the project's grain map (GRAIN, 512 x 512, not
    seamless on its own): a plank's two end joints fall exactly where its strip of grain wraps, so the grain's own
    edges are hidden in the joints; staggered from plank to plank, some mirrored, each its own tone."""
    rng = np.random.default_rng(SEED)
    n = WOOD
    ph = n // PLANKS
    grain = np.asarray(Image.open(GRAIN).convert("L")).astype(np.float64) / 255.0
    gw = grain.shape[1]
    y, x = np.mgrid[0:n, 0:n].astype(np.float64)
    blotch = _aniso_noise(rng, n, 220.0, 30.0)
    v = np.zeros((n, n))
    for p in range(PLANKS):
        rows = slice(p * ph, (p + 1) * ph)
        yy = y[rows] - p * ph
        xx = x[rows]
        oy = int(rng.integers(0, grain.shape[0] - ph))
        ox = int(rng.integers(0, gw))
        strip = grain[oy:oy + ph, :]
        if rng.random() < 0.5:
            strip = strip[:, ::-1]
        if rng.random() < 0.5:
            strip = strip[::-1, :]
        g = strip[:, (np.arange(n) + ox) % gw]
        tone = rng.uniform(-0.10, 0.10)
        v[rows] = 0.40 + tone + 0.75 * (g - 0.5) + 0.08 * blotch[rows]
        # Bevel: a light line under the seam above, a darker band over the seam below.
        v[rows] += np.where(yy < 2, 0.08, 0.0) - np.clip((yy - (ph - 12)) / 12.0, 0.0, 1.0) * 0.12
        # The end joints, where the grain strip wraps (every gw px from gw - ox).
        for jx in ((gw - ox) % gw, (gw - ox) % gw + gw):
            d = np.minimum(np.abs(xx - jx), n - np.abs(xx - jx))
            v[rows] -= np.where(d < 1.5, 0.30, 0.0)
            v[rows] += np.where((d >= 1.5) & (d < 3.0), 0.05, 0.0)
            v[rows] -= np.clip(1.0 - d / 24.0, 0.0, 1.0) * 0.06
    # The seams between planks: a dark groove.
    yy = y % ph
    v -= np.where((yy >= ph - 2) | (yy < 0.5), 0.30, 0.0)
    v = np.clip(v, 0.0, 1.0)
    rgb = DARK[None, None, :] + (LIGHT - DARK)[None, None, :] * v[:, :, None]
    Image.fromarray(np.round(rgb).astype(np.uint8), "RGB").save(OUT_WOOD, "WEBP", quality=88, method=6)


if __name__ == "__main__":
    parchment()
    wood()
    print("wrote", OUT_MAP, "and", OUT_WOOD)
