"""Card Art Studio: a local website for reviewing and regenerating Legion card art.

Run from the repo root:
    tools/card-art-studio/run.sh            (creates the venv with Pillow on first run)
or  tools/card-art-studio/.venv/bin/python tools/card-art-studio/server.py [--port 8765] [--no-browser]

What it does
- Lists every card in legion/data/cards.json with its current art (legion/assets/art/cards/<id>.webp).
- Shows the art as it is now and cropped to a vertical 2:3 card.
- Keeps one image prompt per card (data/state/<id>.json). Nothing is written on page load: when you
  ask for changes to a card with no prompt, Claude first writes the prompt behind its current art,
  then rewrites it with your changes. Claude writes every prompt; OpenAI only paints.
- "Change" rewrites the prompt with the requested changes; "New image" writes a whole new prompt.
  Either way three 2:3 options (one at Faithful) are painted with the OpenAI Images API and resized to 1000x1500.
- Notes that name another card ("#21" or "Shen the World Dragon") send that card's art along as a
  reference image, to the prompt writer and to the image model (images/edits).
- Work runs in background jobs on the server, so several cards can generate at once while you
  look at others.
- Accepting an option writes it to legion/assets/art/cards/<id>.webp (1000x1500 WebP) and copies the
  previous file to data/backups/<id>/ first.

The OpenAI and Anthropic API keys are kept in data/settings.json (git-ignored, mode 600) or read from
OPENAI_API_KEY / ANTHROPIC_API_KEY (Claude also works from an `ant auth login` profile). Keys are never
sent to the browser or written to a log. The server only listens on 127.0.0.1.
"""
import argparse
import base64
import concurrent.futures
import datetime as dt
import filecmp
import http.server
import io
import json
import mimetypes
import os
import random
import re
import shutil
import threading
import time
import traceback
import urllib.error
import urllib.parse
import urllib.request
import uuid
import webbrowser

import anthropic
from PIL import Image, ImageChops, ImageEnhance, ImageFilter, ImageStat

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
POWER_SCALE = os.path.join(HERE, "power_scale.json")
CARDS_JSON = os.path.join(ROOT, "legion", "data", "cards.json")
ART_DIR = os.path.join(ROOT, "legion", "assets", "art", "cards")
STATIC = os.path.join(HERE, "static")
# Owner, 2026-12-07: the page picks up changes on reload but this server does not, so a missed restart
# looked like a bug. The page asks /api/status and says when either needs restarting or reloading.
CODE_AT_START = os.path.getmtime(os.path.abspath(__file__))


def code_status():
    """Whether server.py changed since this server started, and when the page's files last changed."""
    static = max((os.path.getmtime(os.path.join(STATIC, f)) for f in os.listdir(STATIC)), default=0)
    return {"server_stale": os.path.getmtime(os.path.abspath(__file__)) != CODE_AT_START,
            "static": round(static, 3)}
DATA = os.path.join(HERE, "data")
STATE_DIR = os.path.join(DATA, "state")
GEN_DIR = os.path.join(DATA, "generations")
BACKUP_DIR = os.path.join(DATA, "backups")
THUMB_DIR = os.path.join(DATA, "thumbs")
SETTINGS = os.path.join(DATA, "settings.json")

# CAS_OPENAI_BASE / CAS_ANTHROPIC_BASE point the tool at mock servers for testing; leave them unset.
OPENAI = os.environ.get("CAS_OPENAI_BASE", "https://api.openai.com/v1").rstrip("/")
# Pinned, so a stray ANTHROPIC_BASE_URL in the shell (e.g. a proxy) never redirects the key.
ANTHROPIC_BASE = os.environ.get("CAS_ANTHROPIC_BASE") or "https://api.anthropic.com"
# Prompts are written by Claude; images are painted by OpenAI.
DEFAULT_PROMPT_MODEL = "claude-opus-5-5"
# Models that take the server-side refusal fallback (fallbacks="default").
FALLBACK_MODELS = {"claude-opus-5-5", "claude-opus-5", "claude-fable-5-2", "claude-fable-5-1", "claude-sonnet-5-5"}
# Final size of a generated card image (width x height, vertical 2:3).
OUT_W, OUT_H = 1000, 1500
OPTIONS_PER_ROUND = 3
# Imagination levels for Change: how far the new image may move from the one being changed.
#   send   - the image goes to the image model as a reference (level 4 sends it to Claude only)
#   fidelity - OpenAI input_fidelity for that reference ("high" keeps faces, shapes and layout closest)
#   brief  - what Claude is told when it rewrites the prompt
IMAGINATION = {
    1: {"name": "Faithful", "pad": True, "send": True, "fidelity": "high", "soften": None, "guide": "",
        "options": 1,         # owner, 2026-12-05: a faithful edit needs one option, not three
        "brief": "Change only what the owner asked for. Keep the composition, pose, framing, palette, "
                 "lighting and every detail the changes do not touch exactly as they are, and describe them "
                 "precisely so the image model reproduces them."},
    2: {"name": "Close", "pad": True, "send": True, "fidelity": "", "soften": {"px": 128, "blur": 2.5},
        "guide": "Reference image 1 is a softened copy of the picture being changed: follow its composition, "
                 "pose and colours, but repaint every detail and all the brushwork crisply in the style "
                 "described; do not copy its softness.",
        "brief": "Make the requested changes and keep the same subject, composition, pose and palette. The "
                 "image model gets only a softened copy of the picture and repaints all detail, so describe "
                 "the details that matter (face, costume, props) precisely."},
    3: {"name": "Loose", "pad": True, "send": True, "fidelity": "", "soften": {"px": 40, "blur": 10},
        "guide": "Reference image 1 is a heavily blurred guide to the rough layout and colour masses of the "
                 "picture being changed: follow its broad arrangement and colours loosely. Pose, gesture, "
                 "details, lighting and textures are yours to paint crisply in the style described; do not "
                 "copy its blur.",
        "brief": "Keep the subject and its look (face, build, costume, colours, key props), the overall layout "
                 "and the mood, and make the requested changes. The pose, gesture, details, lighting and "
                 "background specifics may change for a stronger card image. The image model gets only a "
                 "heavily blurred copy of the picture as a rough layout guide, so describe the subject fully."},
    4: {"name": "Free", "pad": False, "send": False, "fidelity": "", "soften": None, "guide": "",
        "brief": "Treat the image only as inspiration for what the card shows. Keep who or what the subject "
                 "is, the card's aura and the requested changes, with the epicness its cost tier calls for; "
                 "redesign the rest freely: costume, props, pose, composition, setting, lighting and palette. "
                 "Do not describe the old image's layout or details."},
}
DEFAULT_IMAGINATION = 2
_no_fidelity = set()     # image models that rejected input_fidelity; it is not sent to them again

# Most other cards' art sent along as references in one request (the edits endpoint takes up to 16 images).
MAX_CARD_REFS = 6
WEBP_QUALITY = 90
THUMB_PX = 96

DEFAULT_SETTINGS = {
    "prompt_model": DEFAULT_PROMPT_MODEL,
    "image_model": "",      # empty: the newest gpt-image model on the OpenAI account, on first use
    "image_size": "1024x1536",
    "image_quality": "high",
    "match_tone": True,     # pull each option's brightness levels and saturation toward the original art
}

# No house style: every prompt describes the style of its own image (owner, 2026-12-04). Prompts
# written before that (PROMPT_VERSION 1) used a generic style line and are rewritten from their image
# the next time the card is changed.
PROMPT_VERSION = 2

ROLE = """You write image-generation prompts for the card art of Legion, a fantasy card game. Every
prompt is written for one specific image and describes that image's own look; there is no house
style or template."""

STYLE_RULES = """Style: describe the art style of the image in front of you, specifically and in your own
words for this image:
- shape language (for example blocky planes of colour, broken strokes, soft blended forms, line work),
- edges (hard or soft), how much fine texture and detail there is and where (fur, hair, skin, cloth,
  background), and how surfaces like fur or foliage are built (one flat shape per clump, or many strands),
- the medium, first: for example a hand-painted 2D digital painting with visible brush texture inside
  every shape. Image models read "flat angular planes" as low-poly 3D or flat vector art unless the
  medium is named, so where the image is painted, say so and add "not low-poly 3D, not flat vector".
- brushwork or mark-making, palette (how saturated), value range and contrast, lighting and glow.
- the amount of detail, plainly: how large the strokes are against the whole picture (for example a
  hand is five or six strokes, a face a dozen) and how little small detail there is. Image models add
  fine detail, lighten shadows and grey out colour by default, so say how dark the darks are, how strong
  the contrast is and how saturated the colour is, and that small detail is sparse where it is.
Also name what the style does not have where an image model tends to add it: for example no fine
individual fur strands, no cross-hatching, no smooth gradients on the subject, no photographic detail,
no glossy 3D render. Never use stock phrases ("painterly digital fantasy illustration", "rich oil texture", "highly
detailed", "masterpiece") unless they are exactly true of this image.
Describe the style at exactly the strength it has, neither stronger nor softer: image models exaggerate
style words, so "chunky mosaic" for a softly blocky painting turns into geometric tiling, and "soft,
muted, simple planes" for a crisp, contrasty painting turns into a bland low-poly render. No intensifiers
(chunky, heavy, bold, dramatic) unless the image is exactly that."""

# Owner rule (2026-12-04, card 73): generated art kept coming back harder and busier than the originals.
# Card 73's original measures 12 on the texture scale; its Free options measured 19-22, its style text
# said "flat angular slabs of opaque colour with hard edges" and the image model painted shards everywhere.
RESTRAINT = """Owner rule for every image (2026-12-04): image models paint brushwork harder, more angular and
busier than the words ask, so describe the subject's brushwork one step gentler than the original has
it, without losing the style. Looking at the originals: strokes are visible, but most blend into
neighbours of a similar value and colour; edges are a mix of crisp and soft; forms read first as solid,
lit volumes and the strokes second; broken or angular marks are an accent where a surface has texture
(fur, foliage, rough stone), with calmer, more blended passages on faces, skin, metal, cloth and large
planes. Say it in those terms. Never use the words slab, shard, facet, faceted, mosaic, tile, tiled,
shattered, low-poly, jagged, hard-edged or geometric, and do not stack texture words; one plain phrase on
the brushwork is enough."""

