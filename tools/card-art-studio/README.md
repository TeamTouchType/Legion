# Card Art Studio

A local website for reviewing Legion's card art and replacing it. Claude writes the image prompts and
OpenAI paints the images.

```bash
tools/card-art-studio/run.sh
```

The first run creates `.venv/` with Pillow and the `anthropic` SDK, then opens http://127.0.0.1:8765/.
Options: `--port 8765`, `--no-browser`.

## Keys

Open Settings (⚙) and paste:

- **Anthropic API key**: Claude writes every prompt (default model `claude-opus-5-5`).
- **OpenAI API key**: paints the images (the newest `gpt-image-*` model on the account unless you pick one).
- **Black Forest Labs API key** (bfl.ai): Zoom out only, painted by FLUX Outpainting.

Keys are saved in `data/settings.json` (git-ignored, readable only by you). They can also come from
`ANTHROPIC_API_KEY` / `OPENAI_API_KEY` / `BFL_API_KEY`. Without an Anthropic key, Claude also works from an
`ant auth login` profile. Keys never reach the browser.

## Using it

- **Left**: every card in `legion/data/cards.json`. Dots: green = accepted, gold = replaced,
  blue = new options waiting, red = last job failed, spinner = working. The bar under the search box
  shows how many cards are done.
- **Card**: the card's art as the game's square window shows it, and the same art cover-cropped to a
  vertical 2:3 card. Once the art has been replaced, the original stays on top and the art now in the
  game is shown below it. **Change** works on the art in the game.
- **Accept**: keeps the current art. Moves to the next card.
- **Change**: say what should change. Claude first writes the prompt behind the image being changed,
  if there is none yet (the card keeps it). Claude then rewrites that prompt with your changes, and
  OpenAI paints three 1000×1500 options from it. Each round's prompt is under its options.
- **Prompts are per image, the style is per card.** There is no house style. The first time a card is
  changed or redrawn, Claude describes the style of the card's *original* art once (the oldest backup,
  or the current art if it was never replaced): shape language, edges, how much texture, brushwork, and
  what the style does not have. That text is kept in the card's state (`style`) and goes into every
  prompt for the card unchanged. Without it, each round re-read the style from the last generated image,
  which the image model had already exaggerated, and the art drifted into harder and harder geometric
  tiling. To have it written again, delete `style` from `data/state/<id>.json`.
- **Style text carries no content.** A card's style text goes into every prompt, new concepts included,
  so it names no objects, creatures, materials or effects ("the subject", "surfaces", "the light").
  On card 60 it said "bark, roots and fungus shelves… luminous pods", and New image painted the same
  monster again.
- **Other cards as the style reference for New image and Free.** Instead of the card's own original
  (whose subject kept coming back), the image model gets the originals of two other cards, labelled as
  paintings from the same series for style only. They are picked from the six cards of the same element
  type (or eight of any type) whose originals are closest in brushwork busyness to this card's original
  (see below), so a calm card is not sent the busiest paintings in the set. Each round keeps its two
  (`style_cards`), so Regenerate uses the same ones. A shuffled-tile swatch was tried first; its tiles
  came back as a patchwork background. They give technique, brushwork, texture and edges only: the
  image model is told not to take their colours, palette or lighting, which come from the prompt.
- **Colour variety is kept.** A Free change of card 93 came back warm brown all over. Orange and red
  were 64-76% of the coloured area, against 41% in the original, and its blues fell from 50% to 21-33%.
  The prompt gave one palette list for the whole picture and lit it with gold sunlight, and a mostly
  red series card set the colours. Every prompt now carries an owner rule:
  - each large part of the picture keeps its own colour (a blue sky, grey stone, green moss, a cream
    subject), so neighbouring areas differ in hue as well as value
  - the picture keeps at least the original's balance of warm and cool colours
  - light may warm or cool things, but never washes everything into one hue (no all-over golden,
    sepia or amber cast), and the subject is never the colour of what is behind it
  - palettes are described part by part, never as one list for the whole picture

  Claude also gets the original's measured colour balance (for example "warm 48%, cool 51%; main hues
  orange, cyan, sky blue") when it writes the card's style text, a New image or a Free change.
- **Brushwork one step gentler than the original.** Image models paint harder, more angular and busier
  strokes than they are asked for. Card 73's original measures 12 on the texture scale (the mean edge
  strength of the centre square at 512 px; the originals run from 6 to 41, median 18). Its Free options
  measured 19–22: its style text said "flat angular slabs with hard edges", and it had been sent
  references at 19 and 28. Now:
  - when Claude writes a card's style, it is told where the original sits among the series' originals
    (calm, moderate, lively or busy)
  - every prompt describes the subject's brushwork one step gentler than that: strokes blend into
    neighbours of similar value, edges mix crisp and soft, forms read first, and broken marks are
    accents on textured surfaces only
  - words that image models turn into shards (slab, shard, facet, mosaic, tiled, jagged, hard-edged,
    geometric…) are never used
  - the image model is told to take a reference's brushwork at the same strength or gentler, never
    harder
