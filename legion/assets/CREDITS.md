# Asset credits

The in-game list (main menu, Options > Credits) is read from `legion/data/credits.json`; keep the two in step.

| Asset | Where | Source | Licence |
|---|---|---|---|
| Card art (188 cards) | `assets/art/cards/<id>.webp` | Legion team, accepted through the card art review tool; imported by `tools/godot/import_card_art.gd` | Project-owned |
| Card art for ids 233-235 (3 Dec 2026) | `assets/art/cards/<id>.webp` | Generated with GPT Image 2.5 (OpenAI Images API, edits with existing Legion card art as style references); picked by the owner from three takes per card | AI-generated output made for Legion; no third-party artwork |
| Card art for ids 210-232 and the renamed 25, 64, 152 (24-25 Nov 2026) | `assets/art/cards/<id>.webp` | Generated with GPT Image 2.5 (OpenAI Images API, edits with existing Legion card art as references, from the owner's art notes where given); picked by the owner from three takes per card (six re-rolled once); 232 reuses a take made for 229 | AI-generated output made for Legion; no third-party artwork |
| Card upgrade stamps (24 Nov 2026) | `assets/art/upgrades/stamp_<key>.png` | Generated with GPT Image 2.5 (OpenAI Images API, transparent background), simplified to icons in three rounds; picked by the owner, trimmed and resized to 256x256 | AI-generated output made for Legion; no third-party artwork |
| Card art for ids 203-209 (19 Nov 2026) | `assets/art/cards/<id>.webp` | Generated with GPT Image 2.5 (OpenAI Images API, edits with existing Legion card art as references: each Soul from its God's art; Zadus redone from the owner's mood reference, described in text); picked by the owner from three takes per card | AI-generated output made for Legion; no third-party artwork |
| Tables Scorched Wastes, Coral Lagoon, Storm Summit (18 Nov 2026) | `assets/art/tables/table_{volcano,lagoon,storm}.jpg` | Generated with GPT Image 2.5 (OpenAI Images API) at 2960x2160, resized to 2967x2156; picked by the owner from two takes per theme | AI-generated output made for Legion; no third-party artwork |
| Card art for ids 198-203 (17 Nov 2026) | `assets/art/cards/<id>.webp` | Generated with GPT Image 2.5 (OpenAI Images API, edits with existing Legion card art as references); picked by the owner from three takes per card (Heretic: a second round) | AI-generated output made for Legion; no third-party artwork |
| Card art for ids 192-197 (10 Nov 2026) | `assets/art/cards/<id>.webp` | Generated with GPT Image 2.5 (OpenAI Images API, edits with existing Legion card art as style references); one of three takes picked by the owner per card, resized to 768x768 WebP | AI-generated output made for Legion; no third-party artwork |
| Table / menu backgrounds, soundtrack | `assets/art/tables/`, `assets/art/menu_background.jpg`, `assets/audio/music/` | Legion team | Project-owned |
| Sound effects | `assets/audio/sfx/` | Generated with ElevenLabs Sound Effects (`eleven_text_to_sound_v2`), Nov 2026; mastered by `tools/sfx_master.py` | ElevenLabs output; commercial use needs a paid ElevenLabs plan at generation time (see `assets/audio/sfx/README.md`) |
| Painted card backs (6) | `assets/art/card_backs/back_<id>.webp` | Generated with GPT Image 2 (`gpt-image-2`, via ElevenLabs), Nov 2026; one take picked per back, resized to 512x768 WebP; the frame and the Violet Sigil are drawn in code (`src/ui/card/card_back.gd`) | AI-generated output made for Legion; no third-party artwork |
| Status icons | `assets/icons/status/*.svg` | [game-icons.net](https://game-icons.net) | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| Persistent-effect icons (10 Dec 2026) | `assets/icons/effects/*.svg` | [game-icons.net](https://game-icons.net) glyphs on Legion's badges (`tools/gen_status_badges.py`) | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| Surface relief maps | `assets/art/materials/*.png` | [ambientCG](https://ambientcg.com) scans, converted by `tools/godot/bake_ui_materials.gd` | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| Card parts, race and type icons (UI redesign, 5 Dec 2026) | `assets/art/card_parts/` | Legion team (owner's card-elements); trimmed and tinted per card category by `tools/card_parts/build_card_parts.py` | Project-owned |
| UI icons (UI redesign, 5 Dec 2026) | `assets/icons/gilt/*.svg` | [Lucide](https://lucide.dev) (outlines taken from the owner's design exports; `_check_*`, `_radio_*`, `_knob` are Legion's own) | [ISC](https://github.com/lucide-icons/lucide/blob/main/LICENSE) |
| Fonts | `assets/fonts/` | Cinzel, Cormorant Garamond, EB Garamond (UI redesign, 5 Dec 2026), Alegreya Sans; Legion Symbols, a subset of Noto Sans Symbols 2 made by `tools/fonts/make_symbols.py` (see the `*-OFL.txt` files) | SIL OFL 1.1 |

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