# Owner rule for every prompt, over whatever the original art does: the facets belong on the subject.
# Owner, 2026-12-07: a Free change of card 93 came back warm brown all over (orange and red 64-76% of the
# coloured area against 41% in the original, blues down from 50% to 21-33%): the prompt listed one palette
# for the whole picture, lit it with gold sunlight, and a mostly red series card set the colours.
COLOUR_VARIETY = """Owner rule for every image (2026-12-07): keep colour variety between the parts of the
picture. Each large part keeps its own colour (for example a blue sky, grey stone, green moss, a cream or
gold subject, a red banner), so neighbouring areas differ in hue as well as in value, and the picture keeps
at least the balance of warm and cool colours that the card's original art has. Light may warm or cool what it falls on, but
it never washes the whole picture into one hue: no all-over golden, sepia, amber or monochrome cast, and
the subject is never the same colour as what is behind it. When you describe a palette, say which part
carries which colour; never give one list of colours for the whole picture."""

QUIET_AREAS = """Owner rule for every image (2026-12-04): backgrounds must be calm and not distracting, but
still painted. The background and every large quiet area (sky, clouds, distant buildings and landscape,
walls, floors, open ground) is painted loosely with broad, soft-edged, rounded brush strokes that blend
gently into each other, with lower contrast and less detail than the subject, like the painted backdrop
of a fantasy illustration. A background can and often should hold recognisable things that set the
scene (a ruined tower, a distant army, banners, a village, trees, a stormy coast), each painted as a few
large soft shapes: what keeps it calm is how it is painted, not that it is empty. The brush texture stays visible and soft. It is not angular,
faceted, shard-like, mosaic or tiled, and it is not photographic: no depth-of-field blur, no bokeh, no
realistic fog or lens effects. Any broken or angular brushwork is only on the subject and what it
touches. This holds even where the original art breaks every surface into strokes. Never say "no smooth gradients"
about the whole picture: that applies to the subject at most. Say plainly in the prompt how the
background is painted, in these terms; never call it blurred or out of focus."""

STYLE_VERSION = 9     # older styles (written before the current rules) are written again on next use

SERIES_NOTE = (" Reference images %s are other paintings from the same series, given for style only: match "
               "their painting technique, brushwork, texture and edges. Do not take their colours, palette or "
               "lighting: every colour and the light come only from this prompt. Never paint their subjects, characters, creatures, objects or settings; the content and the "
               "amount of detail come only from this prompt. Take their brushwork at the same strength or "
               "gentler, never harder, more angular or more broken up; use it on the subject only, "
               "and paint the background with broad, soft, blended brush strokes, still hand-painted and never "
               "photographic.")

# Appended to the prompt sent to the image model when the card's original art goes along as a style
# reference; %d is that image's number among the reference images.
STYLE_REF_NOTE = (" Reference image %d is a style reference only: match its painting technique, brushwork, "
                  "texture, edges, palette handling, contrast and lighting, but do not copy its subject, "
                  "characters, pose, setting or composition. How much detail there is comes from this prompt, "
                  "not from the reference. Take its brushwork at the same strength or gentler, never harder, more "
                  "angular or more broken up, and on the subject only: paint the background "
                  "with broad, soft, blended brush strokes, unlike the reference's, still hand-painted and never "
                  "photographic.")

ANCHOR_NOTE = """Art style: the card's art style is fixed by the description below, written once from the
card's original art. Use it nearly word for word and never strengthen it. Generated images drift toward
harder, more geometric, busier brushwork with every round; never carry that drift into the prompt, even
where the attached image shows it, and follow the owner rule on restraint. Only a different style the owner asks for overrides this, and the
owner's notes on how much detail there should be override the detail level it gives. The owner rule for
quiet areas always applies."""

FORMAT_RULES = """Write one paragraph of plain prose, 100-220 words, with no headings, quotation marks or
preamble. Start with the subject; cover subject, pose, setting, lighting, palette, mood and the style as
above, and say it is a vertical 2:3 portrait composition. End with: no text, no frame, no border. The
image must never contain text, letters, numbers, card frames, borders, UI, logos, signatures or
watermarks."""

# How notes become prompts. Learned from card 36: "less handsome, and less detail" came back as scars,
# pitted skin and five texture words, and the image got busier and still handsome.
NOTES_RULES = """Turning the owner's notes into the prompt:
- Write what the new image looks like, never a comparison with the old one ("less", "more", "no longer"):
  the image model never sees the old image or prompt.
- Every object, material and surface word in a prompt becomes painted detail. When the owner asks for
  less detail or a simpler image, name fewer things (the subject, one or two props, the setting in a
  few plain words), leave out surface and texture words (cracked, notched, pitted, scorched, smouldering,
  ornate, intricate, engraved, filigree, embers, sparks, debris) and ask for large simple shapes and big
  areas of plain colour. Do not add new elements the owner did not ask for.
- Change how a person looks through the shapes of the face and body (a broad flat nose, a heavy jaw,
  small deep-set eyes, uneven features, a thick neck), not through surface marks (scars, pores, wrinkles,
  pitted skin, grime), which add detail and leave the face handsome underneath. Image models make faces
  attractive by default, so when the owner wants someone less handsome, say plainly that the face is
  plain, homely and unglamorous.
- Keep the card's presence. When the message gives the card's tier on the owner's cost scale, that tier
  sets how epic the art looks (a 1-cost unit simple and weak, a 3-cost unit strong and epic, a fusion
  very epic). Otherwise keep the current image's presence. A request to tone something down ("less
  epic", "not as large", "calmer") is one step down, never a reversal: the subject stays clearly the
  focus, and the card's aura (menace, power, dread, majesty) stays unless the owner explicitly asks to
  change it. Everything the notes do not mention (mood, scale, presence, palette, drama) stays as it is."""

# Owner preferences for brand-new art only (design/production notes); a change keeps the image as it is.
NEW_ART_PREFS = """Owner preferences for new card art: one clear subject large enough to read at card size, as
epic as its tier on the cost scale (below) calls for, in a scene that makes the card interesting to look
at; the focal point in the middle third so it still reads when the game crops the art to a square
window; a simple lower quarter."""

# Owner rule (2026-12-04): New image prompts were the owner's words made literal and came back as a bare
# subject on an empty backdrop. The owner wants the meaning inferred and the scene built up around it.
NEW_ART_BRIEF = """How to turn the owner's notes (or, with none, the card) into a new image: treat them as a brief
to an illustrator, not a script. Work out what the owner means, the idea and the feeling behind the
words, and paint that, then build on it:
- Keep everything the owner names and their vision as they describe it; never replace the subject,
  contradict a note, or change the card's tier.
- Show the idea, not only the noun: "a wolf loyal to its owner" is a moment of loyalty (the wolf
  standing guard over its fallen master, the owner's hand on its neck), not just a wolf.
- Set it somewhere: a place, a moment and a time of day or weather that fit the card's name, text,
  race and element.
- Add two or three supporting or background elements that fit the mood and say something about the
  card or its world (ruins, a distant castle, a camp, banners, crows, other figures far off, a road,
  wreckage), plus one small telling detail near the subject. They support the subject and never
  compete with it.
- Where the notes ask for something plain, simple or minimal, that wins: add little.
Write the prompt as one picture, with the subject first and the setting and extra elements after it."""

# The same owner rule for Loose and Free changes (2026-12-04), within what each level keeps.
CHANGE_BRIEF = """At this level, read the owner's notes as a brief to an illustrator, not a script: work out what
they mean, the idea and the feeling behind the words, and paint that.
- Keep every change the owner asks for, and what this imagination level keeps of the current image; never
  replace the subject, contradict a note, or drop the card's aura or tier.
- Show the idea, not only the noun: "make it a wolf loyal to its owner" is a moment of loyalty (the wolf
  guarding its master, the owner's hand on its neck), not just a wolf.
- Make the scene interesting. Where the current image is a bare subject on a plain or empty backdrop,
  give it a place, a moment and a time of day or weather that fit the card, two or three supporting or
  background elements that fit the mood and say something about the card or its world (ruins, a distant
  castle, a camp, banners, crows, figures far off), and one small telling detail near the subject. Where
  the image already has a setting like that, keep it and make it fit the changes rather than piling more
  on. Supporting elements never compete with the subject.
- Where the notes ask for less detail, something plainer, simpler or emptier, that wins: add nothing."""

PADDED_NOTE = """The image model receives this picture at its current size in the middle of the tall 2:3
frame, with blurred placeholder bands above and below. The prompt must keep the picture in the middle as
it is (apart from the requested changes) and extend the scene naturally upward and downward to fill those
bands, in the same style."""

_card_locks = {}
_card_locks_guard = threading.Lock()
_jobs = {}            # card id -> {"kind": str, "stage": str, "started": float}
_jobs_guard = threading.Lock()
_settings_guard = threading.Lock()
# Jobs (one per card, many cards at once) and the image calls they fan out to run in separate pools,
# so a full job pool can never starve the image calls its jobs are waiting on.
_job_pool = concurrent.futures.ThreadPoolExecutor(max_workers=32)
_img_pool = concurrent.futures.ThreadPoolExecutor(max_workers=48)


# ---------------------------------------------------------------- storage helpers

def _now():
    return dt.datetime.now().isoformat(timespec="seconds")


def _stamp():
    return dt.datetime.now().strftime("%Y%m%d-%H%M%S")


def _lock(cid):
    with _card_locks_guard:
        return _card_locks.setdefault(cid, threading.Lock())


