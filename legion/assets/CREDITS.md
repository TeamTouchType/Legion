# Asset credits

The in-game list (main menu, Options > Credits) is read from `legion/data/credits.json`; keep the two in step.

One row per tool, service or library (owner, 10 Dec 2026): what it made, where it lives, and its licence. The
in-game list says each once, in short.

| Asset | Where | Source | Licence |
|---|---|---|---|
| Card art, card parts (frames, race, type and category icons), table and menu backgrounds, interface art, soundtrack | `assets/art/`, `assets/art/card_parts/`, `assets/audio/music/` | Legion team (card art accepted through the card art review tool, imported by `tools/godot/import_card_art.gd`; card parts trimmed and tinted per category by `tools/card_parts/build_card_parts.py`, category icons baked by `tools/bake_category_icons.py`) | Project-owned |
| AI-generated art: card art for ids 25, 64, 152 and 192-235 (10 Nov-3 Dec 2026); tables Scorched Wastes, Coral Lagoon, Storm Summit (`table_{volcano,lagoon,storm}.jpg`); card upgrade stamps (`assets/art/upgrades/stamp_<key>.png`); painted card backs (`assets/art/card_backs/back_<id>.webp`) | `assets/art/` | OpenAI GPT Image: GPT Image 2.5 through the OpenAI Images API (card art as edits with existing Legion card art as style references, from the owner's art notes where given; stamps on a transparent background, simplified to icons and resized to 256x256; tables at 2960x2160), and GPT Image 2 (`gpt-image-2`) through ElevenLabs for the six card backs (resized to 512x768 WebP; the frame and the Violet Sigil are drawn in `src/ui/card/card_back.gd`). Every take picked by the owner, usually from three per card | AI-generated output made for Legion; no third-party artwork |
| Sound effects | `assets/audio/sfx/` | ElevenLabs Sound Effects (`eleven_text_to_sound_v2`), Nov-Dec 2026; mastered by `tools/sfx_master.py` | ElevenLabs output; commercial use needs a paid ElevenLabs plan at generation time (see `assets/audio/sfx/README.md`) |
| Status and persistent-effect icons | `assets/icons/status/*.svg`, `assets/icons/effects/*.svg` | [game-icons.net](https://game-icons.net) glyphs (authors below) on Legion's badges (`tools/gen_status_badges.py`) | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| UI icons | `assets/icons/gilt/*.svg` | [Lucide](https://lucide.dev) (outlines taken from the owner's design exports; `_check_*`, `_radio_*`, `_knob` are Legion's own) | [ISC](https://github.com/lucide-icons/lucide/blob/main/LICENSE) |
| Surface relief maps | `assets/art/materials/*.png` | [ambientCG](https://ambientcg.com) scans, converted by `tools/godot/bake_ui_materials.gd` | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| Fonts | `assets/fonts/` | Cinzel, Cormorant Garamond, EB Garamond, Alegreya Sans, Space Grotesk (the Team Touch Type splash); Legion Symbols, a subset of Noto Sans Symbols 2 made by `tools/fonts/make_symbols.py` (see the `*-OFL.txt` files) | SIL OFL 1.1 |
| Engine and Steam | the engine and its export templates; `addons/godotsteam/` | Godot Engine; GodotSteam | MIT |

## Status icons (game-icons.net, CC BY 3.0)

L8 (2026-11-05): the glyphs are composited (dark outline, drop shadow, tinted fill) onto enamelled,
gold-bezelled badges by `tools/gen_status_badges.py`, which writes `badge_<key>.svg` next to them;
`CardStatusIcons` draws the badges. The badge frames, enamels and motifs are Legion's own. The
Paralyse badge uses Legion's own lightning bolt; `paralyse.svg` (crossed-chains) stays as the
plain-token fallback only. Since the final review (2026-11-05) the Cleanse badge uses Legion's own
bold sparkle too (`cleanse.svg` stays as the plain-token fallback). Since 9 Dec 2026 the Shield status (key
`eternal`) uses Legion's own heater shield, drawn by the generator, which also writes it to `eternal.svg`.

| File | Icon | Author |
|---|---|---|
| rune.svg | rune-stone | Lorc |
| retain.svg | anchor | Lorc |
| eternal.svg | shield (Legion's own, drawn by `tools/gen_status_badges.py`; was Lorc's ankh) | Legion |
| pierce.svg | broadhead-arrow | Lorc |
| cleanse.svg | sparkles (fallback only; the badge uses Legion's own sparkle) | Delapouite |
| medic.svg | heart-plus | Zeromancer |
| infiltrate.svg | hood | Lorc |
| nimble.svg | sprint | Lorc |
| reveal.svg | semi-closed-eye | Lorc |
| burn.svg | flame | Carl Olsen |
| paralyse.svg | crossed-chains (fallback only; the badge uses Legion's own bolt) | Lorc |
| curse.svg | pentacle | Skoll |
| poison.svg | death-juice | Darkzaitzev |
| blind.svg | sight-disabled | Skoll |
| debilitate.svg | cracked-shield | Lorc |

## Persistent-effect icons (game-icons.net, CC BY 3.0)

Owner, 10 Dec 2026: the icons beside a player's panel for an effect the Field does not show. `tools/gen_status_badges.py`
sets each glyph on an enamelled badge in the status style (`badge_<key>.svg`, next to the glyph); the frames, enamels
and motifs are Legion's own.

| File | Card | Icon | Author |
|---|---|---|---|
| owlbear.svg | Owlbear Druid | owl | Lorc |
| demented.svg | Demented Apparition | spectre | Lorc |
| succubus.svg | Succubus Harpie | harpy | Lorc |
| instant_grat.svg | Instant Gratification | time-bomb | Lorc |
| dante.svg | Dante | raise-zombie | Skoll |
| delayed_grat.svg | Delayed Gratification | present | Delapouite |

## Surface textures (ambientCG, CC0)

| File | Scan |
|---|---|
| leather.png | Leather032 (creased leather: panels, plates, modals) |
| pebble.png | Leather030 (pebbled leather: card bodies) |
| wood.png | Wood051 (dark wood: screen backdrops) |
| metal.png | Metal009 (brushed metal: buttons, card name plates) |

Rebake: download the 1K-JPG zips, unzip their `_Color.jpg` and `_NormalGL.jpg` into one folder, then
`godot --headless --path legion -s ../tools/godot/bake_ui_materials.gd -- <folder> leather=Leather032 pebble=Leather030 wood=Wood051 metal=Metal009:1.0:0.25:1`.