- **The original art is also a style reference.** Words alone lose a painted style (a text-only
  prompt came back as flat low-poly 3D), so every round also sends the card's original art to the image
  model, last among the reference images, with a line in the prompt: match its painting technique,
  brushwork, texture, edges, palette and lighting, but not its subject, pose or composition. It is left
  out only when the image being changed is that original already. If your notes ask for a different
  style, this reference still pulls toward the original.
- **Tones are matched to the original.** Image models paint lighter, flatter and greyer than the
  originals (card 8: median brightness 41% against 22%, half the saturation). After painting, each option's
  brightness levels (2nd, 25th, 50th, 75th, 98th percentile) and saturation are pulled 85% of the way to
  the card's original art; hue and content are untouched. Turn it off in Settings ("Match the original's
  tones") for a card that should be lighter than its original.
- **The style text is measured.** When Claude writes a card's style it also gets the original's measured
  brightness, contrast and saturation, and states the detail level (stroke size, how sparse small detail
  is), since image models add detail by default.
- **How epic the art looks follows the card's cost** (New image, Loose and Free). `power_scale.json` holds
  the owner's cost/scale sheet (cost → MAX) and five tiers: humble (MAX up to 10), simple and weak (14),
  capable (20), strong and epic (26), very epic (34–40). Claude is told the card's cost, MAX and tier
  and writes the prompt to it, whatever the current image looks like; your notes can move it a step.
  So 1 AP units look simple and weak, 3 AP units strong and epic, fusions and 3–4 Arcane units very epic.
  Spells, traps and powers use the AP row. Fusions with ATK or DEF over 20 use "Fusion (> 20)". Faithful
  and Close keep the image's own presence. Edit the file to retune; no restart needed.
- **Changes keep the card's presence.** Toning something down ("less epic", "not as large") is one step
  down, never a reversal: the subject stays imposing and fills much of the frame, and the card's aura
  (menace, power, drama) stays unless you ask to change it. Free keeps the aura too. Card 59's "less
  epic" had come back as a small, calm eel in empty water.
- **How notes become prompts.** Claude writes what the new image looks like, never "less" or "more"
  (the image model never sees the old one). For less detail it names fewer things and drops texture
  words (cracked, notched, scorched, embers…), since every word in a prompt gets painted. For a less
  handsome face it changes the shapes (heavy jaw, broad flat nose, uneven features) and says plainly the
  face is plain, rather than adding scars and pitted skin, which add detail and stay handsome
  underneath. Notes about detail override the detail level in the card's fixed style, and the image
  model is told the amount of detail comes from the prompt, not from the style reference.
- **Backgrounds are calm but painted.** Every prompt carries an owner rule: the background and every
  large quiet area (sky, clouds, distant buildings, walls, open ground) is painted loosely with broad,
  soft-edged, rounded strokes that blend gently, with less contrast and detail than the subject (it can hold ruins, trees or a distant army, each as a few large soft shapes), with
  soft visible brush texture: not angular or faceted, and not photographic (no depth-of-field blur,
  bokeh or realistic fog; "out of focus" made the image model paint a photo blur). Broken or angular brushwork is
  only on the subject. The image model is told to use the style reference's brushwork on the subject only.
  Styles saved before the current rules (`style_v` below 9) are written again on their next use.
  Prompts written before per-image prompts (`prompt_v` 1, with a generic style line) are rewritten from
  their image on the next Change, unless they were edited by hand.
- **Imagination** (the slider under your change notes; it remembers your last setting):

  OpenAI's image models have no strength or similarity setting (`input_fidelity` is not used by
  gpt-image-2 and later). So the level sets how much of the picture the image model can see:

  | Level | Claude is told | Image being changed, as OpenAI gets it |
  |---|---|---|
  | Faithful | change only what you asked; keep everything else exactly | sharp |
  | Close (default) | keep subject, composition, pose and palette | softened: shrunk to 128 px, scaled back up, blurred; pose, face, costume and colours read, brushwork and small detail do not |
  | Loose | keep the subject, its look, the overall layout and the mood; pose, details and lighting may change | heavily blurred (40 px): only the rough layout and colour masses |
  | Free | keep only who or what the subject is; redesign everything else | not sent (Claude still sees it) |

  The prompt tells the image model what a softened copy is for and not to copy its blur. Except at
  Faithful on art that was never replaced, the card's original art also goes as a sharp style reference.
  A square image is first placed in the middle of a 1024×1536 canvas at its own size, with blurred bands
  above and below, and Claude asks for the scene to be extended into the bands. The copy sent is saved
  as `data/generations/<id>/<round>-ref.png`. The softening amounts are `soften` in `IMAGINATION` in
  `server.py`.
  Each round is tagged with its level, and Regenerate reuses it. Faithful paints one option instead of
  three, Regenerate included.
  At Loose and Free, your notes are also read as a brief, not a script, as for New image (below):
  - Claude paints what you mean
  - a bare subject on an empty backdrop gets a setting, two or three supporting background elements and
    one telling detail
  - a scene that already has a setting keeps it, adjusted to the changes, without more piled on
  - what the level keeps, the card's aura and the tier all stay, and notes asking for less or plainer win

  Faithful and Close do only what you ask.