def _write_json(path, data, private=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        json.dump(data, fh, indent=2, ensure_ascii=False)
    if private:
        os.chmod(tmp, 0o600)
    os.replace(tmp, path)


def load_cards():
    with open(CARDS_JSON, encoding="utf-8") as fh:
        cards = json.load(fh)["cards"]
    return {int(c["id"]): c for c in cards}


def art_path(cid):
    return os.path.join(ART_DIR, "%d.webp" % cid)


def art_version(cid):
    p = art_path(cid)
    return int(os.path.getmtime(p)) if os.path.exists(p) else 0


def load_state(cid):
    p = os.path.join(STATE_DIR, "%d.json" % cid)
    if os.path.exists(p):
        with open(p, encoding="utf-8") as fh:
            return json.load(fh)
    return {"id": cid, "prompt": "", "prompt_source": "", "prompt_history": [], "status": "",
            "status_at": "", "rounds": [], "history": [], "last_error": ""}


def save_state(cid, state):
    _write_json(os.path.join(STATE_DIR, "%d.json" % cid), state)


def update_state(cid, fn):
    with _lock(cid):
        st = load_state(cid)
        fn(st)
        save_state(cid, st)
        return st


def set_prompt(st, prompt, source, version=PROMPT_VERSION):
    if st.get("prompt") and st["prompt"] != prompt:
        st.setdefault("prompt_history", []).append(
            {"prompt": st["prompt"], "source": st.get("prompt_source", ""), "replaced_at": _now()})
    st["prompt"] = prompt
    st["prompt_source"] = source
    st["prompt_v"] = version


def load_settings():
    s = dict(DEFAULT_SETTINGS)
    if os.path.exists(SETTINGS):
        with open(SETTINGS, encoding="utf-8") as fh:
            s.update(json.load(fh))
    return s


def save_settings(s):
    _write_json(SETTINGS, s, private=True)


def api_key():
    k = load_settings().get("api_key", "").strip()
    return k or os.environ.get("OPENAI_API_KEY", "").strip()


def anthropic_key():
    k = load_settings().get("anthropic_key", "").strip()
    return k or os.environ.get("ANTHROPIC_API_KEY", "").strip()


def bfl_key():
    """Black Forest Labs key, for Zoom out (FLUX 3.1 Image masked edits)."""
    k = load_settings().get("bfl_key", "").strip()
    return k or os.environ.get("BFL_API_KEY", "").strip()


def _hint(k, saved):
    if not k:
        return ""
    return "%s…%s (%s)" % (k[:6], k[-4:], "saved" if saved else "env")


def key_hint():
    return _hint(api_key(), bool(load_settings().get("api_key")))


def anthropic_hint():
    return _hint(anthropic_key(), bool(load_settings().get("anthropic_key")))


def bfl_hint():
    return _hint(bfl_key(), bool(load_settings().get("bfl_key")))


def _backup_order(name):
    """Sort key: by time, and "20261204-185403.webp" before "20261204-185403-2.webp"."""
    m = re.match(r"(\d{8}-\d{6})(?:-(\d+))?\.webp$", name)
    return (m.group(1), int(m.group(2) or 1)) if m else (name, 0)


def backups(cid, newest_first=True):
    d = os.path.join(BACKUP_DIR, str(cid))
    if not os.path.isdir(d):
        return []
    return sorted((f for f in os.listdir(d) if f.endswith(".webp")), key=_backup_order, reverse=newest_first)


# ---------------------------------------------------------------- OpenAI

class ApiError(Exception):
    pass


def _request(method, path, body=None, headers=None, timeout=360):
    key = api_key()
    if not key:
        raise ApiError("No OpenAI API key. Add one in Settings.")
    h = {"Authorization": "Bearer " + key}
    h.update(headers or {})
    req = urllib.request.Request(OPENAI + path, data=body, method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", "replace")
        try:
            msg = json.loads(raw)["error"]["message"]
        except Exception:
            msg = raw[:500]
        raise ApiError("OpenAI %d: %s" % (e.code, msg))
    except urllib.error.URLError as e:
        raise ApiError("Could not reach OpenAI: %s" % e.reason)


def _post_json(path, payload, timeout=360):
    return _request("POST", path, json.dumps(payload).encode("utf-8"),
                    {"Content-Type": "application/json"}, timeout)


def _post_multipart(path, fields, files, timeout=360):
    boundary = "----cas" + uuid.uuid4().hex
    out = io.BytesIO()
    for k, v in fields.items():
        out.write(("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n"
                   % (boundary, k, v)).encode("utf-8"))
    for k, (fname, data, ctype) in files:
        out.write(("--%s\r\nContent-Disposition: form-data; name=\"%s\"; filename=\"%s\"\r\n"
                   "Content-Type: %s\r\n\r\n" % (boundary, k, fname, ctype)).encode("utf-8"))
        out.write(data)
        out.write(b"\r\n")
    out.write(("--%s--\r\n" % boundary).encode("utf-8"))
    return _request("POST", path, out.getvalue(),
                    {"Content-Type": "multipart/form-data; boundary=" + boundary}, timeout)


_models_cache = {"at": 0, "ids": []}


def list_models(force=False):
    if force or time.time() - _models_cache["at"] > 600 or not _models_cache["ids"]:
        data = _request("GET", "/models", timeout=30)
        _models_cache["ids"] = sorted(m["id"] for m in data.get("data", []))
        _models_cache["at"] = time.time()
    return _models_cache["ids"]


def _version_key(mid):
    nums = [float(x) for x in re.findall(r"\d+(?:\.\d+)?", mid)]
    return (nums, -len(mid))


def image_models(ids):
    return [m for m in ids if "image" in m or m.startswith("dall-e")]


def pick_image_model(ids):
    cands = [m for m in ids if "gpt-image" in m and "mini" not in m]
    if cands:
        return max(cands, key=_version_key)
    return "gpt-image-1"


def models():
    """Settings with the image model filled from the OpenAI account's model list when unset."""
    with _settings_guard:
        s = load_settings()
        if not s.get("prompt_model"):
            s["prompt_model"] = DEFAULT_PROMPT_MODEL
        if not s.get("image_model"):
            s["image_model"] = pick_image_model(list_models())
            save_settings(s)
        return s


def _claude():
    k = anthropic_key()
    # No key saved: the zero-argument client also finds ANTHROPIC_AUTH_TOKEN or an `ant auth login` profile.
    return anthropic.Anthropic(api_key=k, base_url=ANTHROPIC_BASE) if k else anthropic.Anthropic(base_url=ANTHROPIC_BASE)


def claude_models():
    return sorted((m.id for m in _claude().models.list()), reverse=True)


def _image_block(path, max_px=1024):
    im = Image.open(path).convert("RGB")
    im.thumbnail((max_px, max_px), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "JPEG", quality=88)
    return {"type": "image", "source": {"type": "base64", "media_type": "image/jpeg",
                                        "data": base64.standard_b64encode(buf.getvalue()).decode("ascii")}}


def _card_brief(card):
    bits = ["Card: %s (id %s)" % (card.get("name", ""), card.get("id"))]
    cat = card.get("category", "")
    if cat:
        bits.append("Category: " + cat.replace("_", " "))
    if card.get("race"):
        bits.append("Race: " + card["race"])
    if card.get("type"):
        bits.append("Element type: " + card["type"])
    if card.get("atk") is not None:
        bits.append("ATK/DEF: %s/%s" % (card.get("atk"), card.get("def")))
    text = card.get("description") or ""
    if text:
        bits.append("Card text / art notes: " + text)
    return "\n".join(bits)


def chat(content, system):
    """One prompt-writing call to Claude; returns the prompt text."""
    model = models()["prompt_model"]
    extra = {}
    if model in FALLBACK_MODELS:
        # If a safety classifier declines, the API re-runs the request on a fallback model.
        extra = {"betas": ["server-side-fallback-2026-07-01"], "fallbacks": "default"}
    try:
        resp = _claude().beta.messages.create(
            model=model,
            max_tokens=16000,
            system=system,
            messages=[{"role": "user", "content": content}],
            output_config={"effort": "medium"},
            **extra,
        )
    except anthropic.AuthenticationError:
        raise ApiError("Anthropic rejected the API key. Check it in Settings.")
    except anthropic.PermissionDeniedError as e:
        raise ApiError("Anthropic refused the request: %s" % e.message)
    except anthropic.NotFoundError:
        raise ApiError("Anthropic does not know the model %s. Pick another in Settings." % model)
    except anthropic.RateLimitError:
        raise ApiError("Anthropic rate limit reached. Try again shortly.")
    except anthropic.APIStatusError as e:
        raise ApiError("Anthropic %d: %s" % (e.status_code, e.message))
    except anthropic.APIConnectionError:
        raise ApiError("Could not reach Anthropic.")
    except anthropic.AnthropicError as e:   # e.g. no key and no `ant auth login` profile
        raise ApiError("No working Anthropic credentials (%s). Add an Anthropic API key in Settings." % e)
    if resp.stop_reason == "refusal":
        raise ApiError("Claude declined to write this prompt. Reword the notes and try again.")
    text = "".join(b.text for b in resp.content if b.type == "text").strip().strip('"').strip()
    if not text:
        raise ApiError("Claude returned an empty prompt.")
    return text


SYSTEM = "%s\n\n%s\n\n%s\n\n%s\n\n%s\n\n%s\n\n%s" % (ROLE, STYLE_RULES, RESTRAINT, COLOUR_VARIETY, QUIET_AREAS, NOTES_RULES,
                                          FORMAT_RULES)


def style_anchor_path(cid):
    """The card's original art: the oldest backup when the art was replaced, else the current art."""
    olds = backups(cid, newest_first=False)
    if olds:
        return os.path.join(BACKUP_DIR, str(cid), olds[0])
    p = art_path(cid)
    return p if os.path.exists(p) else None


def describe_style(image_path):
    content = [
        {"type": "text", "text": "Describe only the art style of this image, for use inside image-generation "
         "prompts: 3-5 sentences of plain prose, no preamble. Follow the style rules above, including what "
         "the style does not have, the owner rule on restraint, the owner rule on colour variety (in style "
         "terms: how many distinct colours there are, and that the subject, the background and the accents "
         "each keep their own) and the owner rule for quiet areas. This text goes into every prompt for "
         "the card, brand-new concepts included, so it must not carry the picture's content: never name "
         "its objects, creatures, body parts, materials, props or effects (no bark, moss, skull, antlers, "
         "armour, cloak, pods, drips, flames). Say \"the subject\", \"surfaces\", \"edges\", \"the light\", "
         "\"the background\" instead; a hand or a face may be used only as a measure of stroke size.\n\n" +
         tone_facts(image_path) + texture_facts(image_path) + colour_facts(image_path)},
        _image_block(image_path),
    ]
    return chat(content, "%s\n\n%s\n\n%s\n\n%s\n\n%s" % (ROLE, STYLE_RULES, RESTRAINT, COLOUR_VARIETY,
                                                         QUIET_AREAS))


def card_style(cid):
    """The card's fixed style text, written once from its original art and kept in its state, so every
    prompt for the card describes the same style instead of re-reading it from the latest (drifted)
    generation. None when the card has no art at all."""
    st = load_state(cid)
    if st.get("style") and st.get("style_v", 1) >= STYLE_VERSION:
        return st["style"]
    anchor = style_anchor_path(cid)
    if not anchor:
        return None
    _set_stage(cid, "Reading the style")
    style = describe_style(anchor)

    def apply(st):
        st["style"], st["style_from"], st["style_v"] = style, os.path.basename(anchor), STYLE_VERSION
    update_state(cid, apply)
    return style


_texture_cache = {}
_texture_guard = threading.Lock()


def texture(path):
    """How busy an image's brushwork is: mean edge strength of its centre square at 512 px (0 = flat).
    The originals run from about 6 to 41, median 18; card 73's is 12, its Free options were 19-22."""
    try:
        key = (path, os.path.getmtime(path))
    except OSError:
        return None
    with _texture_guard:
        if key in _texture_cache:
            return _texture_cache[key]
    im = Image.open(path).convert("L")
    w, h = im.size
    s = min(w, h)
    im = im.crop(((w - s) // 2, (h - s) // 2, (w - s) // 2 + s, (h - s) // 2 + s)).resize((512, 512))
    v = ImageStat.Stat(im.filter(ImageFilter.FIND_EDGES)).mean[0]
    with _texture_guard:
        _texture_cache[key] = v
    return v


def original_textures():
    """{card id: texture of its original art} for every card with art."""
    out = {}
    for c in load_cards():
        p = style_anchor_path(c)
        t = texture(p) if p else None
        if t is not None:
            out[c] = t
    return out


def texture_facts(path):
    """The original's brushwork busyness against the whole series, in words, for Claude's style text."""
    t = texture(path)
    others = sorted(original_textures().values())
    if t is None or len(others) < 10:
        return ""
    pct = round(100 * sum(1 for v in others if v < t) / len(others))
    word = ("calm: strokes mostly blend, few crisp edges" if pct < 30 else
            "moderate: visible strokes, many of them blended" if pct < 65 else
            "lively: plenty of broken strokes" if pct < 88 else "busy: broken strokes almost everywhere")
    return (" Brushwork, measured: busier than %d%% of the series' original art, so %s. Describe the "
            "brushwork at that strength, then one step gentler as the restraint rule says." % (pct, word))


def series_refs(cid, seed, n=2):
    """Original art of `n` other cards as style references for New image and Free: they share the
    series' style, and with different subjects the image model takes the technique rather than any one
    picture. Chosen from the cards whose originals are closest in brushwork busyness to this card's
    original (same element type preferred), so a calm card is not sent the busiest paintings in the set:
    card 73 (texture 12) was sent cards at 19 and 28 and came back covered in shards. Replaced the
    shuffled-tile swatch, whose tiles came back as a patchwork background (card 59, 2026-12-04)."""
    cards = load_cards()
    kind = cards.get(cid, {}).get("type", "")
    tex = original_textures()
    others = [c for c in tex if c != cid]
    own = tex.get(cid)
    rnd = random.Random(seed)
    if own is None:
        return rnd.sample(others, min(n, len(others)))
    near = lambda pool, k: sorted(pool, key=lambda c: abs(tex[c] - own))[:k]
    same = [c for c in others if kind and cards[c].get("type") == kind]
    pool = near(same, 6) if len(same) >= 6 else near(others, 8)
    return rnd.sample(pool, min(n, len(pool)))


def card_power(card):
    """The card's place on the owner's cost scale (power_scale.json): (cost label, MAX, tier name, look),
    or None when the card has no cost on the scale or the file is missing."""
    try:
        with open(POWER_SCALE, encoding="utf-8") as fh:
            scale = json.load(fh)
    except (OSError, ValueError):
        return None
    kind, cost = card.get("cost_kind") or "", card.get("cost")
    if kind == "fusion":
        big = max(card.get("atk") or 0, card.get("def") or 0) > 20
        key = "over_20" if big else "ritual_or_transform"
        label = "Fusion (ATK or DEF over 20)" if big else "Fusion"
        mx = scale["max"]["fusion"].get(key)
    else:
        if cost is None or kind not in scale["max"]:
            return None
        mx = scale["max"][kind].get(str(cost))
        cat = (card.get("category") or "card").replace("_", " ")
        if cat == kind:                       # spirit / arcane cards: say what they are instead
            cat = "unit" if card.get("atk") is not None else "card"
        label = "%s %s %s" % (cost, {"ap": "AP"}.get(kind, kind.capitalize()), cat)
    if mx is None:
        return None
    for tier in scale["tiers"]:
        if mx <= tier["up_to"]:
            return label, mx, tier["name"], tier["look"]
    tier = scale["tiers"][-1]
    return label, mx, tier["name"], tier["look"]


def power_text(card):
    """The epicness instruction for New image, Loose and Free (owner, 2026-12-04)."""
    p = card_power(card)
    if not p:
        return ""
    label, mx, name, look = p
    top = 40
    return ("\n\nHow epic the art looks is set by the card's cost on the owner's scale: %s, %d of %d, so "
            "the tier is \"%s\": %s. Write the prompt to this tier, whatever the current image looks like. "
            "The owner's notes can move it by a step if they ask." % (label, mx, top, name, look))


def _anchor(style):
    return ("\n\n%s\n\nThe style:\n%s" % (ANCHOR_NOTE, style)) if style else ""


def describe_prompt(card, image_path, style=None):
    content = [
        {"type": "text", "text": _card_brief(card) + "\n\nThis is the card's current art. Write the "
         "prompt that reproduces this exact image: the same subject, pose, setting, palette, lighting "
         "and, above all, the same art style, described precisely. If the image is not already a tall "
         "2:3 portrait, say how the scene continues above and below it." + _anchor(style)},
        _image_block(image_path),
    ]
    return chat(content, SYSTEM)


def _ref_content(refs, base_sent):
    """Message parts showing the referenced cards' art, numbered as the image model will see them."""
    parts = []
    if not refs:
        return parts
    first = 2 if base_sent else 1
    lines = ["Reference images from other cards (the owner mentioned them; the image model receives "
             "them in this order%s):" % (", after the image being changed" if base_sent else "")]
    for n, (rc, _path) in enumerate(refs, first):
        lines.append("- reference image %d: %s (id %s)" % (n, rc.get("name", ""), rc.get("id")))
    lines.append("Use them for what the owner asks (a character, creature, object, pose or style). "
                 "Name what to take from each by its reference image number, and also describe it in "
                 "words so the prompt stands on its own.")
    parts.append({"type": "text", "text": "\n".join(lines)})
    for rc, path in refs:
        parts.append({"type": "text", "text": "%s (id %s):" % (rc.get("name", ""), rc.get("id"))})
        parts.append(_image_block(path, 768))
    return parts


def change_prompt(card, base_prompt, notes, image_path, refs=(), image_sent=True, imagination=DEFAULT_IMAGINATION,
                  padded=False, style=None):
    lvl = IMAGINATION[imagination]
    text = (_card_brief(card) + "\n\nCurrent prompt:\n" + (base_prompt or "(none)") +
            "\n\nRequested changes:\n" + notes + "\n\nRewrite the prompt so the image includes every "
            "requested change. Imagination level %d of 4 (%s): %s" % (imagination, lvl["name"], lvl["brief"]) +
            (_anchor(style) if style else
             " Keep the art style of the image being changed, described as precisely as the current prompt "
             "does (correct the wording wherever it does not match the image), unless the owner asks for a "
             "different style."))
    if padded:
        text += "\n\n" + PADDED_NOTE
    if imagination >= 3:                      # Loose and Free: notes as a brief, epicness from the cost
        text += "\n\n" + CHANGE_BRIEF + power_text(card)
    anchor = style_anchor_path(card.get("id")) if imagination == 4 else None
    if anchor:                                # Free may redesign the palette, but not into one colour
        text += "\n\nThe card's original art." + colour_facts(anchor)
    content = [{"type": "text", "text": text}]
    if image_path:
        content[0]["text"] += (" The attached image is the one being changed%s." %
                               (" (the image model receives it as reference image 1)" if image_sent else ""))
        content.append(_image_block(image_path))
    content += _ref_content(refs, bool(image_path) and image_sent)
    return chat(content, SYSTEM)


def new_prompt(card, notes, refs=(), style_image=None, style=None):
    text = (_card_brief(card) + "\n\nWrite a brand-new prompt for this card's art: a fresh idea "
            "that shows what the card is, not a variation of any existing image.\n\n" + NEW_ART_PREFS +
            "\n\n" + NEW_ART_BRIEF + power_text(card))
    if notes:
        text += "\n\nThe owner's notes for the new image:\n" + notes
    anchor = style_anchor_path(card.get("id"))
    if anchor:
        text += "\n\nThe card's original art." + colour_facts(anchor)
    content = [{"type": "text", "text": text + _anchor(style)}]
    if style_image:
        # Claude sees the current art so it can steer away from it (the image model never gets it).
        content[0]["text"] += ("\n\nThe attached image is the card's current art. The new image must be a "
                               "different concept: a new design for the subject and new motifs, pose, setting "
                               "and composition. Reuse none of its distinctive elements (its creature design, "
                               "props, effects, colour of glow, framing) unless the owner's notes ask for them; "
                               "keep only what the card's name and text require." +
                               ("" if style else " Use the image for its art style, described precisely."))
        content.append(_image_block(style_image))
    return chat(content + _ref_content(refs, False), SYSTEM)


def find_card_mentions(text, cards, exclude=None):
    """Card ids mentioned in `text`, in order: '#123' or a card's name (case-insensitive, whole words,
    longest names first so 'Shen the World Dragon' wins over a shorter name inside it). Only cards
    with art count; `exclude` (the card being worked on) is skipped."""
    found = []
    masked = text or ""
    for m in re.finditer(r"#(\d+)", masked):
        cid = int(m.group(1))
        if cid in cards and cid != exclude and cid not in found and os.path.exists(art_path(cid)):
            found.append((m.start(), cid))
    masked = re.sub(r"#\d+", lambda m: " " * len(m.group(0)), masked)
    by_name = {}
    for cid, c in sorted(cards.items()):
        name = (c.get("name") or "").strip()
        if len(name) >= 4 and os.path.exists(art_path(cid)):
            by_name.setdefault(name.lower(), cid)
    for name in sorted(by_name, key=len, reverse=True):
        cid = by_name[name]
        pat = re.compile(r"(?<![\w])" + re.escape(name) + r"(?![\w])", re.I)
        for m in pat.finditer(masked):
            if cid != exclude and cid not in [f[1] for f in found]:
                found.append((m.start(), cid))
            masked = masked[:m.start()] + " " * (m.end() - m.start()) + masked[m.end():]
    return [cid for _, cid in sorted(found)]


def _tone_points(im):
    """Brightness (0-255) at the 2nd, 25th, 50th, 75th and 98th percentiles."""
    h = im.convert("L").histogram()
    total, run, out, i = sum(h), 0, [], 0
    for q in (0.02, 0.25, 0.5, 0.75, 0.98):
        while i < 255 and run + h[i] < q * total:
            run += h[i]
            i += 1
        out.append(i)
    return out


def _saturation(im):
    small = im.convert("RGB").resize((256, 256))
    return ImageStat.Stat(small.convert("HSV").getchannel("S")).mean[0]


_HUES = ["red", "orange", "yellow", "yellow-green", "green", "teal", "cyan", "sky blue", "blue", "violet",
         "magenta", "pink"]
_HUE_GROUP = {"red": "warm", "orange": "warm", "yellow": "warm", "pink": "warm", "yellow-green": "green",
              "green": "green", "teal": "cool", "cyan": "cool", "sky blue": "cool", "blue": "cool",
              "violet": "purple", "magenta": "purple"}


def colour_facts(path):
    """The original's colour balance in words: how the coloured area splits between warm, green, cool and
    purple hues, and its main hues. Image models drift to one warm cast unless told."""
    im = Image.open(path).convert("RGB")
    im.thumbnail((256, 256))
    bins = [0.0] * 12
    for h, sat, v in im.convert("HSV").getdata():
        if sat > 50 and v > 40:
            bins[h * 12 // 256] += sat
    tot = sum(bins)
    if not tot:
        return " Colour balance, measured: almost no saturated colour."
    groups = {}
    for b, n in zip(bins, _HUES):
        groups[_HUE_GROUP[n]] = groups.get(_HUE_GROUP[n], 0) + b / tot
    split = ", ".join("%s %d%%" % (g, round(100 * groups[g])) for g in ("warm", "green", "cool", "purple")
                      if round(100 * groups.get(g, 0)) >= 1)
    main = ", ".join(n for b, n in sorted(zip(bins, _HUES), reverse=True)[:3] if b / tot >= 0.05)
    return (" Colour balance, measured over the coloured area: %s; main hues %s. Keep at least this "
            "balance between warm and cool colours." % (split, main))


def tone_facts(path):
    """Plain-language measurements of an image's values and colour, for Claude's style description."""
    im = Image.open(path).convert("RGB")
    p2, p25, p50, p75, p98 = _tone_points(im)
    pc = lambda v: "%d%%" % round(v / 2.55)
    key = "dark, low-key" if p50 < 85 else "mid-key" if p50 < 150 else "light, high-key"
    sat = _saturation(im)
    colour = "strongly saturated" if sat > 120 else "moderately saturated" if sat > 70 else "muted"
    return ("Measured from the original art (brightness 0%% = black, 100%% = white): the image is %s, "
            "median brightness %s; the darkest 2%% are at %s%s, the brightest 2%% at %s; half the image lies "
            "between %s and %s. Colour is %s (mean saturation %d%%). Describe values, contrast and colour so "
            "they match these numbers; image models make pictures lighter, flatter and greyer unless told."
            % (key, pc(p50), pc(p2), " (near-black)" if p2 < 20 else "", pc(p98), pc(p25), pc(p75), colour,
               round(sat / 2.55)))


def match_tone(im, ref, strength=0.85):
    """Pulls the image's saturation and brightness levels toward the reference's (the card's original
    art): image models drift lighter, flatter and greyer than the hand-picked originals. Hue and
    composition are untouched; strength 1 matches the five brightness points exactly."""
    ref = ref.convert("RGB")
    src, dst = [0] + _tone_points(im) + [255], [0] + _tone_points(ref) + [255]
    lut = []
    for v in range(256):
        j = 0
        while j < len(src) - 2 and v > src[j + 1]:
            j += 1
        a, b = src[j], src[j + 1]
        t = (v - a) / (b - a) if b > a else 0.0
        target = dst[j] + t * (dst[j + 1] - dst[j])
        lut.append(max(0, min(255, round(v + (target - v) * strength))))
    y, cb, cr = im.convert("YCbCr").split()
    im = Image.merge("YCbCr", (y.point(lut), cb, cr)).convert("RGB")
    so, sr = _saturation(im), _saturation(ref)      # after the levels, which change saturation too
    if so > 1:
        k = max(0.8, min(1.8, sr / so))
        im = ImageEnhance.Color(im).enhance(1 + (k - 1) * strength)
    return im


def _to_card_png(b64, out_path, tone_ref=None):
    im = Image.open(io.BytesIO(base64.b64decode(b64))).convert("RGB")
    w, h = im.size
    target = OUT_W / OUT_H
    if abs(w / h - target) > 0.002:           # cover-crop to exactly 2:3
        if w / h > target:
            nw = round(h * target)
            im = im.crop(((w - nw) // 2, 0, (w - nw) // 2 + nw, h))
        else:
            nh = round(w / target)
            im = im.crop((0, (h - nh) // 2, w, (h - nh) // 2 + nh))
    im = im.resize((OUT_W, OUT_H), Image.LANCZOS)
    if tone_ref:
        im = match_tone(im, Image.open(tone_ref))
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    im.save(out_path, "PNG")


def _png_bytes(path, max_px=1536):
    im = Image.open(path).convert("RGB")
    im.thumbnail((max_px, max_px), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "PNG")
    return buf.getvalue()


def _one_image(prompt, reference_paths, s, fidelity=""):
    """One image: an edit from the reference images when there are any, else a plain generation.
    `fidelity` ("high"/"low") is OpenAI's input_fidelity: how closely the edit keeps the references."""
    if reference_paths:
        fields = {"model": s["image_model"], "prompt": prompt, "n": "1", "size": s["image_size"]}
        if s.get("image_quality") and s["image_quality"] != "auto":
            fields["quality"] = s["image_quality"]
        if fidelity and s["image_model"] not in _no_fidelity:
            fields["input_fidelity"] = fidelity
        key = "image[]" if len(reference_paths) > 1 else "image"
        files = [(key, ("reference%d.png" % (i + 1), _png_bytes(p), "image/png"))
                 for i, p in enumerate(reference_paths)]
        try:
            data = _post_multipart("/images/edits", fields, files)
        except ApiError as e:
            if "input_fidelity" not in fields or "input_fidelity" not in str(e):
                raise
            _no_fidelity.add(s["image_model"])      # this model does not take it: retry without
            fields.pop("input_fidelity")
            data = _post_multipart("/images/edits", fields, files)
    else:
        payload = {"model": s["image_model"], "prompt": prompt, "n": 1, "size": s["image_size"]}
        if s.get("image_quality") and s["image_quality"] != "auto":
            payload["quality"] = s["image_quality"]
        data = _post_json("/images/generations", payload)
    item = (data.get("data") or [{}])[0]
    if item.get("b64_json"):
        return item["b64_json"]
    if item.get("url"):
        with urllib.request.urlopen(item["url"], timeout=120) as r:
            return base64.b64encode(r.read()).decode("ascii")
    raise ApiError("The image model returned no image.")


# ---------------------------------------------------------------- jobs

def _set_stage(cid, stage):
    with _jobs_guard:
        if cid in _jobs:
            _jobs[cid]["stage"] = stage


def start_job(cid, kind, fn):
    with _jobs_guard:
        if cid in _jobs:
            return False
        _jobs[cid] = {"kind": kind, "stage": "", "started": time.time()}

    def run():
        try:
            update_state(cid, lambda st: st.__setitem__("last_error", ""))
            fn()
        except ApiError as e:
            update_state(cid, lambda st: st.__setitem__("last_error", str(e)))
        except Exception as e:     # keep the server alive and tell the page
            traceback.print_exc()
            update_state(cid, lambda st: st.__setitem__("last_error", "%s: %s" % (type(e).__name__, e)))
        finally:
            with _jobs_guard:
                _jobs.pop(cid, None)

    _job_pool.submit(run)
    return True


def job_describe(cid):
    card = load_cards()[cid]
    style = card_style(cid)
    _set_stage(cid, "Reading the art")
    prompt = describe_prompt(card, art_path(cid), style)
    update_state(cid, lambda st: set_prompt(st, prompt, "described"))


def _resolve_reference(cid, ref):
    """'current' -> the game art; 'R/N' -> option N of round R; '' -> none."""
    if not ref:
        return None
    if ref == "current":
        p = art_path(cid)
        return p if os.path.exists(p) else None
    m = re.fullmatch(r"([\w-]+)/(\d+)", ref)
    if not m:
        raise ApiError("Bad reference.")
    st = load_state(cid)
    for r in st.get("rounds", []):
        if r["id"] == m.group(1):
            imgs = r.get("images", [])
            i = int(m.group(2))
            if 0 <= i < len(imgs) and imgs[i]:
                return os.path.join(GEN_DIR, str(cid), imgs[i])
    raise ApiError("That option no longer exists.")


def _ref_prompt(cid, ref):
    """The prompt behind a reference image (the round's prompt, or the card's prompt), or "" when there
    is none or it is stale: written before PROMPT_VERSION with the old generic style line. A prompt
    edited by hand is never stale."""
    st = load_state(cid)
    m = re.fullmatch(r"([\w-]+)/(\d+)", ref or "")
    if m:
        for r in st.get("rounds", []):
            if r["id"] == m.group(1):
                return r.get("prompt", "") if r.get("prompt_v", 1) >= PROMPT_VERSION else ""
        return ""
    if st.get("prompt_source") == "edited by hand" or st.get("prompt_v", 1) >= PROMPT_VERSION:
        return st.get("prompt", "")
    return ""


def _pad_to_card(im):
    """Places the image at its size in the middle of a 2:3 canvas (1024x1536), with a heavily blurred,
    darkened copy of itself filling the bands, so the image model extends the scene instead of
    redrawing it at a new scale. Returns None when it is already about 2:3."""
    w, h = im.size
    if abs(w / h - OUT_W / OUT_H) < 0.02:
        return None
    cw, ch = 1024, 1536
    scale = max(cw / w, ch / h)               # background: cover the canvas, then blur
    bg = im.resize((round(w * scale), round(h * scale)), Image.LANCZOS)
    left, top = (bg.width - cw) // 2, (bg.height - ch) // 2
    bg = bg.crop((left, top, left + cw, top + ch)).filter(ImageFilter.GaussianBlur(48))
    bg = ImageEnhance.Brightness(bg).enhance(0.8)
    fit = min(cw / w, ch / h)                 # foreground: the whole image, as large as fits
    fg = im.resize((round(w * fit), round(h * fit)), Image.LANCZOS)
    bg.paste(fg, ((cw - fg.width) // 2, (ch - fg.height) // 2))
    return bg


def _soften(im, px, blur):
    """OpenAI's image models have no strength setting, so how much of the picture they may change is set
    by how much of it they can see: shrink so the long side is `px`, scale back up, then blur."""
    w, h = im.size
    k = px / max(w, h)
    small = im.resize((max(1, round(w * k)), max(1, round(h * k))), Image.LANCZOS)
    return small.resize((w, h), Image.BICUBIC).filter(ImageFilter.GaussianBlur(blur))


def prepare_reference(src, dst, pad, soften):
    """Writes the copy of the image being changed that the image model receives: padded onto the 2:3
    canvas when `pad` and it is not 2:3 already, then softened when `soften` is given. Returns
    (written, padded); nothing is written when neither applies."""
    im = Image.open(src).convert("RGB")
    canvas = _pad_to_card(im) if pad else None
    if canvas is not None:
        im = canvas
    if soften:
        im = _soften(im, soften["px"], soften["blur"])
    if canvas is None and not soften:
        return False, False
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    im.save(dst, "PNG")
    return True, canvas is not None


def job_generate(cid, mode, notes, ref, imagination, again_round, card_refs):
    cards = load_cards()
    card = cards[cid]
    s = models()
    reference_path = None
    fidelity = ""
    sent_name = ""            # the padded or softened copy of the reference actually sent, when there is one
    softened = False
    prompt_v = PROMPT_VERSION
    rid = _stamp() + "-" + uuid.uuid4().hex[:4]
    if mode == "again":
        st = load_state(cid)
        src = next((r for r in st.get("rounds", []) if r["id"] == again_round), None)
        if not src:
            raise ApiError("That round no longer exists.")
        if src.get("mode") == "crop":
            raise ApiError("A crop has nothing to regenerate.")
        if src.get("mode") == "zoom":
            return job_zoom(cid, src.get("reference", "current"), src.get("notes", ""), src.get("zoom", 0.9))
        prompt, ref, notes = src["prompt"], src.get("reference", ""), src.get("notes", "")
        card_refs = src.get("card_refs", [])
        imagination = src.get("imagination")
        reference_path = _resolve_reference(cid, ref) if ref else None
        if reference_path and src.get("sent_reference"):
            sent = os.path.join(GEN_DIR, str(cid), src["sent_reference"])
            reference_path = sent if os.path.exists(sent) else reference_path
        sent_name = src.get("sent_reference", "")
        softened = bool(reference_path and src.get("softened"))
        prompt_v = src.get("prompt_v", 1)
        if reference_path and imagination in IMAGINATION:
            fidelity = IMAGINATION[imagination]["fidelity"]
        mode_label = src.get("mode", "new")
    else:
        refs = [(cards[r], art_path(r)) for r in card_refs]
        style = card_style(cid)
        if mode == "change":
            image = _resolve_reference(cid, ref)
            base = _ref_prompt(cid, ref)
            if not base and image:
                # Step 1: no prompt yet (or a stale one), so Claude first writes the one behind this image;
                # for the game art the card keeps it.
                _set_stage(cid, "Reading the art")
                base = describe_prompt(card, image, style)
                if ref == "current":
                    update_state(cid, lambda st: set_prompt(st, base, "described"))
            # Step 2: Claude rewrites that prompt with the requested changes. Step 3 (below): OpenAI paints it.
            lvl = IMAGINATION[imagination]
            reference_path = image if lvl["send"] else None
            padded = False
            if reference_path:
                sent_name = "%s-ref.png" % rid
                written, padded = prepare_reference(reference_path, os.path.join(GEN_DIR, str(cid), sent_name),
                                                    lvl["pad"], lvl["soften"])
                if written:
                    reference_path = os.path.join(GEN_DIR, str(cid), sent_name)
                    softened = bool(lvl["soften"])
                else:
                    sent_name = ""
            _set_stage(cid, "Writing the prompt")
            prompt = change_prompt(card, base, notes, image, refs, lvl["send"], imagination, padded, style)
            fidelity = lvl["fidelity"] if reference_path else ""
            if not reference_path:
                ref = ""
            mode_label = "change"
        elif mode == "new":
            _set_stage(cid, "Writing the prompt")
            current = art_path(cid)
            prompt = new_prompt(card, notes, refs, current if os.path.exists(current) else None, style)
            ref = ""
            imagination = None
            mode_label = "new"
        else:
            raise ApiError("Unknown mode.")
    reference_paths = ([reference_path] if reference_path else []) + \
        [art_path(r) for r in card_refs if os.path.exists(art_path(r))]

    # The card's original art goes to the image model as a style reference, since words alone lose the
    # style; not when the image being changed is that original, sent sharp (or padded) already.
    anchor = style_anchor_path(cid)
    style_ref = bool(anchor) and not (ref == "current" and anchor == art_path(cid) and reference_path
                                      and not softened)
    if mode == "again":
        style_ref = bool(anchor) and src.get("style_ref", False)
    send_prompt = prompt
    if softened and imagination in IMAGINATION and IMAGINATION[imagination]["guide"]:
        send_prompt += " " + IMAGINATION[imagination]["guide"]
    # New image and Free must not inherit the original's subject: they get other cards' originals.
    style_cards = []
    if mode == "again":
        series = src.get("style_ref") in ("series", "swatch")
        style_cards = [c for c in src.get("style_cards", []) if os.path.exists(art_path(c))]
        if series and not style_cards:          # rounds made with the old swatch
            style_cards = series_refs(cid, rid)
    else:
        series = mode_label == "new" or imagination == 4
        if series:
            style_cards = series_refs(cid, rid)
    if style_ref and series and style_cards:
        first = len(reference_paths) + 1
        reference_paths += [style_anchor_path(c) for c in style_cards]
        nums = [str(i) for i in range(first, len(reference_paths) + 1)]
        send_prompt += SERIES_NOTE % (" and ".join(nums))
        style_ref = "series"
    elif style_ref and series:
        style_ref = False
        style_cards = []
    elif style_ref:
        reference_paths.append(anchor)
        send_prompt += STYLE_REF_NOTE % len(reference_paths)

    tone_ref = anchor if anchor and load_settings().get("match_tone", True) is not False else None

    n_opts = OPTIONS_PER_ROUND
    if mode_label == "change" and imagination in IMAGINATION:
        n_opts = IMAGINATION[imagination].get("options", OPTIONS_PER_ROUND)
    _set_stage(cid, "Painting 1 option" if n_opts == 1 else "Painting %d options" % n_opts)
    futures = [_img_pool.submit(_one_image, send_prompt, reference_paths, s, fidelity)
               for _ in range(n_opts)]
    images, errors = [], []
    for i, f in enumerate(futures):
        try:
            b64 = f.result()
            name = "%s-%d.png" % (rid, i + 1)
            _to_card_png(b64, os.path.join(GEN_DIR, str(cid), name), tone_ref)
            images.append(name)
        except Exception as e:
            errors.append(str(e))
    if not images:
        raise ApiError(errors[0] if errors else "No images were made.")

    rnd = {"id": rid, "created": _now(), "mode": mode_label, "notes": notes, "reference": ref,
           "card_refs": list(card_refs), "imagination": imagination, "sent_reference": sent_name,
           "style_ref": style_ref, "style_cards": style_cards, "softened": softened,
           "prompt_v": prompt_v, "prompt": prompt, "images": images, "model": s["image_model"],
           "size": "%dx%d" % (OUT_W, OUT_H)}

    def apply(st):
        st.setdefault("rounds", []).insert(0, rnd)
        if errors:
            st["last_error"] = "%d of %d options failed: %s" % (len(errors), n_opts, errors[0])
    update_state(cid, apply)


# ---------------------------------------------------------------- zoom out (owner, 2026-12-07)
# Pulls the camera back without repainting the art: Black Forest Labs' FLUX Outpainting gets the art
# at the size it should sit and where it sits on the 2:3 canvas, and paints only the canvas around it.
# Tried on card 15 (2026-12-07): OpenAI's edits repaint the whole image, art included, so their
# borders never lined up; FLUX 3.1 Image masked edits kept the art but left a hard line at the seam;
# FLUX Outpainting continued the scene across the seam and left the art unchanged.
ZOOM_MIN, ZOOM_MAX = 0.4, 1.0
ZOOM_CANVAS = (1024, 1536)    # the canvas FLUX paints; its answer is scaled to OUT_W x OUT_H for the option
ZOOM_OPTIONS = 1
ZOOM_POLL_SECONDS = 240
BFL_BASE = (os.environ.get("CAS_BFL_BASE") or "https://api.bfl.ai").rstrip("/")
BFL_OUTPAINT = "flux-tools/outpainting-v1"
BFL_DONE_BAD = {"Request Moderated", "Content Moderated", "Error", "Failed", "Task not found"}


def zoom_layout(w, h, zoom, cw, ch):
    """Where an image of w x h sits on a cw x ch canvas at `zoom`: 1 fills the canvas the way the game
    crops it (cover), smaller pulls back. Returns (iw, ih, x, y); x or y is negative when cropped."""
    s = max(cw / w, ch / h) * zoom
    iw, ih = max(1, round(w * s)), max(1, round(h * s))
    return iw, ih, (cw - iw) // 2, (ch - ih) // 2


def _zoom_placement(im, zoom):
    """The art scaled for `zoom` and cropped to the part that lies on the canvas, and the top-left
    corner where it sits there. The rest of the canvas is what gets painted."""
    cw, ch = ZOOM_CANVAS
    iw, ih, x, y = zoom_layout(im.width, im.height, zoom, cw, ch)
    l, t, r, b = max(x, 0), max(y, 0), min(x + iw, cw), min(y + ih, ch)
    if (l, t, r, b) == (0, 0, cw, ch):
        raise ApiError("Nothing to fill at this zoom: pull back further.")
    return im.resize((iw, ih), Image.LANCZOS).crop((l - x, t - y, r - x, b - y)), l, t


def _bfl(method, url, payload=None, timeout=120):
    key = bfl_key()
    if not key:
        raise ApiError("No Black Forest Labs API key. Add one in Settings.")
    h = {"x-key": key, "accept": "application/json"}
    data = None
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        h["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", "replace")
        try:
            d = json.loads(raw)
            msg = d.get("detail") or d.get("message") or raw
            msg = msg if isinstance(msg, str) else json.dumps(msg)[:500]
        except Exception:
            msg = raw[:500]
        raise ApiError("Black Forest Labs %d: %s" % (e.code, msg))
    except urllib.error.URLError as e:
        raise ApiError("Could not reach Black Forest Labs: %s" % e.reason)


def _flux_outpaint(art, left, top, notes=""):
    """One FLUX Outpainting request. Returns the PNG bytes exactly as Black Forest Labs sent them."""
    buf = io.BytesIO()
    art.save(buf, "PNG")
    payload = {"input_image": base64.b64encode(buf.getvalue()).decode("ascii"),
               "width": ZOOM_CANVAS[0], "height": ZOOM_CANVAS[1],
               "reference_offset_x": left, "reference_offset_y": top, "output_format": "png"}
    if notes:                       # optional: the tool needs no prompt; notes steer what the border holds
        payload["prompt"] = notes
    try:
        job = _bfl("POST", "%s/v1/%s" % (BFL_BASE, BFL_OUTPAINT), payload)
    except ApiError as e:
        if "prompt" not in payload or "prompt" not in str(e):
            raise
        payload.pop("prompt")       # this version takes no prompt
        job = _bfl("POST", "%s/v1/%s" % (BFL_BASE, BFL_OUTPAINT), payload)
    poll = job.get("polling_url") or "%s/v1/get_result?id=%s" % (BFL_BASE, job.get("id", ""))
    deadline = time.time() + ZOOM_POLL_SECONDS
    while True:
        time.sleep(1.5)
        res = _bfl("GET", poll)
        status = res.get("status", "")
        if status == "Ready":
            break
        if status in BFL_DONE_BAD:
            raise ApiError("Black Forest Labs: %s" % (res.get("details") or status))
        if time.time() > deadline:
            raise ApiError("Black Forest Labs took too long.")
    url = (res.get("result") or {}).get("sample")
    if not url:
        raise ApiError("Black Forest Labs returned no image.")
    with urllib.request.urlopen(url, timeout=120) as r:      # a signed URL; it needs no key
        return r.read()


def job_zoom(cid, ref, notes, zoom):
    if not bfl_key():
        raise ApiError("No Black Forest Labs API key. Add one in Settings.")
    src = _resolve_reference(cid, ref)
    if not src:
        raise ApiError("There is no art to zoom out from.")
    zoom = max(ZOOM_MIN, min(ZOOM_MAX, float(zoom)))
    im = Image.open(src).convert("RGB")
    art, left, top = _zoom_placement(im, zoom)
    rid = _stamp() + "-" + uuid.uuid4().hex[:4]
    gdir = os.path.join(GEN_DIR, str(cid))
    os.makedirs(gdir, exist_ok=True)
    sent_name = "%s-ref.png" % rid
    art.save(os.path.join(gdir, sent_name), "PNG")
    _set_stage(cid, "Painting the border")
    futures = [_img_pool.submit(_flux_outpaint, art, left, top, notes) for _ in range(ZOOM_OPTIONS)]
    images, raws, kept, errors = [], [], [], []
    for i, fut in enumerate(futures):
        try:
            data = fut.result()
            raw = "%s-%d-raw.png" % (rid, i + 1)            # Black Forest Labs' file, byte for byte
            with open(os.path.join(gdir, raw), "wb") as fh:
                fh.write(data)
            out = Image.open(io.BytesIO(data)).convert("RGB")
            if out.size != ZOOM_CANVAS:
                out = out.resize(ZOOM_CANVAS, Image.LANCZOS)
            box = (left, top, left + art.width, top + art.height)
            kept.append(round(ImageStat.Stat(ImageChops.difference(out.crop(box), art).convert("L")).mean[0], 2))
            name = "%s-%d.png" % (rid, i + 1)
            out.resize((OUT_W, OUT_H), Image.LANCZOS).save(os.path.join(gdir, name), "PNG")
            images.append(name)
            raws.append(raw)
        except Exception as e:
            errors.append(str(e))
    if not images:
        raise ApiError(errors[0] if errors else "No images were made.")
    rnd = {"id": rid, "created": _now(), "mode": "zoom", "notes": notes, "reference": ref, "zoom": zoom,
           "card_refs": [], "imagination": None, "sent_reference": sent_name, "style_ref": False,
           "style_cards": [], "softened": False, "prompt_v": PROMPT_VERSION,
           "prompt": notes or "(FLUX Outpainting needs no prompt)", "images": images, "raw": raws,
           "kept_diff": kept, "model": BFL_OUTPAINT, "size": "%dx%d" % (OUT_W, OUT_H)}

    def apply(st):
        st.setdefault("rounds", []).insert(0, rnd)
        if errors:
            st["last_error"] = "%d of %d options failed: %s" % (len(errors), ZOOM_OPTIONS, errors[0])
    update_state(cid, apply)


# ---------------------------------------------------------------- zoom in (owner, 2026-12-07)
# The opposite of Zoom out, with no AI: the art is enlarged on the 2:3 card and cropped where the owner
# dragged it in the preview (centred unless moved). It is
# made at once as a round with one option, which Use puts in the game like any other.
CROP_MIN, CROP_MAX = 1.0, 2.5


def crop_round(cid, ref, zoom, pan=(0.5, 0.5)):
    src = _resolve_reference(cid, ref)
    if not src:
        raise ApiError("There is no art to zoom in on.")
    zoom = max(CROP_MIN, min(CROP_MAX, float(zoom)))
    px, py = (max(0.0, min(1.0, float(v))) for v in pan)
    im = Image.open(src).convert("RGB")
    iw, ih, x, y = zoom_layout(im.width, im.height, zoom, OUT_W, OUT_H)
    # pan: where the crop sits in the enlarged art, 0 = its left / top edge, 0.5 = centred, 1 = right / bottom
    x, y = round((OUT_W - iw) * px), round((OUT_H - ih) * py)
    out = Image.new("RGB", (OUT_W, OUT_H))
    out.paste(im.resize((iw, ih), Image.LANCZOS), (x, y))
    rid = _stamp() + "-" + uuid.uuid4().hex[:4]
    gdir = os.path.join(GEN_DIR, str(cid))
    os.makedirs(gdir, exist_ok=True)
    name = "%s-1.png" % rid
    out.save(os.path.join(gdir, name), "PNG")
    base = _ref_prompt(cid, ref)
    rnd = {"id": rid, "created": _now(), "mode": "crop", "notes": "", "reference": ref, "zoom": zoom,
           "pan": [round(px, 4), round(py, 4)],
           "card_refs": [], "imagination": None, "sent_reference": "", "style_ref": False, "style_cards": [],
           "softened": False, "prompt_v": PROMPT_VERSION if base else 1,
           "prompt": base or "(cropped from the art; no AI)", "images": [name], "model": "crop",
           "size": "%dx%d" % (OUT_W, OUT_H)}
    update_state(cid, lambda st: st.setdefault("rounds", []).insert(0, rnd))


# ---------------------------------------------------------------- actions without OpenAI

def backup_current(cid):
    src = art_path(cid)
    if not os.path.exists(src):
        return ""
    d = os.path.join(BACKUP_DIR, str(cid))
    os.makedirs(d, exist_ok=True)
    name = "%s.webp" % _stamp()
    n = 1
    while os.path.exists(os.path.join(d, name)):
        n += 1
        name = "%s-%d.webp" % (_stamp(), n)
    shutil.copy2(src, os.path.join(d, name))
    return name


def accept_option(cid, round_id, index):
    with _lock(cid):
        st = load_state(cid)
        rnd = next((r for r in st.get("rounds", []) if r["id"] == round_id), None)
        if not rnd or not (0 <= index < len(rnd["images"])):
            raise ApiError("That option no longer exists.")
        src = os.path.join(GEN_DIR, str(cid), rnd["images"][index])
        backup = backup_current(cid)
        im = Image.open(src).convert("RGB")
        tmp = art_path(cid) + ".tmp.webp"
        im.save(tmp, "WEBP", quality=WEBP_QUALITY, method=6)
        os.replace(tmp, art_path(cid))
        prev_prompt, prev_source, prev_v = st.get("prompt", ""), st.get("prompt_source", ""), st.get("prompt_v", 1)
        set_prompt(st, rnd["prompt"], "accepted option", rnd.get("prompt_v", 1))
        st["status"] = "replaced"
        st["status_at"] = _now()
        st.setdefault("history", []).insert(0, {"at": _now(), "action": "replaced", "round": round_id,
                                                 "option": index + 1, "backup": backup,
                                                 "prev_prompt": prev_prompt, "prev_source": prev_source,
                                                 "prev_v": prev_v})
        rnd["accepted"] = index
        save_state(cid, st)
        return st


def restore_backup(cid, name):
    if not re.fullmatch(r"[\w-]+\.webp", name):
        raise ApiError("Bad backup name.")
    src = os.path.join(BACKUP_DIR, str(cid), name)
    if not os.path.exists(src):
        raise ApiError("That backup no longer exists.")
    with _lock(cid):
        st = load_state(cid)
        prev_prompt, prev_source, prev_v = st.get("prompt", ""), st.get("prompt_source", ""), st.get("prompt_v", 1)
        saved = backup_current(cid)
        shutil.copy2(src, art_path(cid))
        os.utime(art_path(cid), None)
        # Bring back the prompt that went with the restored image, when this tool replaced it.
        made = next((h for h in st.get("history", []) if h.get("backup") == name and "prev_prompt" in h), None)
        if made and made["prev_prompt"]:
            set_prompt(st, made["prev_prompt"], made.get("prev_source") or "restored", made.get("prev_v", 1))
        st["status"] = "restored"
        st["status_at"] = _now()
        st.setdefault("history", []).insert(0, {"at": _now(), "action": "restored", "from": name,
                                                 "backup": saved, "prev_prompt": prev_prompt,
                                                 "prev_source": prev_source, "prev_v": prev_v})
        save_state(cid, st)
        return st


def thumb_path(cid):
    src = art_path(cid)
    if not os.path.exists(src):
        return None
    dst = os.path.join(THUMB_DIR, "%d.jpg" % cid)
    if not os.path.exists(dst) or os.path.getmtime(dst) < os.path.getmtime(src):
        os.makedirs(THUMB_DIR, exist_ok=True)
        im = Image.open(src).convert("RGB")
        w, h = im.size
        side = min(w, h)
        im = im.crop(((w - side) // 2, (h - side) // 2, (w + side) // 2, (h + side) // 2))
        im.thumbnail((THUMB_PX, THUMB_PX), Image.LANCZOS)
        im.save(dst, "JPEG", quality=85)
    return dst


# ---------------------------------------------------------------- HTTP

def card_summary(c):
    cid = int(c["id"])
    st = load_state(cid)
    with _jobs_guard:
        job = _jobs.get(cid)
    rounds = st.get("rounds", [])
    return {
        "id": cid, "name": c.get("name", ""), "category": c.get("category", ""),
        "race": c.get("race", ""), "type": c.get("type", ""), "disabled": bool(c.get("disabled")),
        "has_art": os.path.exists(art_path(cid)), "v": art_version(cid),
        "status": st.get("status", ""), "has_prompt": bool(st.get("prompt")),
        "busy": bool(job), "waiting": bool(rounds) and "accepted" not in rounds[0]
        and st.get("status_at", "") < rounds[0]["created"],
        "error": bool(st.get("last_error")),
    }


def original_art(cid):
    """The backup holding the card's original art, when the game now shows something else; else ""."""
    olds = backups(cid, newest_first=False)
    if not olds or not os.path.exists(art_path(cid)):
        return ""
    first = os.path.join(BACKUP_DIR, str(cid), olds[0])
    return "" if filecmp.cmp(first, art_path(cid), shallow=False) else olds[0]


def card_detail(cid):
    cards = load_cards()
    c = cards[cid]
    st = load_state(cid)
    with _jobs_guard:
        job = dict(_jobs[cid]) if cid in _jobs else None
    out = card_summary(c)
    out.update({"card": c, "state": st, "job": job, "backups": backups(cid), "original": original_art(cid)})
    return out


class Handler(http.server.BaseHTTPRequestHandler):
    server_version = "CardArtStudio/1.0"

    def log_message(self, fmt, *args):     # quiet: only errors
        pass

    # -- responses
    def _send(self, code, body, ctype, extra=None):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        extra = dict(extra or {})
        extra.setdefault("Cache-Control", "no-store" if ctype.startswith("application/json") else "max-age=3600")
        for k, v in extra.items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body)

    def _json(self, data, code=200):
        self._send(code, json.dumps(data).encode("utf-8"), "application/json; charset=utf-8")

    def _err(self, msg, code=400):
        self._json({"error": msg}, code)

    def _file(self, path, cache=True):
        if not path or not os.path.isfile(path):
            return self._err("not found", 404)
        ctype = mimetypes.guess_type(path)[0] or "application/octet-stream"
        if path.endswith(".webp"):
            ctype = "image/webp"
        with open(path, "rb") as fh:
            body = fh.read()
        self._send(200, body, ctype, None if cache else {"Cache-Control": "no-store"})

    def _body(self):
        n = int(self.headers.get("Content-Length") or 0)
        if not n:
            return {}
        return json.loads(self.rfile.read(n).decode("utf-8"))

    def _check_origin(self):
        # Refuse cross-site POSTs (another web page talking to this local server).
        origin = self.headers.get("Origin")
        if origin and not re.match(r"^https?://(127\.0\.0\.1|localhost)(:\d+)?$", origin):
            self._err("forbidden origin", 403)
            return False
        return True

    # -- routes
    def do_GET(self):
        url = urllib.parse.urlparse(self.path)
        p = url.path
        try:
            if p in ("/", "/index.html"):
                return self._file(os.path.join(STATIC, "index.html"), cache=False)
            m = re.fullmatch(r"/static/([\w.-]+)", p)
            if m:
                return self._file(os.path.join(STATIC, m.group(1)), cache=False)
            if p == "/api/status":
                return self._json(code_status())
            if p == "/api/cards":
                cards = load_cards()
                return self._json([card_summary(c) for c in sorted(cards.values(), key=lambda c: int(c["id"]))])
            m = re.fullmatch(r"/api/card/(\d+)", p)
            if m:
                cid = int(m.group(1))
                if cid not in load_cards():
                    return self._err("no such card", 404)
                return self._json(card_detail(cid))
            if p == "/api/settings":
                s = load_settings()
                return self._json({"has_key": bool(api_key()), "key_hint": key_hint(),
                                   "has_anthropic_key": bool(anthropic_key()), "anthropic_hint": anthropic_hint(),
                                   "has_bfl_key": bool(bfl_key()), "bfl_hint": bfl_hint(),
                                   "prompt_model": s.get("prompt_model") or DEFAULT_PROMPT_MODEL,
                                   "image_model": s.get("image_model", ""),
                                   "image_size": s.get("image_size", ""), "image_quality": s.get("image_quality", ""),
                                   "match_tone": s.get("match_tone", True) is not False})
            if p == "/api/mentions":
                q = urllib.parse.parse_qs(url.query)
                exclude = int(q.get("card", ["0"])[0] or 0)
                return self._json(find_card_mentions(q.get("text", [""])[0], load_cards(), exclude)[:MAX_CARD_REFS])
            if p == "/api/models":
                out = {"prompt": [], "image": [], "errors": []}
                try:
                    out["image"] = image_models(list_models(force=True))
                except ApiError as e:
                    out["errors"].append(str(e))
                try:
                    out["prompt"] = claude_models()
                except Exception as e:
                    out["errors"].append("Anthropic: %s" % getattr(e, "message", e))
                return self._json(out)
            m = re.fullmatch(r"/art/(\d+)\.webp", p)
            if m:
                return self._file(art_path(int(m.group(1))))
            m = re.fullmatch(r"/thumb/(\d+)\.jpg", p)
            if m:
                return self._file(thumb_path(int(m.group(1))))
            m = re.fullmatch(r"/gen/(\d+)/([\w-]+\.png)", p)
            if m:
                return self._file(os.path.join(GEN_DIR, m.group(1), m.group(2)))
            m = re.fullmatch(r"/backup/(\d+)/([\w-]+\.webp)", p)
            if m:
                return self._file(os.path.join(BACKUP_DIR, m.group(1), m.group(2)))
            return self._err("not found", 404)
        except ApiError as e:
            return self._err(str(e), 502)
        except Exception as e:
            traceback.print_exc()
            return self._err("%s: %s" % (type(e).__name__, e), 500)

    def do_POST(self):
        if not self._check_origin():
            return
        p = urllib.parse.urlparse(self.path).path
        try:
            body = self._body()
            if p == "/api/settings":
                with _settings_guard:
                    s = load_settings()
                    if "api_key" in body:
                        s["api_key"] = str(body["api_key"]).strip()
                        _models_cache["at"] = 0
                    if "anthropic_key" in body:
                        s["anthropic_key"] = str(body["anthropic_key"]).strip()
                    if "bfl_key" in body:
                        s["bfl_key"] = str(body["bfl_key"]).strip()
                    for k in ("prompt_model", "image_model", "image_size", "image_quality"):
                        if k in body:
                            s[k] = str(body[k]).strip()
                    if "match_tone" in body:
                        s["match_tone"] = bool(body["match_tone"])
                    save_settings(s)
                return self._json({"ok": True})
            m = re.fullmatch(r"/api/card/(\d+)/([\w-]+)", p)
            if not m:
                return self._err("not found", 404)
            cid, action = int(m.group(1)), m.group(2)
            cards = load_cards()
            if cid not in cards:
                return self._err("no such card", 404)

            if action == "describe":
                if not os.path.exists(art_path(cid)):
                    return self._err("This card has no art to describe.")
                if not start_job(cid, "describe", lambda: job_describe(cid)):
                    return self._err("This card is already busy.", 409)
                return self._json(card_detail(cid))
            if action == "prompt":
                prompt = str(body.get("prompt", "")).strip()
                st = update_state(cid, lambda st: set_prompt(st, prompt, "edited by hand"))
                return self._json(card_detail(cid))
            if action == "accept-current":
                def acc(st):
                    st["status"] = "accepted"
                    st["status_at"] = _now()
                    st.setdefault("history", []).insert(0, {"at": _now(), "action": "accepted current"})
                update_state(cid, acc)
                return self._json(card_detail(cid))
            if action == "clear-status":
                def clr(st):
                    st["status"] = ""
                    st["status_at"] = _now()
                update_state(cid, clr)
                return self._json(card_detail(cid))
            if action == "dismiss-error":
                update_state(cid, lambda st: st.__setitem__("last_error", ""))
                return self._json(card_detail(cid))
            if action == "crop":
                with _jobs_guard:
                    if cid in _jobs:
                        return self._err("This card is already busy.", 409)
                try:
                    zoom = float(body.get("zoom", 1.1))
                except (TypeError, ValueError):
                    zoom = 1.1
                try:
                    pan = (float(body.get("pan_x", 0.5)), float(body.get("pan_y", 0.5)))
                except (TypeError, ValueError):
                    pan = (0.5, 0.5)
                crop_round(cid, str(body.get("reference", "") or "current"), zoom, pan)
                return self._json(card_detail(cid))
            if action == "generate":
                if not api_key():
                    return self._err("No OpenAI API key. Add one in Settings.")
                mode = body.get("mode", "")
                notes = str(body.get("notes", "")).strip()
                ref = str(body.get("reference", "") or "")
                try:
                    imagination = int(body.get("imagination", DEFAULT_IMAGINATION))
                except (TypeError, ValueError):
                    imagination = DEFAULT_IMAGINATION
                if imagination not in IMAGINATION:
                    imagination = DEFAULT_IMAGINATION
                again = str(body.get("round", "") or "")
                if mode == "zoom":
                    try:
                        zoom = float(body.get("zoom", 0.9))
                    except (TypeError, ValueError):
                        zoom = 0.9
                    if not start_job(cid, "zoom", lambda: job_zoom(cid, ref or "current", notes, zoom)):
                        return self._err("This card is already busy.", 409)
                    return self._json(card_detail(cid))
                if mode == "change" and not notes:
                    return self._err("Say what should change.")
                if mode == "change" and not ref:
                    ref = "current"
                if "card_refs" in body:      # the page's chips (the owner may have removed some)
                    card_refs = [int(r) for r in body["card_refs"]
                                 if int(r) in cards and int(r) != cid and os.path.exists(art_path(int(r)))]
                else:
                    card_refs = find_card_mentions(notes, cards, cid)
                card_refs = list(dict.fromkeys(card_refs))[:MAX_CARD_REFS]
                if not start_job(cid, mode, lambda: job_generate(cid, mode, notes, ref, imagination, again, card_refs)):
                    return self._err("This card is already busy.", 409)
                return self._json(card_detail(cid))
            if action == "accept-option":
                accept_option(cid, str(body.get("round", "")), int(body.get("index", -1)))
                return self._json(card_detail(cid))
            if action == "restore":
                restore_backup(cid, str(body.get("backup", "")))
                return self._json(card_detail(cid))
            return self._err("not found", 404)
        except ApiError as e:
            return self._err(str(e), 400)
        except Exception as e:
            traceback.print_exc()
            return self._err("%s: %s" % (type(e).__name__, e), 500)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--no-browser", action="store_true")
    args = ap.parse_args()
    for d in (STATE_DIR, GEN_DIR, BACKUP_DIR, THUMB_DIR):
        os.makedirs(d, exist_ok=True)
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    url = "http://127.0.0.1:%d/" % args.port
    print("Card Art Studio on %s  (Ctrl+C to stop)" % url, flush=True)
    if not args.no_browser:
        threading.Timer(0.5, lambda: webbrowser.open(url)).start()
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
