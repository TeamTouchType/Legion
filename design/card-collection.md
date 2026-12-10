# Card collection, cosmetics and mastery (owner, 10 Dec 2026, evening)

The record and the shared contract for the card customisation feature. Read this first; every group codes against the
API below. Designs (owner's): `~/Pictures/legion/screens/png/card-customisation.png`, `card-spin.png`,
`card-result-common.png`, `card-result-holographic.png`, `~/Pictures/legion/screens/finishes-borders.png` (+ HTML in
`screens/html/`). Border/finish art: `~/.pencil/documents/bd951d9e-ba7f-439e-b3ef-3b416a8847fa/assets/fx/` (per-Type and
Spell/Trap/Power `*_front.png`, `*_back.png`, `*_band.png`, `*_v4_*`), `borderlib.js`, `customlib.js`, `backlib.js`.
Designs are strong inspiration; consistency with the game's existing UI wins (owner's standing rule).

## Owner's words (verbatim where quoted)

1. "add customisation options to our cards and purchasing specific copies of a card ... a new card-customisation screen
   which has card unlocks, card variants, reward spins, card purchasing etc, please build this screen, as well as adding
   the borders/finishes/etc, the finishes should be animated to glimmer rather than be a fixed image, and the
   holographic effect should be dynamic and swirling."
2. "screens for the card-spin card-result-common and card-result-holographic, you should build these screens along with
   fancy appropriate animations as well as suggesting me sound effects for everything that needs them, the card spin
   wheel should have a small ding every time it ticks over into a new section and we should play that ding manually
   rather than relying on a full long sound effect."
3. "the card borders in finishes-borders please import them and add them to the unlock system, for now just 'play this
   card' and 'win with this card in your deck' as the challenges and use low numbers ... one thing missing from the
   customisation screen is a way to choose which border is used once you've unlocked them."
4. "The alt art versions for now should just be the same art but we track if the alt art was received so we can update
   it later."
5. "when you add a card to your deck it should let you pick from a big modal which of your card variants you want to add
   if you have more than 1"
6. "all cards should be locked by default for a custom deck, you must purchase them to unlock them, and you must purchase
   multiple copies to use multiple in a deck, the draft is still unlimited"
7. "you can add the player icons like we have for the existing player icon options, just crop a card art for each one";
   tier 5 Summon animation: "leave it placeholder in the game but the reward gives you nothing".
8. "Make sure everything is as good as you can make it".

## Rules (decided)

- **Ownership.** A copy is one owned instance of a card with a finish and an art. Custom decks may hold a card at most as
  many times as you own copies of it (any variants). Draft (series and campaign) stays unlimited and needs no ownership.
- **Judgement calls (coordinator, flagged to the owner):** Basic Units stay free and unlimited (every deck needs them and a
  new player owns nothing); the prebuilt Structure decks and the campaign's decks stay playable without ownership (they
  are the game's, not the player's). Existing custom decks are kept; a deck holding cards you don't own (or too many
  copies) shows as incomplete and can't be started until fixed (buy the missing copies or edit).
- **Finishes** (spin odds, data-driven): Common 50%, Foil 30% (silver sparkle, cool sheen), Gilded 15% (an animated golden
  glow sweeps across), Holographic 5% (full rainbow shimmer, dynamic and swirling). All animated, never a fixed image.
- **Alt art:** a separate 10% bonus roll on a spin, **Extra Deck cards only** (Fusion / Arcane / Spirit), in three rarities:
  Rare (foil sparkle), Super (golden shine), Ultra (rainbow shimmer); the alt art copy's rarity follows the finish roll
  (Common/Foil -> Rare, Gilded -> Super, Holographic -> Ultra). For now an alt art copy draws the same art; the copy records
  `art: "alt"` so real alt art can be dropped in later.