- **New image**: Claude writes a whole new concept from the card's name, text and stats (your notes are
  optional), in the card's fixed style. It sees the current art only to steer away from it: a new design,
  motifs, pose, setting and framing. The image model gets two other cards' originals as the style
  reference (see below). Three new options.
  Your notes are a brief, not a script. Claude works out what you mean and paints the idea, not just
  the noun: "a wolf loyal to its owner" becomes a moment of loyalty, such as the wolf guarding its fallen
  master. It then builds the scene around it:
  - a place, time of day or weather that fit the card's name, text, race and element
  - two or three supporting or background elements (ruins, a distant castle, banners, a camp, figures
    far off)
  - one small telling detail near the subject

  Everything you name stays, the subject stays the clear focus, and the cost tier still sets how epic it
  is. Notes asking for something plain or minimal win over this. Prompts may run to 220 words.
- **Zoom out**: pulls the camera back without repainting the art. The slider sets how big the art sits on
  the 2:3 card, and the preview shows the hatched border that will be painted:
  - 100% is the art framed the way the 2:3 crop shows it now, and lower pulls back
  - it starts at 80% and moves in steps of 5; − and + beside it nudge by 1
  - for square art, the tick is full width: the whole picture across the card, centred, with only
    the top and bottom painted

  Zoom out is painted by Black Forest Labs' FLUX Outpainting, not OpenAI. It gets the art scaled to
  the zoom, the 1024 x 1536 canvas size and where the art sits, and paints only the canvas around it.
  It needs no prompt; your optional notes go along as one ("more stormy sky").

  Three ways were tried on card 15 at 80% (2026-12-07):
  - OpenAI edits repaint the whole picture, art included, so the border never lined up
  - FLUX 3.1 Image masked edits kept the art but left a hard straight line at the seam
  - FLUX Outpainting carried the scene across the seam (a wall went on up into an arch) and left the
    art unchanged

  Nothing is blended or repainted on our side. BFL's file is kept byte for byte and shown beside the
  option (tagged BFL); the option is that file scaled to 1000 x 1500. One option. Regenerate repaints
  the border at the same zoom. Options have their own **Zoom out** button too. Each round records
  `kept_diff`: how far the art moved from what was sent (0 = identical).

- **Zoom in**: the opposite of Zoom out, with no AI. The same slider, − / + buttons and preview, from
  100% (the art framed the way the 2:3 crop shows it now) up to 250%, starting at 110%. Drag the art in
  the preview to choose what the crop keeps (double-click centres it again); the position stays put while
  you change the zoom. **Crop** makes a round at once with the art enlarged and cropped where you left
  it, at 1000 x 1500 (the round keeps the position as `pan`); **Use** puts it in the
  game like any option (the old art is backed up). A crop keeps the prompt of the art it came from and
  has no Regenerate. Options have their own **Zoom in** button too. Enlarging softens the art: square
  originals are 768 px, so 150% stretches them about 3x.
- **Options**: **Use** puts that option in the game. **Change** asks for changes to that option.
  **Regenerate** paints three more from the same prompt.
- **Mentioning other cards**: name another card in your notes ("like Shen the World Dragon") or give
  its id ("#21"). That card's art is sent as an extra reference image to Claude and to the image
  model, shown as thumbnails under your notes. Hover one and press ✕ to drop it. Up to 6 cards.
- **Backups**: every replaced image, with Restore. Restoring also brings back that image's prompt.
- Work runs on the server, so several cards can generate at once while you move between them.
  ↑/↓ move through the list.

- **Restart and reload notices**: the page picks up changes on reload, but the server keeps running the
  code it started with. Every 10 seconds the page checks: "Studio updated: restart `run.sh`" when
  `server.py` changed since the server started, and "Page updated" with a Reload button when the page's
  own files changed since it loaded.

## What Use changes

- `legion/assets/art/cards/<id>.webp` becomes the chosen option, a 1000×1500 WebP (quality 90). The
  game cover-crops art into each card's art window, so it works at once. Godot reimports the file the
  next time the editor opens or an export runs (`--import`).
- The previous file is first copied to `data/backups/<id>/<timestamp>.webp`.
- `legion/assets/CREDITS.md` is not updated. Add a line for each batch of new art.

## Files

| Path | What | In git |
|---|---|---|
| `server.py` | local server, OpenAI and Anthropic calls | yes |
| `static/` | the page | yes |
| `power_scale.json` | the owner's cost/scale sheet and the epicness tiers | yes |
| `data/state/<id>.json` | prompt, prompt history, status, option rounds, history | yes |
| `data/generations/<id>/` | every generated option (PNG) | no |
| `data/backups/<id>/` | replaced game art | no |
| `data/thumbs/`, `data/settings.json` | list thumbnails, keys and models | no |

To test without spending credits, point the tool at mock servers with `CAS_OPENAI_BASE` and
`CAS_ANTHROPIC_BASE`.
