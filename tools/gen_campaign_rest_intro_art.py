"""Campaign rest site and boss / elite intro art (owner feedback, 10 Dec 2026 b, #7 and #10).

Copies the owner's own design assets into the game, sized for what the game draws. The originals are never edited.

  * Rest site (design `~/Pictures/legion/screens/html/rest.html`, the "Gilt Rest" screen): its embedded images are
    the campfire forest backdrop, the gold title band (two rules with glowing diamonds) and the round socket
    (the medallions' gold-ringed dark disc). Written to legion/assets/art/campaign/:
      rest_bg.webp          the backdrop at its full size (1408 x 768), quality 92
      rest_title_band.webp  the title band, 1400 px wide (the screen draws it 1000 wide), with alpha
      rest_socket.webp      the socket, 320 px (the screen draws it 160), with alpha
  * Boss / elite intro (`~/Pictures/legion/card-cutouts/*.png`, full-body character cutouts, 1000-1024 x 1500-1536):
    each trimmed to its visible pixels and scaled to at most CUTOUT_H px high (the intro draws them about 760 high),
    written to legion/assets/art/campaign/cutouts/<name>.webp with alpha. The names (the file's name without its
    card-id prefix or "_cutout": "13", "tyde", "boom", ...) are the keys of data/campaign_intros.json "cutouts".

The rest screen's three icons (heart-plus, copy-plus, hammer; Lucide, already outlined) are taken from the same HTML
into legion/assets/icons/gilt/ in the format of the other Gilt icons (64 px, white fill).

    uv run --no-project --python 3.12 --with pillow python -I tools/gen_campaign_rest_intro_art.py
"""
from __future__ import annotations

import sys
if sys.argv[1:] in (["-h"], ["--help"]):   # help first: nothing runs and no library below is needed
    print(__doc__)
    sys.exit(0)

import base64
import glob
import io
import os
import re

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "legion", "assets", "art", "campaign")
ICONS = os.path.join(ROOT, "legion", "assets", "icons", "gilt")
HOME = os.path.expanduser("~")
REST_HTML = os.path.join(HOME, "Pictures", "legion", "screens", "html", "rest.html")
CUTOUTS = os.path.join(HOME, "Pictures", "legion", "card-cutouts")
CUTOUT_H = 1000
ICON_NAMES = ("heart-plus", "copy-plus", "hammer")


def _embedded(html: str) -> dict:
    """The design's embedded images by their layer name (the first of each name)."""
    out: dict = {}
    for m in re.finditer(r"data:image/[a-z+]+;base64,([A-Za-z0-9+/=]+)", html):
        names = re.findall(r'data-pencil-name="([^"]+)"', html[max(0, m.start() - 600):m.start()])
        key = names[-1] if names else "?"
        if key not in out:
            out[key] = Image.open(io.BytesIO(base64.b64decode(m.group(1))))
    return out


def _scaled(im: Image.Image, w: int) -> Image.Image:
    return im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)


def rest(html: str) -> None:
    imgs = _embedded(html)
    imgs["Backdrop"].convert("RGB").save(os.path.join(ART, "rest_bg.webp"), "WEBP", quality=92, method=6)
    _scaled(imgs["Title Band"].convert("RGBA"), 1400).save(os.path.join(ART, "rest_title_band.webp"), "WEBP",
                                                           quality=92, method=6, exact=False)
    _scaled(imgs["Socket Ring"].convert("RGBA"), 320).save(os.path.join(ART, "rest_socket.webp"), "WEBP",
                                                           quality=92, method=6, exact=False)


def icons(html: str) -> None:
    for m in re.finditer(r'<svg[^>]*data-icon-name="([^"]+)"[^>]*>(.*?)</svg>', html, flags=re.S):
        name = m.group(1)
        if name not in ICON_NAMES:
            continue
        vb = re.search(r'viewBox="([^"]+)"', m.group(0)).group(1)
        paths = re.findall(r'\sd="([^"]+)"', m.group(2))
        body = "".join('<path d="%s" fill="#ffffff" />' % d for d in paths)
        svg = '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="%s">%s</svg>\n' % (vb, body)
        with open(os.path.join(ICONS, name + ".svg"), "w") as f:
            f.write(svg)


def cutouts() -> None:
    out_dir = os.path.join(ART, "cutouts")
    os.makedirs(out_dir, exist_ok=True)
    for src in sorted(glob.glob(os.path.join(CUTOUTS, "*.png"))):
        stem = os.path.splitext(os.path.basename(src))[0]
        name = re.sub(r"^\d+_", "", stem) if not stem.endswith("_cutout") else stem.split("_")[0]
        im = Image.open(src).convert("RGBA")
        im = im.crop(im.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox())
        if im.height > CUTOUT_H:
            im = im.resize((round(im.width * CUTOUT_H / im.height), CUTOUT_H), Image.LANCZOS)
        im.save(os.path.join(out_dir, name + ".webp"), "WEBP", quality=90, method=6, exact=False)
        print(name, im.size)


if __name__ == "__main__":
    with open(REST_HTML) as f:
        page = f.read()
    rest(page)
    icons(page)
    cutouts()
