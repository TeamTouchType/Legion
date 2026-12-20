"""Generates the card upgrade seals (owner feedback 2026-12-11 #31, #32): round wax seals, no ribbons.

One height field per seal (a pooled wax rim with an irregular edge, a stamp face pressed into it with the wax
squeezed up round it, a raised border ring, a bead border and the upgrade's embossed glyph), lit from the upper
left (the game's convention) with a waxy specular, coloured per upgrade (design/data/upgrades-2026-12-11.csv),
on a transparent background with a soft contact shadow down-right. Rendered at 1024 px, saved at 256 px
(premultiplied Lanczos) to `legion/assets/art/upgrades/stamp_<key>.png`; Godot imports them with mipmaps.

Where the seal sits in the image (CardStamps.ART_SEAL_K / ART_CENTRE in legion/src/ui/card/card_stamps.gd):
diameter 2 * R / S = 0.84 of the width, centre (CX / S, CY / S) = (0.488, 0.482). Change both together.

    uv run --no-project --with numpy --with pillow --with scipy python -I tools/gen_upgrade_seals.py [--out DIR] [key ...]

Deterministic: fixed seeds per key, the same input always writes the same pixels.
"""

import sys
if sys.argv[1:] in (["-h"], ["--help"]):   # help first: nothing runs and no library below is needed
    print(__doc__)
    sys.exit(0)
import os
import math
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "legion", "assets", "art", "upgrades")
S = 1024                 # working size
OUT = 256                # saved size
R = 0.42 * S             # seal radius (mean outer edge)
CX, CY = 0.488 * S, 0.482 * S
PRESS = 0.78             # stamp face radius (share of R)
GLYPH = 0.585            # glyph unit (share of R)

yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
U = (xx + 0.5 - CX) / R
V = (yy + 0.5 - CY) / R
RAD = np.sqrt(U * U + V * V)
ANG = np.arctan2(V, U)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def value_noise(seed, cells, size=S):
    rng = np.random.default_rng(seed)
    g = rng.random((cells, cells)).astype(np.float32)
    im = Image.fromarray((g * 255).astype(np.uint8), "L").resize((size, size), Image.BICUBIC)
    return np.asarray(im, np.float32) / 255.0


def fbm(seed, octaves=(4, 9, 19, 41), weights=(0.5, 0.27, 0.15, 0.08)):
    out = np.zeros((S, S), np.float32)
    for i, (c, w) in enumerate(zip(octaves, weights)):
        out += value_noise(seed * 31 + i, c) * w
    return out


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


# ------------------------------------------------------------------ glyph masks

class Glyph:
    """Draws a filled glyph in glyph units (x, y in about -1..1, y down) as a 0/1 mask; `cut` draws grooves."""

    def __init__(self):
        self.im = Image.new("L", (S, S), 0)
        self.d = ImageDraw.Draw(self.im)
        self.gim = Image.new("L", (S, S), 0)
        self.g = ImageDraw.Draw(self.gim)
        self.k = GLYPH * R
        self.rot = 0.0

    def p(self, x, y):
        if self.rot:
            c, s_ = math.cos(self.rot), math.sin(self.rot)
            x, y = x * c - y * s_, x * s_ + y * c
        return (CX + x * self.k, CY + y * self.k)

    def poly(self, pts, fill=255, groove=False):
        (self.g if groove else self.d).polygon([self.p(x, y) for x, y in pts], fill=fill)

    def circle(self, x, y, r, fill=255, groove=False):
        a, b = self.p(x - r, y - r), self.p(x + r, y + r)
        (self.g if groove else self.d).ellipse([a, b], fill=fill)

    def ellipse(self, x, y, rx, ry, fill=255, groove=False):
        a, b = self.p(x - rx, y - ry), self.p(x + rx, y + ry)
        (self.g if groove else self.d).ellipse([a, b], fill=fill)

    def rect(self, x0, y0, x1, y1, fill=255, groove=False, rad=0.0):
        if self.rot:
            self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], fill, groove)
            return
        a, b = self.p(x0, y0), self.p(x1, y1)
        dr = self.g if groove else self.d
        if rad > 0:
            dr.rounded_rectangle([a, b], radius=rad * self.k, fill=fill)
        else:
            dr.rectangle([a, b], fill=fill)

    def line(self, pts, w, fill=255, groove=False):
        dr = self.g if groove else self.d
        dr.line([self.p(x, y) for x, y in pts], fill=fill, width=max(1, int(w * self.k)), joint="curve")
        for x, y in (pts[0], pts[-1]):
            self.circle(x, y, w / 2.0, fill, groove)

    def stroke(self, pts_w, fill=255):
        """A tapered stroke: [(x, y, width)], filled as quads between neighbours plus round joints."""
        for (x0, y0, w0), (x1, y1, w1) in zip(pts_w, pts_w[1:]):
            dx, dy = x1 - x0, y1 - y0
            ln = math.hypot(dx, dy) or 1.0
            nx, ny = -dy / ln, dx / ln
            self.poly([(x0 + nx * w0 / 2, y0 + ny * w0 / 2), (x1 + nx * w1 / 2, y1 + ny * w1 / 2),
                       (x1 - nx * w1 / 2, y1 - ny * w1 / 2), (x0 - nx * w0 / 2, y0 - ny * w0 / 2)], fill)
            self.circle(x1, y1, w1 / 2, fill)

    def masks(self):
        return np.asarray(self.im, np.float32) / 255.0, np.asarray(self.gim, np.float32) / 255.0