- **Prices** (gems, data-driven): Spin 800; Buy a copy 150 (a Common, original-art copy). GemBank is the purse.
- **Card mastery** (per card id, 6 tiers): 1 Bronze border, 2 Player icon (the card's art cropped as a profile icon), 3
  Silver border, 4 Gold border, 5 Summon animation (placeholder: shown, reached, grants nothing yet), 6 Elemental border
  (the card's Type wreath; Spells/Traps/Powers use their category's wreath). Challenges for now: "Play this card" and "Win
  with this card in your deck", low numbers (data-driven). Counted in every real game (bot practice, Versus Bot, online,
  campaign), not the tutorial.
- **Borders:** Standard (default), Bronze, Silver, Gold, Elemental. The player chooses the border per card among those
  unlocked (the missing chooser the owner noted). Elemental borders are living, animated effects.
- **What others see:** your copies' finish/art and your chosen borders show on your cards in every view, including your
  opponent's screen online.

## Contract (API every group uses)

`legion/src/core/card_collection.gd`, `class_name CardCollection` (static, like GemBank; file `user://card_collection.json`,
test path override like the other stores; `revision` bumps on every save; synced through CloudProfile like decks and
gems). Group P1 owns it and lands this API (stubs allowed) FIRST.

```
const FINISHES := ["common", "foil", "gilded", "holo"]
const ALT_RARITIES := ["rare", "super", "ultra"]
const BORDERS := ["standard", "bronze", "silver", "gold", "elemental"]
# A copy: {"uid": String, "id": int, "finish": String, "art": "original"|"alt", "alt_rarity": ""|rare|super|ultra,
#          "t": int (unix), "src": "buy"|"spin"|"grant"}
static func copies_of(id: int) -> Array            # owned copies of card `id`
static func owned_count(id: int) -> int
static func is_free(id: int) -> bool              # Basic Units: true (free, unlimited)
static func deck_limit(id: int) -> int             # copies a custom deck may hold (owned_count, or a big number if free)
static func variants(id: int) -> Array             # distinct variants owned: [{"finish","art","alt_rarity","count","key"}]
static func variant_key(finish: String, art: String, alt_rarity: String) -> String   # e.g. "holo", "alt_super"
static func buy_copy(id: int) -> Dictionary        # spends Prices.buy gems; {} if not enough gems
static func spin(id: int, rng: RandomNumberGenerator = null) -> Dictionary  # spends Prices.spin; the new copy, {} if not enough
static func roll(id: int, rng: RandomNumberGenerator) -> Dictionary         # pure: {"finish","art","alt_rarity"} by the odds
static func odds() -> Dictionary                   # {"common":0.5,...,"alt":0.1} from data
static func prices() -> Dictionary                 # {"spin":800,"buy":150}
# Mastery
static func record_play(id: int) -> void           # one play of card id (a summon / cast / set / Power played)
static func record_win(deck_ids: Array) -> void    # a won game: +1 win for each distinct card id in the deck
static func mastery(id: int) -> Dictionary         # {"plays","wins","tier","next": {"reward","needs":[{"what","have","need"}]}}
static func tier(id: int) -> int                   # 0..6
static func tiers() -> Array                       # the 6 tier definitions from data (reward key, label, thresholds)
static func unlocked_borders(id: int) -> Array     # ["standard", ...]
static func border_of(id: int) -> String           # chosen border (default "standard")
static func set_border(id: int, border: String) -> bool
static func icon_unlocked(id: int) -> bool         # tier >= 2
# signals: static `changed` via a static Signal-like callable list, or a CardCollectionEvents autoload: P1 decides; UI
# groups listen to refresh.
```
Data: `legion/data/card_collection.json` (odds, prices, tiers with thresholds and rewards). Decks: a deck stores, next to
its card ids, which variant each copy uses (`DeckStore` deck dict gains `"variants": {"<id>": [variant_key, ...]}`; old
decks without it = all original Common); P1 adds `DeckStore` helpers `deck_problems(deck) -> Array` (unowned / too many)
and the variant fields; P5 builds the UI on it.

