"""Cut the character out of card art onto a transparent background (owner, 8 Dec 2026).

Uses BiRefNet ("birefnet-general", MIT licence, free for commercial use) through rembg, run locally:
no art leaves this computer and nothing is redrawn, so every kept pixel is the card's own paint. The
model's soft mask edge is tightened with a smoothstep (EDGE_LO..EDGE_HI) so the outline is crisp
without a coloured fringe.

Chosen against BRIA RMBG 2.0 (sharper, but non-commercial licence), ISNet (made characters half
transparent), OpenAI transparent edits and FLUX edits + colour key (both repaint the character), the
"massive" BiRefNet model (lost most of Chaos Witch) and square padding (kept more background); see
the comparison of 8 Dec 2026 on Solomon, the Captain (37) and Chaos Witch (13).

Known limit: BiRefNet decides what the subject is. It can keep a patch of background that touches
the character (sky beside Chaos Witch) or drop a held banner, so check each result by eye.

Usage (from the repo root; the first run downloads the ~900 MB model into ~/.u2net):
    uv run --no-project --python 3.12 --with "rembg[cpu]" --with pillow --with numpy \
        python -I tools/cutout_characters.py 37 13 [--out DIR] [--trim]
Arguments are card ids (art from legion/assets/art/cards/<id>.webp) or image paths.
"""

import sys
if sys.argv[1:] in (["-h"], ["--help"]):   # help first: nothing runs and no library below is needed
    print(__doc__)
    sys.exit(0)
import argparse
import os
import sys

import numpy as np
from PIL import Image

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARD_ART = os.path.join(REPO, "legion", "assets", "art", "cards")
DEFAULT_OUT = os.path.expanduser("~/Pictures/legion/cutouts")
MODEL = "birefnet-general"
# Mask values below EDGE_LO become fully clear, above EDGE_HI fully solid, smoothly in between.
EDGE_LO = 0.3
EDGE_HI = 0.7


def source_path(arg):
    """The image for a card id or a path."""
    if arg.isdigit():
        return os.path.join(CARD_ART, "%s.webp" % arg)
    return os.path.abspath(arg)


def tighten(mask):
    """The model's soft mask (0..1) with its edge tightened (see EDGE_LO / EDGE_HI)."""
    t = np.clip((mask - EDGE_LO) / (EDGE_HI - EDGE_LO), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def cut_out(src, session):
    """`src` (RGB image) with its background made transparent."""
    from rembg import remove
    mask = np.asarray(remove(src, session=session, only_mask=True)).astype(np.float32) / 255.0
    alpha = (tighten(mask) * 255.0).astype(np.uint8)
    return Image.fromarray(np.dstack([np.asarray(src), alpha]), "RGBA")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("items", nargs="+", help="card ids or image paths")
    ap.add_argument("--out", default=DEFAULT_OUT, help="output folder (default %s)" % DEFAULT_OUT)
    ap.add_argument("--trim", action="store_true", help="crop each result to the character's bounds")
    args = ap.parse_args()
    from rembg import new_session
    session = new_session(MODEL)
    os.makedirs(args.out, exist_ok=True)
    failed = 0
    for item in args.items:
        path = source_path(item)
        if not os.path.isfile(path):
            print("MISSING %s" % path)
            failed += 1
            continue
        out = cut_out(Image.open(path).convert("RGB"), session)
        if args.trim and out.getbbox():
            out = out.crop(out.getchannel("A").getbbox())
        name = os.path.splitext(os.path.basename(path))[0] + "_cutout.png"
        dest = os.path.join(args.out, name)
        out.save(dest)
        print("OK %s -> %s (%dx%d)" % (item, dest, out.width, out.height))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