def star(n, ro, ri, cx=0.0, cy=0.0, rot=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        a = rot + math.pi * i / n
        r = ro if i % 2 == 0 else ri
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def arc_pts(cx, cy, r, a0, a1, n=48):
    return [(cx + math.cos(a0 + (a1 - a0) * i / n) * r, cy + math.sin(a0 + (a1 - a0) * i / n) * r) for i in range(n + 1)]


def g_innate(g):
    # Support: a classical column (it holds the deck up from the first draw).
    g.rect(-0.62, -0.9, 0.62, -0.74, rad=0.04)                      # abacus
    g.poly([(-0.5, -0.74), (0.5, -0.74), (0.36, -0.58), (-0.36, -0.58)])  # echinus
    g.poly([(-0.32, -0.58), (0.32, -0.58), (0.27, 0.56), (-0.27, 0.56)])  # shaft (tapers)
    g.rect(-0.42, 0.56, 0.42, 0.7, rad=0.04)                        # torus
    g.rect(-0.62, 0.7, 0.62, 0.9, rad=0.04)                         # plinth
    for x in (-0.15, 0.0, 0.15):                                    # flutes
        g.line([(x, -0.5), (x * 0.9, 0.48)], 0.055, groove=True)


def g_economy(g):
    # A faceted gem (brilliant cut, side on).
    top, gird, tip = -0.58, -0.18, 0.9
    g.poly([(-0.46, top), (0.46, top), (0.9, gird), (0.0, tip), (-0.9, gird)])
    w = 0.05
    g.line([(-0.9, gird), (0.9, gird)], w, groove=True)
    g.line([(-0.46, top), (-0.3, gird)], w, groove=True)
    g.line([(0.46, top), (0.3, gird)], w, groove=True)
    g.line([(0.0, top), (-0.3, gird)], w, groove=True)
    g.line([(0.0, top), (0.3, gird)], w, groove=True)
    g.line([(-0.3, gird), (0.0, tip - 0.08)], w, groove=True)
    g.line([(0.3, gird), (0.0, tip - 0.08)], w, groove=True)


def g_vitality(g):
    pts = []
    for i in range(96):
        t = 2 * math.pi * i / 96
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((x / 17.0 * 0.98, (-y - 2.2) / 17.0 * 0.98))
    g.poly(pts)


def g_empower(g):
    # A sword, point up and to the right.
    g.rot = math.radians(38)
    g.poly([(0.0, -0.98), (0.23, -0.7), (0.2, 0.32), (-0.2, 0.32), (-0.23, -0.7)])
    g.rect(-0.62, 0.3, 0.62, 0.5, rad=0.09)
    g.rect(-0.13, 0.5, 0.13, 0.78, rad=0.04)
    g.circle(0.0, 0.86, 0.15)
    g.line([(0.0, -0.66), (0.0, 0.22)], 0.07, groove=True)


def g_tag_team(g):
    # Friendship: two companions shoulder to shoulder.
    def person(x, s, fill=255):
        g.circle(x, -0.4 * s - 0.1, 0.31 * s, fill)
        g.ellipse(x, 0.6, 0.54 * s, 0.62 * s, fill)
    # The back figure, then a cut-out halo for the front one, then the front figure.
    person(-0.32, 0.9)
    g.d.rectangle([0, int(CY + 0.86 * g.k), S, S], fill=0)
    person(0.3, 1.0, 0)
    g.circle(0.3, -0.4 - 0.1, 0.31 + 0.09, 0)
    g.ellipse(0.3, 0.6, 0.54 + 0.09, 0.62 + 0.09, 0)
    person(0.3, 1.0)
    g.d.rectangle([0, int(CY + 0.86 * g.k), S, S], fill=0)


def g_supplies(g):
    # Cargo: a braced wooden crate (the inner panel sunk, the brace left standing).
    g.rect(-0.76, -0.76, 0.76, 0.76, rad=0.06)
    gr = Glyph()
    gr.rect(-0.56, -0.56, 0.56, 0.56)
    gr.poly([(-0.56, 0.36), (-0.36, 0.56), (0.56, -0.36), (0.36, -0.56)], fill=0)
    g.gim.paste(gr.im)


def g_elemental(g):
    # A rainbow: three bands.
    cy = 0.42
    for ro, ri in ((0.98, 0.76), (0.66, 0.46), (0.36, 0.17)):
        pts = arc_pts(0, cy, ro, math.pi, 2 * math.pi) + arc_pts(0, cy, ri, 2 * math.pi, math.pi)
        g.poly(pts)
    g.d.rectangle([0, int(CY + (cy + 0.02) * g.k), S, S], fill=0)


def g_cursed_idol(g):
    # Dark: a skull.
    g.ellipse(0.0, -0.2, 0.74, 0.68)
    g.rect(-0.42, 0.15, 0.42, 0.78, rad=0.14)
    g.ellipse(-0.29, -0.08, 0.2, 0.22, fill=0)
    g.ellipse(0.29, -0.08, 0.2, 0.22, fill=0)
    g.poly([(0.0, 0.14), (0.1, 0.33), (-0.1, 0.33)], fill=0)
    for x in (-0.2, 0.0, 0.2):
        g.line([(x, 0.5), (x, 0.78)], 0.06, groove=True)
    g.line([(-0.36, 0.5), (0.36, 0.5)], 0.05, groove=True)


def g_dead_mans_switch(g):
    # Explosive: a round bomb with a lit fuse.
    g.circle(-0.12, 0.2, 0.66)
    cap = [(0.17, -0.48), (0.42, -0.25), (0.28, -0.11), (0.03, -0.34)]
    g.poly(cap)
    g.line([(0.32, -0.36), (0.42, -0.5), (0.5, -0.6), (0.58, -0.64)], 0.09)
    g.poly(star(8, 0.32, 0.12, 0.64, -0.72, rot=-math.pi / 2 + 0.2))
    g.ellipse(-0.36, -0.04, 0.12, 0.17, groove=True)


def g_magic_shield(g):
    # Protection: a heater shield with a four-point sparkle.
    def shield(inset, fill=255, groove=False):
        pts = []
        top = -0.86 + inset
        half = 0.74 - inset
        pts.append((-half, top))
        for i in range(1, 9):
            pts.append((-half + 2 * half * i / 8, top + 0.06 * math.sin(math.pi * i / 8)))
        # right side down and curve to the point
        for i in range(1, 17):
            t = i / 16
            x = half * (1 - t ** 1.7)
            y = top + 0.06 + (0.92 - inset * 1.3 - top - 0.06) * t
            pts.append((x, y - (0.0 if t < 0.5 else 0.0)))
        for i in range(15, 0, -1):
            t = i / 16
            x = -half * (1 - t ** 1.7)
            y = top + 0.06 + (0.92 - inset * 1.3 - top - 0.06) * t
            pts.append((x, y))
        g.poly(pts, fill=fill, groove=groove)
    shield(0.0)
    gi = Glyph()
    def inner(inset):
        top = -0.86 + inset
        half = 0.74 - inset
        pts = [(-half, top)] + [(-half + 2 * half * i / 8, top + 0.06 * math.sin(math.pi * i / 8)) for i in range(1, 9)]
        pts += [(half * (1 - (i / 16) ** 1.7), top + 0.06 + (0.92 - inset * 1.3 - top - 0.06) * i / 16) for i in range(1, 17)]
        pts += [(-half * (1 - (i / 16) ** 1.7), top + 0.06 + (0.92 - inset * 1.3 - top - 0.06) * i / 16) for i in range(15, 0, -1)]
        return pts
    gi.poly(inner(0.15))
    gi.poly(star(4, 0.42, 0.12, 0.0, -0.1), fill=0)
    g.gim.paste(gi.im)


def g_dimension_traveller(g):
    # Nether: a portal swirl, three tapering arms.
    for arm in range(3):
        pts = []
        for i in range(40):
            t = i / 39
            a = arm * 2 * math.pi / 3 + t * 3.4
            r = 0.1 + 0.82 * t
            pts.append((math.cos(a) * r, math.sin(a) * r, 0.36 * (1 - t) + 0.07))
        g.stroke(pts)
    g.circle(0, 0, 0.2)


def g_gold_stash(g):
    # Coins: a pile of coins, face on, with a glint.
    r = 0.27
    coins = [(-0.56, 0.6), (0.0, 0.6), (0.56, 0.6), (-0.28, 0.13), (0.28, 0.13), (0.0, -0.34)]
    gi = Glyph()
    for x, y in coins:
        g.circle(x, y, r)
        gi.circle(x, y, r * 0.66)
        gi.circle(x, y, r * 0.44, fill=0)
    g.gim.paste(gi.im)
    g.poly(star(4, 0.3, 0.075, 0.5, -0.56))


def g_replay(g):
    # Repeat: two arrows chasing round a loop.
    r, w = 0.6, 0.27
    for a0 in (math.radians(205), math.radians(25)):
        a1 = a0 + math.radians(118)
        g.poly(arc_pts(0, 0, r + w / 2, a0, a1, 48) + arc_pts(0, 0, r - w / 2, a1, a0, 48))
        ex, ey = math.cos(a1) * r, math.sin(a1) * r
        tx, ty = -math.sin(a1), math.cos(a1)
        nx, ny = math.cos(a1), math.sin(a1)
        L, hw = 0.4, 0.3
        g.poly([(ex + tx * L, ey + ty * L), (ex + nx * hw - tx * 0.02, ey + ny * hw - ty * 0.02),
                (ex - nx * hw - tx * 0.02, ey - ny * hw - ty * 0.02)])


GLYPHS = {
    "innate": g_innate, "economy": g_economy, "vitality": g_vitality, "empower": g_empower,
    "tag_team": g_tag_team, "supplies": g_supplies, "elemental": g_elemental, "cursed_idol": g_cursed_idol,
    "dead_mans_switch": g_dead_mans_switch, "magic_shield": g_magic_shield,
    "dimension_traveller": g_dimension_traveller, "gold_stash": g_gold_stash, "replay": g_replay,
}

# ------------------------------------------------------------------ wax colour

SOLID = {
    "innate": "b8841c", "economy": "d4700f", "vitality": "b8202a", "empower": "2e8a3e", "tag_team": "2a5fc0",
    "supplies": "7a4a24", "cursed_idol": "4a1d6c", "magic_shield": "b4d0f2", "replay": "858a93",
}
SHINY = {"gold_stash": 1.0, "innate": 0.2}
LIFT = {"elemental": 0.62, "dimension_traveller": 0.55, "dead_mans_switch": 0.55, "magic_shield": 0.75, "gold_stash": 0.45}
FIELD = {"magic_shield": 0.16, "elemental": 0.28, "gold_stash": 0.22, "replay": 0.26}


def albedo(key, seed):
    n = fbm(seed)
    if key in SOLID:
        c = hexc(SOLID[key])[None, None, :]
        var = (n[..., None] - 0.5) * 0.12
        return np.clip(c * (1.0 + var), 0, 1)
    if key == "elemental":
        warp = (fbm(seed + 7) - 0.5) * 2.2
        h = (ANG / (2 * math.pi) + 0.5 + warp * 0.12 + RAD * 0.12) % 1.0
        hsv = np.stack([h, np.full_like(h, 0.72), np.full_like(h, 0.86)], -1)
        rgb = np.asarray(Image.fromarray((hsv * 255).astype(np.uint8), "HSV").convert("RGB"), np.float32) / 255.0
        return rgb
    if key == "dead_mans_switch":
        warp = (fbm(seed + 3) - 0.5)
        t = np.clip(RAD * 0.95 + warp * 0.55, 0, 1)
        stops = [(0.0, "ffd24a"), (0.35, "f6941e"), (0.65, "d8401a"), (1.0, "8e1712")]
        out = np.zeros((S, S, 3), np.float32)
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            m = (t >= t0) & (t <= t1)
            f = ((t - t0) / (t1 - t0))[..., None]
            out = np.where(m[..., None], hexc(c0) * (1 - f) + hexc(c1) * f, out)
        return out
    if key == "dimension_traveller":
        warp = (fbm(seed + 5) - 0.5) * 1.6
        sw = np.sin(ANG * 3 + RAD * 7.0 + warp * 4.0) * 0.5 + 0.5
        sw = smooth(0.25, 0.75, sw)[..., None]
        return hexc("8a43d6") * sw + hexc("3c1470") * (1 - sw)
    if key == "gold_stash":
        c = hexc("f0c43c")[None, None, :]
        return np.clip(c * (1.0 + (n[..., None] - 0.5) * 0.08), 0, 1)
    return np.full((S, S, 3), 0.5, np.float32)


# ------------------------------------------------------------------ the seal

def render(key, seed):
    rng = np.random.default_rng(seed)
    # Irregular pooled outer edge: low-frequency wobble plus a few soft bulges where the wax ran.
    ph = rng.random(4) * 2 * math.pi
    edge = (1.0 + 0.03 * np.sin(3 * ANG + ph[0]) + 0.022 * np.sin(5 * ANG + ph[1])
            + 0.012 * np.sin(9 * ANG + ph[2]) + 0.006 * np.sin(17 * ANG + ph[3]))
    for _ in range(4):
        a0 = rng.random() * 2 * math.pi
        da = np.angle(np.exp(1j * (ANG - a0)))
        edge = edge + 0.045 * np.exp(-(da / 0.22) ** 2) * rng.uniform(0.5, 1.0)
    d_out = edge - RAD                                   # >0 inside, in R units
    inside = smooth(-0.004, 0.004, d_out)
    noise = fbm(seed + 11)
    # The pool: a rounded meniscus up to a plateau.
    h = np.sqrt(np.clip(d_out / 0.17, 0, 1)) * 1.0 + (noise - 0.5) * 0.06 * smooth(0.0, 0.2, d_out)
    # The stamp pressed in: face lower, with wax squeezed up into a lip around it.
    pr = PRESS
    face = smooth(pr + 0.012, pr - 0.012, RAD)
    h = h - 0.42 * face + 0.10 * np.exp(-((RAD - (pr + 0.035)) / 0.035) ** 2)
    # On the face: a raised border ring, a bead border.
    h += 0.10 * smooth(0.705, 0.715, RAD) * smooth(0.752, 0.742, RAD) * face
    beads = np.zeros_like(RAD)
    nb = 30
    br = 0.021
    for i in range(nb):
        a = 2 * math.pi * i / nb
        bx, by = math.cos(a) * 0.665, math.sin(a) * 0.665
        dd = np.sqrt((U - bx) ** 2 + (V - by) ** 2) / br
        beads = np.maximum(beads, np.sqrt(np.clip(1 - dd * dd, 0, 1)))
    h += 0.06 * beads
    # The embossed glyph.
    gl = Glyph()
    GLYPHS[key](gl)
    gmask, groove = gl.masks()
    dist = ndimage.distance_transform_edt(gmask > 0.5) / R
    bev = 0.05
    t = np.clip(dist / bev, 0, 1)
    gh = 1 - (1 - t) ** 2
    h += 0.24 * gh
    gv = ndimage.gaussian_filter(groove, 0.006 * R)
    h -= 0.1 * gv * (gmask > 0.5)
    h = ndimage.gaussian_filter(h, 0.004 * R)
    h *= inside
    # Normals and light (upper left, the game's convention).
    gy, gx = np.gradient(h * R * 0.09)
    nx, ny, nz = -gx, -gy, np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx, ny, nz = nx / ln, ny / ln, nz / ln
    L = np.array([-0.5, -0.62, 0.6]); L = L / np.linalg.norm(L)
    H = L + np.array([0, 0, 1.0]); H = H / np.linalg.norm(H)
    diff = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1)
    ndh = np.clip(nx * H[0] + ny * H[1] + nz * H[2], 0, 1)
    shiny = SHINY.get(key, 0.0)
    spec = (0.55 + 0.6 * shiny) * ndh ** (30 + 40 * shiny) + (0.1 + 0.25 * shiny) * ndh ** 6
    # Cavities: darker where the surface sits below its neighbourhood.
    occl = np.clip(1.0 - (ndimage.gaussian_filter(h, 0.03 * R) - h) * 1.6, 0.55, 1.0)
    alb = albedo(key, seed)
    # Glyph and ring tops catch more light: a lighter wax tint (readability at 21 px).
    relief = np.clip(gh * (gmask > 0.5) * (1 - gv * 0.9), 0, 1)
    relief = np.maximum(relief, 0.4 * beads)
    relief = np.maximum(relief, 0.6 * smooth(0.705, 0.715, RAD) * smooth(0.752, 0.742, RAD))
    lum = alb @ np.array([0.299, 0.587, 0.114], np.float32)
    lift = LIFT.get(key, 0.5 if lum.mean() < 0.6 else 0.3)
    alb_l = alb + (1 - alb) * lift
    alb = alb * (1 - relief[..., None]) + alb_l * relief[..., None]
    # The recessed face a touch darker than the rim.
    alb = alb * (1 - FIELD.get(key, 0.2) * face[..., None] * (1 - relief[..., None]))
    col = alb * (0.38 + 0.78 * diff[..., None]) * occl[..., None]
    tint = np.ones(3, np.float32) if key not in ("gold_stash",) else hexc("fff2c0")
    col = col + spec[..., None] * tint * (0.9 if lum.mean() < 0.6 else 0.6)
    # Soft rim light on the shadow side so dark wax keeps its edge on dark art.
    col = np.clip(col, 0, 1)
    # Contact shadow, offset down-right.
    sh = ndimage.shift(inside, (0.05 * R, 0.03 * R), order=1)
    sh = ndimage.gaussian_filter(sh, 0.035 * R) * 0.55
    a = inside + sh * (1 - inside)
    rgb = (col * inside[..., None]) / np.maximum(a[..., None], 1e-4)
    rgba = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)])
    return rgba


SEEDS = {k: i * 17 + 3 for i, k in enumerate(GLYPHS)}


def main():
    args = sys.argv[1:]
    out_dir = OUT_DIR
    if args and args[0] == "--out":
        out_dir, args = args[1], args[2:]
    keys = args or list(GLYPHS)
    for k in keys:
        rgba = render(k, SEEDS[k])
        # Premultiplied downscale so the transparent edge does not pick up black.
        pm = rgba.copy()
        pm[..., :3] *= pm[..., 3:4]
        chans = [Image.fromarray(pm[..., i].astype(np.float32), "F").resize((OUT, OUT), Image.LANCZOS) for i in range(4)]
        arr = np.stack([np.asarray(c) for c in chans], -1)
        arr = np.clip(arr, 0, 1)
        al = arr[..., 3:4]
        arr[..., :3] = np.where(al > 1e-4, arr[..., :3] / np.maximum(al, 1e-4), 0)
        Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(f"{out_dir}/stamp_{k}.png")
        print("ok", k)


if __name__ == "__main__":
    main()