**Card views** (MatchView.card_view, deck/collection card dicts drawn by CardWidget / GiltCardFace) carry, when not
default: `"finish"` (common|foil|gilded|holo), `"art"` ("alt"), `"alt_rarity"`, `"border"`
(standard|bronze|silver|gold|elemental). P1 puts them in match views (each player's deck copies -> each card instance,
visible to both seats); P2 draws them; P3/P4/P5 pass them when they show a card.

## Groups

P1 core data + mastery + decks + net + cloud · P2 card finishes and borders rendering · P3 Customise Card screen (+
border chooser, entry from the card list) · P4 spin + result screens (+ manual tick ding) · P5 collection/deck builder
gating, buy from lists, variant picker modal, player icons. Coordinator: sound suggestions and generation, review.

## Decisions log

(dated lines, by group)
- 2026-12-10 P1: `CardCollection` landed (legion/src/core/card_collection.gd, data legion/data/card_collection.json) with the
  whole contract. Additions beyond the contract: `events().changed` (an Events RefCounted with signal `changed`; connect
  to refresh; `revision` also bumps), `reset_cache()`, `PATH` (test override), `all_copies()`, `alt_allowed(id)`,
  `variant_parts(key)`, `is_variant_key(key)`, `variant_order()`, `resolve_variants(id, count, wanted)`,
  `buy_block_reason(id)` / `spin_block_reason(id)` ("" when allowed), `record_plays({id: n})`,
  `record_win(deck_ids, key := "") -> bool` (key dedupes a repeated game end), `unlocked_rewards(id)`,
  `unlocked_icon_ids()`, `view_keys(finish, art, alt_rarity, border)`, `deck_cosmetics(deck)`, `snapshot()`,
  `merge(remote)`, `has_saved()`, `alt_rarity_of(finish)`. `GemBank.spend(n) -> bool` added.
- 2026-12-10 P1: variant keys are `common|foil|gilded|holo` for original art and `alt_rare|alt_super|alt_ultra` for alt
  art (the key of an alt copy is its rarity; its look is the rarity's: rare = foil sparkle, super = golden shine,
  ultra = rainbow, so `variant_parts("alt_super")` = `{finish: "gilded", art: "alt", alt_rarity: "super"}`). The copy
  still records the finish it rolled.
- 2026-12-10 P1: Basic Units can't be bought (free; `buy_block_reason` says so) but CAN be spun, for their finishes.
  A deck's free cards with no owned variant use Common.
- 2026-12-10 P1: mastery thresholds (data): tier 1 play 1; 2 play 3; 3 play 5 + win 1; 4 play 10 + win 2; 5 play 15 +
  win 3 (Summon animation placeholder, grants nothing); 6 play 20 + win 5. A tier needs every earlier tier too.
  `mastery(id).next.needs` lists only the challenges that tier asks for (tiers 1-2: plays only).
- 2026-12-10 P4: spin screen API (`legion/src/ui/collection/card_spin_screen.gd`, `class_name CardSpinScreen`, a
  full-window Control over the caller): `CardSpinScreen.open(parent: Control, card_id: int, rng: RandomNumberGenerator =
  null) -> CardSpinScreen` spends the spin at once through `CardCollection.spin(card_id, rng)` and plays it; it returns
  null (nothing spent, a "deny" cue) when `CardCollection.spin_block_reason(card_id) != ""`, so callers keep their own
  SPIN button disabled with that reason. Signal `finished(copy: Dictionary)` fires once when the player leaves (Done /
  Claim / Esc) with the LAST copy won (SPIN AGAIN spends again inside the screen; `copies` holds every copy won in
  this visit); the screen then frees itself. Callers refresh from `CardCollection.events().changed` as usual.
- 2026-12-10 P5 (coordination, P3 please read): the Card Details modal (CardInspector) gets a Buy option from P5:
  `opts["buy"] = true` adds a "Buy a copy" button with the gem price to its footer (left of any other button) and the
  pips line under the big card reads "N owned" / "Not owned" / "Free" from CardCollection. P3: add your Customise
  entry as its own opts key (e.g. `opts["customise"] = Callable(id)`) next to it; CardListScreen.inspect_card passes
  both for every card, locked ones included (a locked card still opens its details and so reaches Customise).
- 2026-12-10 P1 (CONTRACT CHANGE, all groups): card VIEW dicts already have an `"art"` key (the art dictionary with
  image paths), so the alt art marker in views is **`"alt_art": true`** (with `"alt_rarity"`), not `"art": "alt"`.
  View keys are therefore `finish`, `alt_art`, `alt_rarity`, `border`, each only when not default
  (`CardCollection.view_keys(finish, art, alt_rarity, border)` builds them). Copy dicts (`copies_of`) keep
  `"art": "original"|"alt"`.

- 2026-12-10 P4 (heads-up for P1/P2): every existing card view already has an `"art"` key (MatchView.def_view /
  summary_view put the card's art id there, an int), so the contract's `"art": "alt"` shares that key. As of 21:xx
  `CardCosmetics.finish_of` calls `String(v.get("art", ""))` and errors on every normal card ("Nonexistent 'String'
  constructor"); use `str(...)` or compare `v.get("art") is String`. Also Godot 4.7 rejects `const float TAU` in
  canvas_card_finish.gdshader / canvas_card_border_elemental.gdshader ("Redefinition of 'TAU'": TAU is built in).
  RESOLVED later the same evening: views now use `"alt_art": true` and both errors are gone.
- 2026-12-11 P6 (card rules back, owner: "slightly redesign the card backs, please follow these designs", design
  "A · Ribbon Headers"): the rules back moved to `legion/src/ui/card/card_rules_back.gd` (`CardRulesBack`;
  `GiltCardFace.draw_rules_back` / `back_plan` / `sub_line` / `_layout_*` forward to it, so every caller and the
  BACK_* constants are unchanged). Each section title sits on a ribbon: a solid colour edge bar, a ribbon of the same
  colour fading out to the right across the text column, the game's existing section icon (Gilt.SECTION_STYLE) in the
  edge colour, the title in spaced Cormorant italic capitals (one line, shrunk then condensed), the body with the
  CardKeywords highlighting as before. Colours (`CardRulesBack.RIBBONS`): the design's five (On Summon silver-grey,
  Start of Turn gold, Once Per Turn amber, Ongoing brown-bronze, On Leave deep red-brown); judgement calls for the rest
  in the same muted metals: On Activation cool steel, Condition slate blue, Tribute Materials violet, Transform plum,
  Cost pale gold, a copy's upgrade stamps bright gilt. The divider under "Race · Type · Category" is now short (32% of
  the column) as in the design. Judgement call: the back keeps its category-tinted gilt frame with the diamonds (the
  design's two examples are Units, whose frame is that gold one) instead of a gold frame for every category, so a
  Spell / Trap / Power / Fusion back still reads as its category. Fit rules unchanged (scale search, boxes, k range);
  the ribbons take a little more height than the old titles, so a few long texts set up to ~10% smaller (mean scale
  over all cards and sizes 1.502 -> 1.497); the fill thresholds of ui_final_card_text_fit_test still hold. The
  layout's height no longer counts a trailing gap after the last section.
- 2026-12-10 P1 (match looks): a custom deck's copy cosmetics travel as the "custom_deck" command's `"looks"`:
  `{"<id>": {"v": [variant key per copy, deck order], "b": border}}` (`CardCollection.deck_looks(deck)`, built by
  `DeckSelectView.custom_command`). The host validates them (`NetSession.sanitize_command` and
  `Series.set_seat_looks` -> `CardCollection.clean_looks`: unknown keys -> Common, alt art only on Extra Deck cards,
  unknown border -> standard, at most 200 ids x 99 copies), keeps them in series cfg `"looks"` (saves keep them) and
  MatchEngine gives each instance a `"look"` that `MatchView.card_view` merges for every viewer (both seats,
  spectators too). Structure decks clear the seat's looks; the bot's deck (J24 bot deck pick) is stripped of them;
  draft and campaign decks have none. Ownership is not re-checked by the host (it cannot see the other player's
  collection); the client gates play.
- 2026-12-10 P1 (mastery counting): StatsObserver also counts mastery, in modes bot, lan, steam, campaign (not the
  tutorial, not scripted series with no mode, never the opponent's seat). A "play" = a card paid from the Hand
  (summon, set, cast, Power) or a unit summoned from the Extra Deck (GameCore.summoned_extra); effect summons from
  other piles don't count. A win = `record_win(deck, "g:<game telemetry id>")` for the local seat's whole deck.
  Online clients count from their own views: MatchView adds `"mastery_plays"` (own seat only) and the client counts
  the increase; wins from the game history (keyed "g:<series id>:<game>", so a re-shown end counts once). A bot
  series still records no statistics (observer `record_stats` false). Caveat: a client that restarts mid-game
  recounts that game's plays so far.
- 2026-12-10 P1 (deck gating): `DeckStore.play_block_reason(deck)` = size caps, then "Incomplete: N card(s) not
  owned." The deck select page (the only place a custom deck is chosen to play: Versus Bot, online, and the J24 bot
  deck pick) uses it as the tile's block reason. Disabled cards and Basic Units never count as missing.
  `DeckStore.deck_problems(deck)` -> `[{id, name, kind: "unowned"|"too_many", have, need}]` in catalogue order;
  `missing_copies(deck)`; `variants_for(deck, id)`; `clean_variants(v, cards)`. `save_deck(name, cards, desc, created,
  variants)` / `rename_deck(..., variants)`: `variants` null keeps the deck's, a Dictionary replaces them. Decks list
  with `"variants"` ({} for old decks); the file only stores it when non-Common.
- 2026-12-10 P1 (gems and cloud): GemBank gains `spend(n) -> bool` and `spent()` (lifetime, [progress] spent).
  The cloud gem rule changed: merged earned (total + spent) max, spent max, total = earned - spent; the old "larger
  total wins" would have given back gems spent offline. The collection syncs in optional profile fields
  `collection` / `collection_enc` (+ `gems_spent`); firebase/firestore.rules and its tests are updated but NOT
  deployed. Until they are, a refused push falls back to the old shape for that launch (profile/decks/gems still back
  up). Buy/spin: the copy is saved first (temp file + rename), then gems are spent; if spending fails the copy is
  removed again; if the save fails nothing is charged. A corrupt collection file is kept as `.corrupt`.
- 2026-12-10 P1 (tests): suites that need an empty collection should point `CardCollection.PATH` at their own file
  and call `CardCollection.reset_cache()` (bot and campaign games in other tests now write mastery to the shared
  TEST_PATH).
- 2026-12-10 P3: the Customise Card screen is `CustomiseCardScreen` (legion/src/ui/collection/customise_card_screen.gd;
  parts in customise_parts.gd, the tier track in mastery_track.gd), opened by `CardListScreen.customise_card(id)` as a
  layer over the card list (the list keeps its scroll, filters and arrow-key card; it takes no input and stops drawing
  while covered), so Back returns exactly where the player was. Entry: a **Customise** button in the Card Details footer
  (`opts["customise"] = Callable(id)`, next to P5's Buy), shown for collectible cards. Left click in the list still does
  nothing (owner Q4, 6 Dec); question for the owner: should a left click now open Customise directly?
- 2026-12-10 P3: layout follows card-customisation.png on the game's top bar (gems only, the menu button) and a
  1600 x 1000 stage like the gem shop. The preview card is 288 x 432 (2:3; a bit smaller than the design's 320 so a
  living Elemental border clears the name line above). Main Deck cards have no ALT ART row / pill / "ORIGINAL ART"
  caption, and their single tile row uses larger tiles centred in the panel. Counters are Plays / Wins (singular at 1).
- 2026-12-10 P3: border chooser = a BORDER row under the preview: five framed chips (the card's art in each metal;
  Elemental in the card's Type / category colour with a running spark). Unlocked chips equip at once (set_border; the
  preview re-frames with a flash and sparks, cue `border_equip`); locked ones are dim with a lock and a tooltip
  "Mastery tier N" + its challenges. The variant tiles show the finish on the standard frame (a worn Elemental border
  spilled over neighbouring tiles); the preview and chips show the border.
- 2026-12-10 P3: preview default = the rarest owned variant (alt art over the same look); Common when none owned. The
  ALT ART segment is disabled (tooltip "No alt art copy yet") until an alt copy is owned. A locked tile is never shown as
  selected; clicking it denies with a shake. SPIN opens `CardSpinScreen.open(self, id)` (loaded by path); on `finished`
  the screen refreshes, previews the last copy won, pulses every won variant's tile and counts the top bar's gems down
  (`GiltTopBar.GemCount.count_from(prev)`, added). BUY: the Common tile swells with a flash, its ×N pill pops to the new
  count, sparks burst, the gem count counts down (cue `card_buy`). Basic Units: Common tile owned with "∞", copies
  line "Free", BUY disabled with P1's reason.
- 2026-12-10 P3: tier 5 (Summon animation) reads "TIER 5 · SOON" on the track and "NEXT UNLOCK · SOON" when next;
  its node tooltip says "(coming soon)". A fully mastered card's box reads "Mastered".
- 2026-12-10 P3 (sounds, coordinator): new Sfx names `card_buy` (borrows reward_pick until its file lands: suggest a
  short coin clink into a soft card slide) and `border_equip` (borrows customise_select: suggest a metallic frame click
  with a small shimmer). Existing cues used: panel_open (open), back, customise_select (preview a tile), tab (art pill),
  deny (locked tile / border, unaffordable), card_hover / ui_hover (tiles, chips), reward_reveal (spin without P4).
  `mastery_tier` is not used here (mastery only changes in games); a post-game tier-up cue would be P1/P4's call.
- 2026-12-10 P4 (spin screen, done): `CardSpinScreen` (+ drawing pieces in `card_spin_fx.gd`, shaders
  `canvas_ui_spin_sheen` for the strip's finished backs and `canvas_ui_spin_title` for the result title). Judgement
  calls: (1) the strip's backs always wear the design's dark "runes" back (gold star compass), not the player's chosen
  card back, so the four finishes read the same for everyone; (2) the strip is random by the odds, but the 14 cards
  before the landing always show at least one Holographic and two Gilded backs, and 35% of the time a rarer card sits
  right beside the landing (a near miss); the landing card itself is always the real result; (3) the run stops a
  little past (70%) or short of the card's centre and settles onto it (never into a neighbour, so never an extra
  tick); 4.3 s ease-out + 0.56 s settle; (4) the tick is "spin_tick" played by hand (`Sfx.play_pitched`, new, outside
  the game-sound limiter), once per card crossing the pointer, at most one sound per 28 ms (the count is exact, only
  very fast crossings share a sound), pitch 0.94 -> 1.2 and -10 -> -4 dB as it slows; (5) an alt art spin lands on the
  ROLLED finish (honest strip), flips into that finish, then the alt beat (1.3 s) turns the title to ALT ART, stamps a
  RARE / SUPER RARE / ULTRA RARE sash on the card and switches the card to its alt variant look (rare = foil etc.);
  (6) result lines: name "<Variant> <Card>" (Common: just the name; alt: "Ultra Alt Art <Card>") and "You now own N
  <variant name>" counting that variant (ticks up by one); the design's "+1 copy ·" prefix is left out (the count
  already shows it); (7) Done for Common, Claim (check icon) for every rarer result, as in the designs; SPIN AGAIN is
  the house primary (line) button with the gem price; without gems it is disabled, the price red, the reason as its
  tooltip; (8) Esc / Enter / Space / pad accept skip during the spin; Esc / pad cancel leave on the result.
  New Sfx names with borrowed fallbacks until the coordinator's files land: spin_tick (slider_tick), spin_start
  (card_shuffle), spin_land (card_slam), reveal_common (card_flip), reveal_foil (reward_reveal), reveal_gilded
  (draft_reveal), reveal_holo (gem_purchase), reveal_alt (spirit_shimmer).
- 2026-12-11 P5 (decisions, flagged to the owner): (1) Buying is one click (the grid's gem-price chip, the Card Details'
  "Buy a copy", "Buy missing" on an incomplete deck), no confirm step: 150 gems, the price always shown beside the button,
  and refused with the deny sound and a shake when the gems are short (price in ember red). (2) Owned cards show "×N"
  muted under the card; their "+ ◆150" chip eases in on hover only (keeps the grid quiet); a locked card shows the chip
  alone. (3) The deck builder reads "n/m in deck" (pale gold when every owned copy is in, ember red when an older deck
  holds more than are owned) and keeps the buy chip out once every copy is in; a refused add shakes, pops the chip and
  toasts the reason. (4) The variant picker lists only variants with a free copy (not the ones already all in the deck);
  one such variant adds directly. Adding from the Card Details closes them and opens the picker. (5) Saving an incomplete
  deck is allowed (a copied Structure deck or an old deck can be planned and bought later); it just cannot start a game.
  In the builder the copies past the owned ones show locked and "Buy missing" sits above Save deck; on the Decks page
  the preview lists the missing cards (each with its chip) in place of the composition charts. (6) Card icons: only
  unlocked ones are listed, under a separate CARD ICONS section of the profile picker (none unlocked: no section; more
  than two rows scroll); crop focal points per card in legion/data/card_icons.json (default centre of the upper third).
  (7) Online, the guest sends its icon id with its cosmetics (`_c2s_cosmetics` "icon") and the host's lobby view carries
  `lobby.icons`; the lobby seats show a card icon's art, else the Steam avatar ("steam"/"" ids). In-game seats show no
  avatars today, so the lobby is where the opponent sees it.
- 2026-12-11 P2 (finishes and borders rendering; flagged to the owner where marked): (1) A finish lights the card
  ART only: CardWidget draws a finished card's art on its own canvas item under the face (CardCosmeticLayers, shader
  `canvas_card_finish`), so the frame, name, cost gem and ATK / DEF are drawn above it exactly as on a Common card and
  are never washed out. The design's holo also tints the frame and badges; we keep them clean for readability
  (owner: "never washing out numbers / name"). Big single-card views (inspect, details, results, customise; faces
  200 px and wider) add the design's outer finish glow (finGlow). (2) Looks: Foil = silvered art, a slow cool sheen
  band (the design's -144.7 deg gradient, drifting ~11 s) and twinkling silver glints + glitter on the light parts;
  Gilded = gold wash and warm tint, a golden shine band sweeping diagonally every 4.6 s, gold glints, a faint breath;
  Holographic = the design's rainbow flowing through a rotating, domain-warped noise swirl, moving light bands and
  pastel glints, tilting with the pointer on a hovered card. Alt art copies look like their rarity (rare foil, super
  gilded, ultra holo) whatever finish they rolled; the view key is `alt_art` (P1). No "ALT ART" mark is drawn on the
  card itself: the designs show it only as screen labels (results / customise: P3 / P4). (3) Borders: Bronze / Silver /
  Gold are drawn from borderlib's recipe (rim straddling the edge in the metal gradient, inner line, corner brackets,
  rivets / crest / jewels, Gold's warm glow) as one vertex-coloured triangle list with a travelling glint shader
  (`canvas_card_border_metal`); they show on the rules back too (the frame stays when the card turns), the finish does
  not. Elemental = the owner's painted wreaths (the `_v4` set the design uses, `_v4c` for Spell and Trap; front and
  back merged into one texture, 640 x 954 webp, legion/assets/art/card_fx/wreath_<type>.webp) placed as the design
  places them, over a thin element rim and glow, alive through `canvas_card_border_elemental` (per type: flow
  distortion, flicker, crackle, light running round the rim, sparks, breath; CardCosmetics.WREATH_FX). A unit with no
  Type wears the Physical wreath. The wreath spills past the card as in the design, on the board too. (4) Motion and
  cost: everything animates on the GPU clock (no per-frame face repaint; tests assert it); reduce motion and faces
  under 64 px (thumbnails) hold a still pose without glints (UIStyle.set_reduce_motion re-applies at once). Perf: a
  real match board of 48 cards, every one Holographic + Elemental, holds the display's 144 Hz cap like the plain board
  (+54 draw calls); 160 hand-size Holographic Elemental cards offscreen also hold it. (5) The match's Card details pane
  art strip shows the card's finish too.
- 2026-12-10 P3 (mastery tier-up notice): `MasteryWatch` (legion/src/core/mastery_watch.gd) keeps a baseline of every
  card's tier (primed in Main._ready); `take()` returns each card whose tier rose since, once (highest tier per card,
  card-id order), and moves the baseline on. `MasteryNotice` (legion/src/ui/collection/mastery_notice.gd) shows them
  only on the end screens, never mid-game: whenever the series overlay changes stage (between games, the campaign's
  rewards, the series result; not for spectators) and when the post-game gem screen opens (series end, campaign run
  end). A plate slides in at the top right (card art framed in the reward's metal, "MASTERY · TIER 3", the card's name,
  "Silver border unlocked"; tier 5 reads "Summon animation · coming soon") with `mastery_tier` (registered in Sfx) and a
  spark burst and light sweep; several queue (one per card, about 3.4 s each; a click sends the shown one on). Not
  clickable to Customise: the end screens are mid-flow (gems to claim, the next game). The layer lives under the
  window root above the screens (z POST_GAME + 1, under the fade) so a queue survives the post-game screen freeing
  itself or the series closing. `MasteryNotice.auto_show` is off in scripted / automated runs (unrelated suites raise
  tiers); the notice's tests and its dev driver turn it on. A tier raised by a cloud merge from another device is
  announced at the next end screen too.
- 2026-12-11 P6 (owner's answers: keep the category frames; the section colours are fine; "the details pane and inspect
  modal should both follow the same design as the card back"): `GiltRulesBlock` (the match's Card details pane and the
  Card Details modal) now titles each section with `GiltRibbonHeader` (legion/src/ui/gilt/gilt_ribbon_header.gd): the
  same edge bar, fading ribbon, icon and spaced italic capitals, its colours, icons and band drawing taken from
  `CardRulesBack.style_of` / `draw_band` (one design, no copied constants); the title is a Label so the panes'
  all_text / count_text still read it. Sized from the pane's body size (ribbon 1.6x, icon and title 0.95x, as the old
  headers). Judgement call: the details' "Activate" ability blocks take On Activation's steel ribbon. Status rows,
  status links, the Transformations button, scrolling and the "\n" bullet lines are untouched.
- 2026-12-11 P6 (owner: "the words damage and heal should not be highlighted in a colour, just the number and sign and
  HP"): `CardKeywords` marks only the signed number and "HP" ("-10 HP" red, "+4 HP" green); "Damage" and "Heal" are
  plain body text, everywhere the highlighter runs (rules back, details pane, Card Details modal; the card fronts print
  no rules text and the log / tooltips do not use it). The key still comes from the sign (- damage, + heal). Also on
  the rules back (TextParagraph) a marked "-10 HP", "+1 AP", "+4 ATK" no longer breaks between number and unit
  (no-break space). Not done in the panes' RichTextLabels: there the visible text must stay byte-equal to the card
  wording for the panes' text lookups, so "-10 / HP" can still wrap across a line there.
