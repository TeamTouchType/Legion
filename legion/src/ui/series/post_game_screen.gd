class_name PostGameScreen
extends Control
## The post-game gem screen (owner, 9 Dec 2026, batch 4): VICTORY or DEFEAT over the battlefield, the series line
## ("GAME 2 · BEST OF 3", "You 1 — 1 The Ashen Court"), the ruby in its halo and ring, "+50 GEMS" and Claim.
## Layout, type and colours are the owner's design (Pencil frame "Gilt Post-Game C · Sockets · Victory",
## victory.html, 1600 x 1000), drawn on a 1600 x 1000 stage scaled to fit the window like the other Gilt screens;
## the backdrop and its grade cover the whole window. Defeat is the same layout over the burned-city backdrop, with
## a colder grade and an ash title.
##
## The design's faint balance in the top right is the live gem count (the gem art and the total, in the design's
## "Gem Balance" pill) with the settings cog in a pill to its right, as on the campaign map; the cog opens Settings.
## The ring of little diamonds around the gem turns slowly and the gem's halo breathes (both still under Reduce
## motion).
##
## Claim: the gems are added to GemBank at once (exactly once: on Claim, or when the screen is freed unclaimed, so
## a shown screen's gems are never lost), then they fly one by one from the gem to the count, a fixed
## each leaving sooner after the last than the one before (leave_time: owner, 9 Dec 2026, batch 4, "exponentially
## increase in speed for every gem", so a campaign's few hundred never drag: 50 gems about 2.4 s, 300 about 3.6 s),
## FLIGHT_S each; each arrival adds one to the
## count with a small pulse, and "+50" counts down as they leave. A click, Enter, Space or the gamepad's accept
## button lands the rest at once. Reduce motion: no flight, the count runs up in REDUCED_COUNT_S. A short beat after
## the last gem, `finished` is emitted; the screen then fades out and frees itself (callers need not free it; doing
## so is safe).
##
##   var pg := PostGameScreen.open(parent, {"won": true, "gems": 50, "kicker": "GAME 2 · BEST OF 3",
##       "left": "You", "score": "1 — 1", "right": "The Ashen Court"})
##   pg.finished.connect(go_on)
##
## Options: "won" (bool), "gems" (int), "kicker", "left", "score", "right" (Strings; "" hides one), and the optional
## "key" (String): a payout key for GemBank.add_once (a multiplayer series' seat), so a payout is never made twice,
## or "keys" ({key: gems}, SeriesGems.payout: the series' games still unpaid, GemBank.add_once_many; it wins over "key"
## and a game banked meanwhile, on a way out, is not paid again). "banked" (bool, owner 14 Dec 2026: the tutorial's first
## completion, TutorialReward): the gems were already added to GemBank; the screen only shows them landing (from the
## total less "gems" to the total) and pays nothing.

## The gems have all landed (a beat after the last one); the screen fades out and frees itself next.
signal finished

const STAGE := Vector2(1600, 1000)
const ART_DIR := "res://assets/art/post_game/"
const BACKDROP_VICTORY := ART_DIR + "backdrop_victory.webp"
const BACKDROP_DEFEAT := ART_DIR + "backdrop_defeat.webp"
## The design's ruby (assets/gem_ruby_t.png of the Pencil document, 512 px) and the small gem of the counts.
const GEM_ART := ART_DIR + "gem_ruby.png"
const GEM_SMALL_ART := ART_DIR + "gem_flight.png"

# ---- design geometry (victory.html, stage px)
## Page fill under the backdrop.
const PAGE_FILL := Color("16110d")
## "Backdrop Grade": an ellipse 55 % x 60 % of the frame at (50 %, 42 %), clear from 20 % out to #0B0908f2.
const GRADE_RADII := Vector2(0.55, 0.60)
const GRADE_CENTRE := Vector2(0.5, 0.42)
const GRADE_EDGE := Color("0b0908f2")
const GRADE_INNER_STOP := 0.2
## "Centre Light": a radial glow 800 px across, centred at (800, 200).
const CENTRE_LIGHT := Rect2(400, -200, 800, 800)
## "Gem Halo": a radial glow 550 px across behind the gem.
const HALO_RECT := Rect2(525, 269, 550, 550)
## "Halo Ring Inner" (solid, 1.5 px) and "Halo Ring Outer" (dashed, 1 px) with the eight "Halo Diamond"s on it.
const RING_INNER_CENTRE := Vector2(800, 544)
const RING_INNER_R := 137.5
const RING_INNER_W := 1.5
const RING_INNER_COLOR := Color("e6c88666")
const RING_OUTER_CENTRE := Vector2(800.167, 539.583)
const RING_OUTER_R := 183.5
const RING_OUTER_COLOR := Color("e6c88633")
## CSS `dashed` at 1 px as Chrome draws it: about 3 px dashes, 2 px gaps.
const RING_DASH := 3.0
const RING_GAP := 2.0
const DIAMONDS := 8
const DIAMOND_PX := 7.0
const DIAMOND_ALPHA := 0.9
## "Gem": 211 px square, the art contained.
const GEM_RECT := Rect2(694.583, 434, 211, 211)
## Text tops (the CSS boxes' tops) and the rows' gaps.
const TITLE_TOP := 107.0   # the design's 106, plus the 1 px Cinzel's ascent rounds down here
## (The design's 287 and 318, less the 1 px Cormorant's rounded ascent puts the glyphs lower here.)
const KICKER_TOP := 286.0
const SCORE_TOP := 317.0
const SCORE_GAP := 14
const AMOUNT_TOP := 743.0
## The amount's CSS line box (76 px / 76 px) and the gap to GEMS.
const AMOUNT_LINE := 76.0
const AMOUNT_GAP := 14.0
const CLAIM_RECT := Rect2(630, 870, 340, 60)
## The gem count and the cog: the design's "Gem Balance" pill (top 40, 44 tall), right edge at the screens' 48 px
## margin (as the campaign map's stats), the cog pill 12 px to its right.
const BALANCE_TOP := 40.0
const BALANCE_RIGHT := 1552.0
const PILL_H := 44.0
const PILL_GAP := 12
const PILL_FILL := Color("100d0bee")
const PILL_LINE := Color("c9a15e66")
const BALANCE_GEM_PX := 34.0
const BALANCE_TEXT_PX := 17

# ---- type
const TITLE_PX := 84
const TITLE_TRACK := 22.0
const KICKER_PX := 14
const KICKER_TRACK := 5.0
const NAME_PX := 18
const SCORE_PX := 22
const AMOUNT_PX := 76
const AMOUNT_TRACK := 2.0
const GEMS_PX := 18
const GEMS_TRACK := 8.0
const CLAIM_PX := 20
## The kicker and GEMS: the design's Cormorant semibold italic, one step heavier here so the small spaced capitals
## read as heavy as the browser draws them (its text rendering is a little bolder than Godot's at 14-18 px).
const SMALL_ITALIC_WEIGHT := 700

# ---- motion
## Each gem's flight (s). The time between two gems leaving starts at SPAWN_FIRST_S and shrinks by SPAWN_DECAY per gem
## down to SPAWN_MIN_S (leave_time).
const FLIGHT_S := 0.6
const SPAWN_FIRST_S := 0.07
const SPAWN_DECAY := 0.97
const SPAWN_MIN_S := 0.004
## The longest the gems take to land, from Claim to the last landing (owner, 14 Dec 2026: gem rewards doubled, a run's
## ~1,500 gems took about 7 s). Up to max_flights() gems each still fly alone at the pace above; a bigger amount flies
## that many gems, each carrying its share, so the count climbs in bigger steps and lands within this.
const LANDING_MAX_S := 3.0
## The beat between the last gem landing and `finished`.
const END_BEAT_S := 0.55
## Reduce motion: the count runs up in this long, whatever the amount.
const REDUCED_COUNT_S := 0.6
## "+N GEMS" fades out over this when the last gem leaves (it never reads "+0").
const AMOUNT_FADE_S := 0.25
## How fast the "+N GEMS" pair glides to its new centre as N drops (s, exponential).
const AMOUNT_GLIDE_S := 0.08
## The screen's fade in and out.
const FADE_IN_S := 0.45
const FADE_OUT_S := 0.35
## One turn of the diamond ring (s).
const RING_TURN_S := 60.0
## The halo's breath (s per cycle) and its depth.
const BREATH_S := 3.2
const BREATH_DEPTH := 0.16
## A flying gem's size (stage px) and the count's pulse decay (s).
const FLY_PX := 30.0
## The flights' burst and approach keep this far right of the kicker and score line's right edge (stage px).
const TEXT_CLEARANCE := 30.0
const KICK_DECAY_S := 0.09
## The landing tick at most this often (s, on the screen's own clock) and how loud (dB): a soft patter, never a roll. A
## big amount (gems carrying several each, LANDING_MAX_S) spaces its ticks a little wider still (owner, 14 Dec 2026: it
## must not machine-gun); the last landing is louder (LAST_DB).
const TICK_EVERY_S := 0.08
const TICK_EVERY_BIG_S := 0.12
# Owner, 11 Dec 2026: "the little tick sound that plays when you collect gems should be louder" (was -9 dB).
const TICK_DB := -2.0
## The last gem's landing chime (reward_pick), louder than the ticks (owner, 14 Dec 2026).
const LAST_DB := 1.0

## Victory and defeat looks: title gradient (top, middle, bottom; CSS 0deg: light at the bottom), its middle stop
## from the top, the title's glow, the kicker colour, the grade's flat wash, the centre light and the halo stops.
const LOOKS := {
	true: {"title": [Color("a87b3e"), Color("e9c77a"), Color("fff4cf")], "title_mid": 0.5,
		"glow": Color("f0c06a55"), "kicker": Color("f2e4c9"), "wash": Color("0b090840"),
		"light": Color("f0c06a30"), "halo": [Color("ff5a4a55"), Color("f0c06a1a"), Color("f0c06a00")],
		"backdrop": BACKDROP_VICTORY, "title_text": "VICTORY"},
	false: {"title": [Color("5e4644"), Color("a8928c"), Color("efe3de")], "title_mid": 0.45,
		"glow": Color("c8766a40"), "kicker": Color("dcb4aa"), "wash": Color("0a0c1050"),
		"light": Color("c8766a22"), "halo": [Color("ff5a4a40"), Color("c8766a14"), Color("c8766a00")],
		"backdrop": BACKDROP_DEFEAT, "title_text": "DEFEAT"},
}
## The amount's gradient (CSS 0deg: #FFF4CF at the bottom, #E9C77A at 60 %, #A87B3E at the top).
const AMOUNT_GRAD := [Color("a87b3e"), Color("e9c77a"), Color("fff4cf")]
const AMOUNT_MID := 0.4

enum State { READY, CLAIMING, LANDED, LEAVING }

var won := true
var gems := 0
var kicker := ""
var left_name := ""
var score := ""
var right_name := ""
## GemBank.add_once key ("" = a plain add).
var pay_key := ""
## GemBank.add_once_many payouts ({key: gems}; empty = pay_key's rule).
var pay_keys: Dictionary = {}
## The gems are already in GemBank (opts "banked"): shown landing, never added.
var banked := false
var state := State.READY

## The scaled design stage and its parts (tests and dev drivers read them).
var stage: Control
var title: PostGameText
var gem: TextureRect
var halo: TextureRect
var ring: HaloRing
var amount: PostGameText
var claim_button: GiltButton
var count_label: Label
var count_gem: TextureRect
var cog: MenuCog
var flights: FlightLayer

## The count shown (it runs from the total before the claim to the total after it).
var shown_total := 0
## Gems paid (true once GemBank has them).
var committed := false
var _from_total := 0
var _to_total := 0
var _fly_n := 0
var _spawned := 0
var _landed := 0
var _clock := 0.0
var _life := 0.0
var _kick := 0.0
var _gem_kick := 0.0
var _last_tick_t := -100.0
## The screen clock's times of the landing ticks played so far (tests: their spacing).
var tick_times: Array = []
## How many gems fly (flight_count(_fly_n): one per gem up to max_flights(), then each carries a share).
var _flights_n := 0
var _rng := RandomNumberGenerator.new()
var _backdrop: TextureRect
var _grade: Grade
var _amount_row: Control
var _unit: Label
var _unit_size := Vector2.ZERO
var _amount_x := 0.0
var _amount_gone := false
var _count_row: HBoxContainer
var _gem_pill: PanelContainer
var _settle: SceneTreeTimer


## Opens the screen over `parent` (full window) with `opts` (see the header) and returns it.
static func open(parent: Node, opts: Dictionary) -> PostGameScreen:
	var s := PostGameScreen.new()
	s.setup(opts)
	parent.add_child(s)
	return s


## Takes the options (before the screen enters the tree).
func setup(opts: Dictionary) -> void:
	won = bool(opts.get("won", true))
	gems = maxi(0, int(opts.get("gems", 0)))
	kicker = String(opts.get("kicker", ""))
	left_name = String(opts.get("left", "You"))
	score = String(opts.get("score", ""))
	right_name = String(opts.get("right", ""))
	pay_key = String(opts.get("key", ""))
	pay_keys = (opts.get("keys", {}) as Dictionary).duplicate() if opts.get("keys") is Dictionary else {}
	banked = bool(opts.get("banked", false))


func _init() -> void:
	name = "PostGameScreen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = UiLayers.POST_GAME
	_rng.seed = 9122026


func _ready() -> void:
	var look: Dictionary = LOOKS[won]
	var fill := ColorRect.new()
	fill.name = "PageFill"
	fill.color = PAGE_FILL
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)
	_backdrop = TextureRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.texture = load(String(look["backdrop"]))
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_grade = Grade.new(look["wash"])
	add_child(_grade)
	stage = Control.new()
	stage.name = "Stage"
	stage.size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	_build_stage(look)
	resized.connect(_fit)
	_fit()
	shown_total = maxi(0, GemBank.total() - gems) if banked and not committed else GemBank.total()
	_show_count()
	_intro()
	Sfx.play("reward_reveal")
	MasteryNotice.show_pending(self, 1.0)   # card mastery reached (a beat after the title)


func _build_stage(look: Dictionary) -> void:
	var light := _radial("CentreLight", CENTRE_LIGHT, [look["light"], Color(look["light"], 0.0)], [0.0, 1.0])
	stage.add_child(light)
	var hs: Array = look["halo"]
	halo = _radial("GemHalo", HALO_RECT, hs, [0.0, 0.5, 1.0])
	halo.pivot_offset = HALO_RECT.size / 2.0
	stage.add_child(halo)
	ring = HaloRing.new()
	ring.name = "HaloRing"
	ring.size = STAGE
	stage.add_child(ring)
	gem = TextureRect.new()
	gem.name = "Gem"
	gem.texture = load(GEM_ART)
	gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	gem.position = GEM_RECT.position
	gem.size = GEM_RECT.size
	gem.pivot_offset = GEM_RECT.size / 2.0
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(gem)
	# VICTORY / DEFEAT: Cinzel 600, 84 px, 22 px tracking, the look's gradient over the box, drop shadows
	# 0 4px 7px #000 and a 0 0 18px glow.
	title = PostGameText.new(String(look["title_text"]), Gilt.font("h", 600, TITLE_TRACK), TITLE_PX)
	title.name = "Title"
	title.grad = look["title"]
	title.grad_mid = float(look["title_mid"])
	title.shadows = [{"offset": Vector2(0, 4), "blur": 7.0, "color": Color(0, 0, 0, 0.9)},
		{"offset": Vector2.ZERO, "blur": 18.0, "color": look["glow"]}]
	title.trail = TITLE_TRACK
	title.refresh()
	title.position = Vector2(0, TITLE_TOP)
	title.size = Vector2(STAGE.x, title.line_size().y)
	stage.add_child(title)
	var k := Gilt._label(kicker, KICKER_PX, look["kicker"], Gilt.font("l", SMALL_ITALIC_WEIGHT, KICKER_TRACK))
	k.name = "Kicker"
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Centred with its trailing tracking, as CSS centres it.
	k.position = Vector2(-KICKER_TRACK / 2.0, KICKER_TOP)
	k.size = Vector2(STAGE.x, 0)
	k.visible = kicker != ""
	stage.add_child(k)
	stage.add_child(_score_row())
	_amount_row = _amount()
	stage.add_child(_amount_row)
	claim_button = GiltButton.new("Claim", "primary", "", CLAIM_PX)
	claim_button.name = "Claim"
	claim_button.height = CLAIM_RECT.size.y
	claim_button.min_width = CLAIM_RECT.size.x
	claim_button.position = CLAIM_RECT.position
	claim_button.size = CLAIM_RECT.size
	claim_button.pressed.connect(claim)
	stage.add_child(claim_button)
	stage.add_child(_balance())
	flights = FlightLayer.new(self)
	flights.name = "Flights"
	flights.size = STAGE
	stage.add_child(flights)


## A CSS radial gradient (circle) filling `rect`: `cols` at `offs` from the centre (0) to the edge (1).
static func _radial(n: String, rect: Rect2, cols: Array, offs: Array) -> TextureRect:
	var t := TextureRect.new()
	t.name = n
	t.texture = Grade.radial_texture(cols, offs)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.position = rect.position
	t.size = rect.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## "You  1 — 1  The Ashen Court": Cormorant Garamond bold italic names, the score in Cinzel, centred.
func _score_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "SeriesScore"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", SCORE_GAP)
	row.position = Vector2(0, SCORE_TOP)
	row.size = Vector2(STAGE.x, 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in [["Left", left_name, true], ["Score", score, false], ["Right", right_name, true]]:
		if String(part[1]) == "":
			continue
		var l: Label
		if part[2]:
			l = Gilt._label(String(part[1]), NAME_PX, Gilt.PARCH, Gilt.font("l", 700, 0.0))
		else:
			l = Gilt._label(String(part[1]), SCORE_PX, Gilt.IVORY, Gilt.font("h", 600, 2.0))
		l.name = String(part[0])
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
	return row


## "+50 GEMS": the amount in gilded Cinzel on a 76 px line, GEMS in spaced italic, both on the line's foot, the pair
## centred. As the amount counts down the pair stays centred (it glides to its new centre, _place_amount); it never
## reads "+0": the group fades out as the last gem leaves (design review 1, M1 and m1).
func _amount() -> Control:
	var row := Control.new()
	row.name = "GemAmount"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size = Vector2(STAGE.x, AMOUNT_LINE)
	row.position = Vector2(0, AMOUNT_TOP)
	row.pivot_offset = Vector2(STAGE.x / 2.0, AMOUNT_LINE)
	amount = PostGameText.new("+%d" % gems, Gilt.font("h", 600, 2.0), AMOUNT_PX)
	amount.name = "Amount"
	amount.align = PostGameText.Align.LEFT
	var ls := amount.line_size()
	# The CSS line box is 76 px; the glyph box (ascent + descent) is centred on it.
	var lead := (ls.y - AMOUNT_LINE) / 2.0
	amount.grad = AMOUNT_GRAD
	amount.grad_mid = AMOUNT_MID
	amount.grad_top = lead
	amount.grad_height = AMOUNT_LINE
	amount.shadows = [{"offset": Vector2(0, 2), "blur": 2.0, "color": Color(0, 0, 0, 0.85)}]
	amount.trail = AMOUNT_TRACK
	amount.refresh()
	var gf := Gilt.font("l", SMALL_ITALIC_WEIGHT, GEMS_TRACK)
	_unit = Gilt._label("GEMS", GEMS_PX, Gilt.GOLD, gf)
	_unit.name = "GemsLabel"
	# Measured from the font (a Label's minimum size is not known before it is in the tree); CSS counts the
	# tracking after the last letter of both.
	_unit_size = Vector2(gf.get_string_size("GEMS", HORIZONTAL_ALIGNMENT_LEFT, -1, GEMS_PX).x, gf.get_height(GEMS_PX))
	amount.position.y = -lead
	row.add_child(amount)
	_unit.position.y = AMOUNT_LINE - _unit_size.y
	_unit.size = _unit_size
	row.add_child(_unit)
	_place_amount(_amount_left())
	_amount_x = amount.position.x
	return row


## The amount's left edge (stage px) that centres "+N GEMS" for the amount shown now.
func _amount_left() -> float:
	var aw := amount.line_size().x + AMOUNT_TRACK
	return (STAGE.x - (aw + AMOUNT_GAP + _unit_size.x + GEMS_TRACK)) / 2.0


## Lays out the amount at `x` and GEMS after it.
func _place_amount(x: float) -> void:
	var aw := amount.line_size().x + AMOUNT_TRACK
	amount.position.x = x
	amount.size = Vector2(aw, amount.line_size().y)
	_unit.position.x = x + aw + AMOUNT_GAP


## Shows `left` gems still to leave: "+N", or (at 0) the group fades out; never "+0".
func _set_left(left: int) -> void:
	if left <= 0:
		_hide_amount()
		return
	amount.text = "+%d" % left
	if UIStyle.reduce_motion:
		_amount_x = _amount_left()
		_place_amount(_amount_x)


func _hide_amount() -> void:
	if _amount_gone:
		return
	_amount_gone = true
	var tw := create_tween()
	tw.tween_property(_amount_row, "modulate:a", 0.0, UIStyle.dur(AMOUNT_FADE_S)).set_trans(Tween.TRANS_SINE)


## The gem count (the design's "Gem Balance" pill: the gem and the total) and the settings cog in its own pill,
## right-aligned at the top right.
func _balance() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Balance"
	row.add_theme_constant_override("separation", PILL_GAP)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_row = row
	_gem_pill = PanelContainer.new()
	_gem_pill.name = "GemBalance"
	_gem_pill.add_theme_stylebox_override("panel", pill_style(8, 16))
	_gem_pill.custom_minimum_size = Vector2(0, PILL_H)
	_gem_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gem_pill.add_child(h)
	count_gem = TextureRect.new()
	count_gem.name = "Gem"
	count_gem.texture = load(GEM_SMALL_ART)
	count_gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	count_gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	count_gem.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	count_gem.custom_minimum_size = Vector2(BALANCE_GEM_PX, BALANCE_GEM_PX)
	count_gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count_gem.pivot_offset = Vector2(BALANCE_GEM_PX, BALANCE_GEM_PX) / 2.0
	count_gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(count_gem)
	count_label = Gilt.heading("0", BALANCE_TEXT_PX, Gilt.GOLD_L, 2.0, false)
	count_label.name = "Count"
	count_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(count_label)
	row.add_child(_gem_pill)
	# The menu button in its own round container (#24), a true circle as tall as the gem pill (owner, 14 Dec 2026, #19: it
	# sat in a 56 x 44 pill, the 28 px button plus the pill's 14 px sides, so its top and bottom were flat).
	cog = MenuCog.new()
	cog.ring_d = PILL_H
	cog.ring_fill = PILL_FILL
	cog.ring_line = PILL_LINE
	cog.name = "SettingsCog"
	cog.handler = func(): cog.open_section("settings")
	row.add_child(cog)
	row.minimum_size_changed.connect(_place_balance)
	_place_balance.call_deferred()
	return row


## The pills' look (the campaign map's HUD pills): dark fill, a thin gold line, round ends; `l` / `r` side padding.
static func pill_style(l: float, r: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PILL_FILL
	sb.border_color = PILL_LINE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(PILL_H / 2.0))
	sb.content_margin_left = l
	sb.content_margin_right = r
	sb.anti_aliasing = true
	return sb


## The pills sit at the window's top right (the design's 40 px from the top, the screens' 48 px from the right, in
## stage px), whatever its shape: on a window wider or taller than 16:10 the stage is centred and the pills stay in
## the corner, as on the other Gilt screens.
func _place_balance() -> void:
	if _count_row == null:
		return
	var m := _count_row.get_combined_minimum_size()
	_count_row.size = m
	var right := BALANCE_RIGHT
	if stage != null and stage.scale.x > 0.0 and size.x > 0.0:
		right = (size.x - stage.position.x) / stage.scale.x - (STAGE.x - BALANCE_RIGHT)
	var top := BALANCE_TOP
	if stage != null and stage.scale.y > 0.0 and size.y > 0.0:
		top = -stage.position.y / stage.scale.y + BALANCE_TOP
	_count_row.position = Vector2(right - m.x, top + (PILL_H - m.y) / 2.0)


## The count's gem centre in stage px (where the flying gems land).
func count_target() -> Vector2:
	if count_gem == null or not count_gem.is_inside_tree():
		return Vector2(BALANCE_RIGHT - 120.0, BALANCE_TOP + PILL_H / 2.0)
	var g := count_gem.get_global_rect().get_center()
	return stage.get_global_transform().affine_inverse() * g


## The right edge (stage px) of the kicker and the score line, the text the flights keep clear of.
func _text_right() -> float:
	var r := STAGE.x / 2.0
	for n in ["Kicker", "SeriesScore"]:
		var c := stage.get_node_or_null(n) as Control
		if c == null or not c.visible:
			continue
		var w := c.get_combined_minimum_size().x
		r = maxf(r, STAGE.x / 2.0 + w / 2.0)
	return r


## The big gem's centre in stage px (where the flying gems leave from).
func gem_centre() -> Vector2:
	return GEM_RECT.get_center()


func _fit() -> void:
	var k := minf(size.x / STAGE.x, size.y / STAGE.y) if size.x > 0.0 and size.y > 0.0 else 1.0
	stage.scale = Vector2(k, k)
	stage.position = ((size - STAGE * k) / 2.0).floor()
	if _grade != null:
		_grade.frame = Rect2(stage.position, STAGE * k)
		_grade.size = size
		_grade.queue_redraw()
	_place_balance()


func _show_count() -> void:
	if count_label != null:
		count_label.text = GemBank.text(shown_total)


# ---------------------------------------------------------------- motion

func _intro() -> void:
	if UIStyle.reduce_motion:
		return
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, UIStyle.dur(FADE_IN_S)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var parts := [[title, 0.10, Vector2(0, -14)], [stage.get_node("Kicker"), 0.28, Vector2(0, -6)],
		[stage.get_node("SeriesScore"), 0.34, Vector2(0, -6)], [_amount_row, 0.55, Vector2(0, 10)],
		[claim_button, 0.7, Vector2(0, 8)]]
	for p in parts:
		var c := p[0] as Control
		var to := c.position
		c.position = to + (p[2] as Vector2)
		c.modulate.a = 0.0
		var t := create_tween().set_parallel(true)
		t.tween_property(c, "modulate:a", 1.0, UIStyle.dur(0.5)).set_delay(UIStyle.dur(float(p[1])))
		t.tween_property(c, "position", to, UIStyle.dur(0.6)).set_delay(UIStyle.dur(float(p[1]))) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	gem.scale = Vector2(0.84, 0.84)
	gem.modulate.a = 0.0
	var g := create_tween().set_parallel(true)
	g.tween_property(gem, "modulate:a", 1.0, UIStyle.dur(0.45)).set_delay(UIStyle.dur(0.2))
	g.tween_property(gem, "scale", Vector2.ONE, UIStyle.dur(0.75)).set_delay(UIStyle.dur(0.2)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ring.modulate.a = 0.0
	create_tween().tween_property(ring, "modulate:a", 1.0, UIStyle.dur(0.8)).set_delay(UIStyle.dur(0.3))


func _process(delta: float) -> void:
	_life += delta
	var calm := UIStyle.reduce_motion
	if not calm:
		ring.angle = fmod(ring.angle + delta * TAU / RING_TURN_S, TAU)
	var breath := 0.0 if calm else sin(_life * TAU / BREATH_S)
	halo.modulate.a = 1.0 - BREATH_DEPTH * 0.5 + BREATH_DEPTH * 0.5 * breath + 0.35 * _gem_kick
	var lift := 1.0 + 0.04 * breath * 0.5 + 0.12 * _gem_kick
	gem.self_modulate = Color(lift, lift, lift, 1.0)
	if state == State.CLAIMING and not calm:
		_clock += delta
		_fly(delta)
	_kick *= exp(-delta / KICK_DECAY_S)
	_gem_kick *= exp(-delta / (KICK_DECAY_S * 1.5))
	var ks := 1.0 + 0.12 * _kick
	count_label.pivot_offset = count_label.size / 2.0
	count_label.scale = Vector2(ks, ks)
	count_gem.scale = Vector2.ONE * (1.0 + 0.2 * _kick)
	count_gem.self_modulate = Color(1.0 + 0.5 * _kick, 1.0 + 0.4 * _kick, 1.0 + 0.4 * _kick, 1.0)
	if state == State.CLAIMING and not calm:
		gem.scale = Vector2.ONE * (1.0 + 0.025 * _gem_kick)
	flights.glow = _kick
	flights.queue_redraw()
	if not calm and not _amount_gone:
		var to := _amount_left()
		_amount_x = to if absf(to - _amount_x) < 0.25 else lerpf(_amount_x, to, 1.0 - exp(-delta / AMOUNT_GLIDE_S))
		_place_amount(_amount_x)


## Claim: pays (once), then the gems fly to the count (or count up under Reduce motion).
func claim() -> void:
	if state != State.READY:
		return
	claim_button.disabled = true
	claim_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_commit()
	state = State.CLAIMING
	_clock = 0.0
	_spawned = 0
	_landed = 0
	_last_tick_t = -100.0
	_flights_n = PostGameScreen.flight_count(_fly_n)
	if _fly_n <= 0:
		_landed_all()
		return
	if UIStyle.reduce_motion:
		var tw := create_tween()
		tw.tween_method(_count_to, 0.0, 1.0, REDUCED_COUNT_S)
		tw.tween_callback(_landed_all)


## Adds the gems to GemBank once (Claim, or an unclaimed screen being freed).
func _commit() -> void:
	if committed:
		return
	committed = true
	_from_total = GemBank.total()
	if banked:
		_from_total = maxi(0, _from_total - gems)   # paid already (TutorialReward): shown, not added
	elif not pay_keys.is_empty():
		GemBank.add_once_many(pay_keys)
	elif pay_key != "":
		GemBank.add_once(pay_key, gems)
	else:
		GemBank.add(gems)
	_to_total = GemBank.total()
	_fly_n = _to_total - _from_total
	shown_total = _from_total


## Reduce motion: the count and the amount at progress `k` (0..1).
func _count_to(k: float) -> void:
	var n := roundi(float(_fly_n) * k)
	shown_total = _from_total + n
	_set_left(_fly_n - n)
	_show_count()


## When gem `i` (0 first) leaves, in seconds after Claim: the gaps shrink geometrically (SPAWN_FIRST_S x SPAWN_DECAY^k)
## until SPAWN_MIN_S, then stay there.
static func leave_time(i: int) -> float:
	if i <= 0:
		return 0.0
	var n0 := ceili(log(SPAWN_MIN_S / SPAWN_FIRST_S) / log(SPAWN_DECAY))
	var k := mini(i, n0)
	var t := SPAWN_FIRST_S * (1.0 - pow(SPAWN_DECAY, k)) / (1.0 - SPAWN_DECAY)
	return t + float(maxi(0, i - n0)) * SPAWN_MIN_S


## The most gems that fly one by one and still land within LANDING_MAX_S (the last leaves at leave_time(n - 1)).
static func max_flights() -> int:
	var n := 1
	while leave_time(n) + FLIGHT_S <= LANDING_MAX_S:
		n += 1
	return n


## How many gems fly for an amount of `gems`: one each up to max_flights() (today's pace), then max_flights() gems
## carrying the amount between them.
static func flight_count(gems: int) -> int:
	return clampi(gems, 0, max_flights())


## Seconds from Claim to the last landing for `gems` (0 for none): never more than LANDING_MAX_S.
static func landing_time(gems: int) -> float:
	var n := flight_count(gems)
	return 0.0 if n <= 0 else leave_time(n - 1) + FLIGHT_S


## The gems carried by the first `k` flights (of _flights_n): their share of the amount, the last one exact.
func _share(k: int) -> int:
	if _flights_n <= 0:
		return _fly_n
	return roundi(float(_fly_n) * float(mini(k, _flights_n)) / float(_flights_n))


func _fly(_delta: float) -> void:
	while _spawned < _flights_n and _clock >= leave_time(_spawned):
		flights.add(_new_flight(leave_time(_spawned)))
		_spawned += 1
		_gem_kick = 1.0
		_set_left(_fly_n - _share(_spawned))
	var arrived := flights.advance(_clock, FLIGHT_S)
	for i in arrived:
		_land()
	if _spawned >= _flights_n and _landed >= _flights_n:
		_landed_all()


## A new flight leaving at `t0`: from the gem (a little scattered) out in a burst up and to the right, then curving
## into the count. The burst and the approach keep right of the kicker and the score line, so no gem crosses the
## text (design review 1, m3).
func _new_flight(t0: float) -> Dictionary:
	var p0 := gem_centre() + Vector2(_rng.randf_range(-34.0, 34.0), _rng.randf_range(-22.0, 22.0))
	var a := deg_to_rad(_rng.randf_range(-62.0, -14.0))
	var p1 := p0 + Vector2(cos(a), sin(a)) * _rng.randf_range(170.0, 250.0)
	var p3 := count_target()
	var p2 := p3 + Vector2(_rng.randf_range(-260.0, -130.0), _rng.randf_range(110.0, 200.0))
	var clear := _text_right() + TEXT_CLEARANCE
	p1.x = maxf(p1.x, clear)
	p2.x = maxf(p2.x, clear + 40.0)
	return {"t0": t0, "p": [p0, p1, p2, p3], "spin": _rng.randf_range(-0.7, 0.7), "s": _rng.randf_range(0.9, 1.1)}


func _land() -> void:
	_landed += 1
	shown_total = mini(_from_total + _share(_landed), _to_total)
	_show_count()
	_kick = 1.0
	var gap := TICK_EVERY_BIG_S if _fly_n > _flights_n else TICK_EVERY_S
	if _landed >= _flights_n:
		Sfx.play("reward_pick", LAST_DB)
	elif _clock - _last_tick_t >= gap:
		_last_tick_t = _clock
		tick_times.append(_clock)
		Sfx.play("slider_tick", TICK_DB, 0.08)


## Lands every gem still to come at once (a click or accept during the flight).
func skip() -> void:
	if state != State.CLAIMING:
		return
	flights.clear()
	_spawned = _flights_n
	_landed = _flights_n
	shown_total = _to_total
	_hide_amount()
	_show_count()
	_kick = 1.0
	Sfx.play("reward_pick", LAST_DB)
	_landed_all()


func _landed_all() -> void:
	if state == State.LANDED or state == State.LEAVING:
		return
	state = State.LANDED
	shown_total = _to_total
	_show_count()
	_hide_amount()
	_settle = get_tree().create_timer(END_BEAT_S)
	_settle.timeout.connect(_finish)


func _finish() -> void:
	if state != State.LANDED or not is_inside_tree():
		return
	state = State.LEAVING
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	finished.emit()
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if UIStyle.reduce_motion:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(FADE_OUT_S)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_commit()   # a shown screen's gems are never lost, claimed or not


## Enter / Space / the gamepad's accept claims, and lands the gems at once while they fly; Esc does nothing here
## (the cog is the way to Settings). While Settings is open over the screen, its keys are its own.
func _input(e: InputEvent) -> void:
	if state == State.LEAVING or not is_visible_in_tree():
		return
	if cog != null and (cog.section_open() or cog.menu_open()):
		return
	if e is InputEventKey and (e as InputEventKey).pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("ui_accept") and not e.is_echo():
		get_viewport().set_input_as_handled()
		if state == State.READY:
			claim()
		elif state == State.CLAIMING:
			skip()


## A click anywhere but the cog lands the flying gems at once.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).pressed \
			and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and state == State.CLAIMING:
		accept_event()
		skip()


# ---------------------------------------------------------------- parts

## The backdrop's grade over the whole window: the flat wash, then the design's elliptical vignette laid over the
## stage's frame (`frame`, window px), its edge colour carried out to the window's edges.
class Grade extends Control:
	var wash := Color.TRANSPARENT
	var frame := Rect2(Vector2.ZERO, PostGameScreen.STAGE)
	var _tex: GradientTexture2D

	func _init(p_wash: Color) -> void:
		name = "BackdropGrade"
		wash = p_wash
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex = Grade.radial_texture([Color(PostGameScreen.GRADE_EDGE, 0.0), Color(PostGameScreen.GRADE_EDGE, 0.0),
			PostGameScreen.GRADE_EDGE], [0.0, PostGameScreen.GRADE_INNER_STOP, 1.0])

	## A radial gradient texture: `cols` at `offs` (0 centre .. 1 edge of the square), the last colour beyond.
	static func radial_texture(cols: Array, offs: Array) -> GradientTexture2D:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array(offs)
		g.colors = PackedColorArray(cols)
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 512
		t.height = 512
		return t

	func _draw() -> void:
		var full := Rect2(Vector2.ZERO, size)
		draw_rect(full, wash)
		var c := frame.position + frame.size * PostGameScreen.GRADE_CENTRE
		var r := frame.size * PostGameScreen.GRADE_RADII
		var e := Rect2(c - r, r * 2.0)
		draw_texture_rect(_tex, e, false)
		# Beyond the ellipse's box: its edge colour (CSS carries the last stop out).
		var edge := PostGameScreen.GRADE_EDGE
		if e.position.y > 0.0:
			draw_rect(Rect2(0, 0, size.x, e.position.y), edge)
		if e.end.y < size.y:
			draw_rect(Rect2(0, e.end.y, size.x, size.y - e.end.y), edge)
		if e.position.x > 0.0:
			draw_rect(Rect2(0, e.position.y, e.position.x, e.size.y), edge)
		if e.end.x < size.x:
			draw_rect(Rect2(e.end.x, e.position.y, size.x - e.end.x, e.size.y), edge)


## The gem's two rings: the inner solid one, and the outer dashed one with its eight diamonds, which turns by
## `angle` (the diamonds stay upright as they go round).
class HaloRing extends Control:
	var angle := 0.0:
		set(v):
			angle = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_arc(PostGameScreen.RING_INNER_CENTRE, PostGameScreen.RING_INNER_R, 0.0, TAU, 256,
			PostGameScreen.RING_INNER_COLOR, PostGameScreen.RING_INNER_W, true)
		var c := PostGameScreen.RING_OUTER_CENTRE
		var r := PostGameScreen.RING_OUTER_R
		var period := PostGameScreen.RING_DASH + PostGameScreen.RING_GAP
		var n := floori(TAU * r / period)
		var step := TAU / float(n)
		var dash := step * PostGameScreen.RING_DASH / period
		var pts := PackedVector2Array()
		for i in n:
			var a0 := angle + step * float(i)
			pts.append(c + Vector2(cos(a0), sin(a0)) * r)
			pts.append(c + Vector2(cos(a0 + dash), sin(a0 + dash)) * r)
		draw_multiline(pts, PostGameScreen.RING_OUTER_COLOR, 1.0, true)
		for i in PostGameScreen.DIAMONDS:
			var a := angle + TAU * float(i) / float(PostGameScreen.DIAMONDS)
			GiltDraw.diamond(self, c + Vector2(cos(a), sin(a)) * r, PostGameScreen.DIAMOND_PX, -1.0,
				PostGameScreen.DIAMOND_ALPHA)


## The flying gems (one draw for all of them): each a small ruby with a soft red glow and a short fading streak
## behind it on a cubic curve; the count's landing glow while it pulses (`glow`).
class FlightLayer extends Control:
	## The streak: how far back along the flight it reaches (share of the flight), its points, width and colour.
	const STREAK_SPAN := 0.1
	const STREAK_POINTS := 7
	const STREAK_W := 3.0
	const STREAK_COLOR := Color(1.0, 0.45, 0.36, 0.42)
	var glow := 0.0
	var _screen: PostGameScreen
	var _list: Array = []
	var _tex: Texture2D
	var _glow_tex: GradientTexture2D
	var _glow_layer: Control

	func _init(screen: PostGameScreen) -> void:
		_screen = screen
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex = load(PostGameScreen.GEM_SMALL_ART)
		_glow_tex = Grade.radial_texture([Color(1.0, 0.42, 0.33, 0.55), Color(1.0, 0.42, 0.33, 0.18), Color(1.0, 0.42, 0.33, 0.0)],
			[0.0, 0.45, 1.0])
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_glow_layer = Control.new()
		_glow_layer.name = "Glow"
		_glow_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glow_layer.show_behind_parent = true
		_glow_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_glow_layer.material = m
		_glow_layer.draw.connect(_draw_glow)
		add_child(_glow_layer)

	func add(f: Dictionary) -> void:
		_list.append(f)

	func clear() -> void:
		_list.clear()
		queue_redraw()

	## Gems in flight now.
	func count() -> int:
		return _list.size()

	## Moves to time `t` (each gem flies `flight` s); removes and returns the number that landed.
	func advance(t: float, flight: float) -> int:
		var landed := 0
		var keep: Array = []
		for f in _list:
			f["k"] = (t - float(f["t0"])) / flight
			if float(f["k"]) >= 1.0:
				landed += 1
			else:
				keep.append(f)
		_list = keep
		return landed

	static func bezier(p: Array, s: float) -> Vector2:
		var u := 1.0 - s
		return (p[0] as Vector2) * u * u * u + (p[1] as Vector2) * 3.0 * u * u * s \
			+ (p[2] as Vector2) * 3.0 * u * s * s + (p[3] as Vector2) * s * s * s

	## Path progress at flight time `k` (0..1): eased in and out.
	static func progress(k: float) -> float:
		return ease(clampf(k, 0.0, 1.0), -1.7)

	## Size factor at `k`: pops in over the first 14 %, then shrinks a little into the count.
	static func grow(k: float) -> float:
		var pop := ease(clampf(k / 0.14, 0.0, 1.0), 0.4)
		return pop * lerpf(1.0, 0.86, clampf((k - 0.6) / 0.4, 0.0, 1.0))

	func _draw() -> void:
		_glow_layer.queue_redraw()
		for f in _list:
			_gem(f, float(f.get("k", 0.0)))

	func _gem(f: Dictionary, k: float) -> void:
		var p := bezier(f["p"], progress(k))
		var px := PostGameScreen.FLY_PX * float(f["s"]) * grow(k)
		if px <= 0.5:
			return
		draw_set_transform(p, float(f["spin"]) * k, Vector2.ONE)
		draw_texture_rect(_tex, Rect2(Vector2(-px, -px) / 2.0, Vector2(px, px)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## The streak behind a gem (on the additive layer): the last STREAK_SPAN of its path, fading to nothing.
	func _streak(f: Dictionary, k: float) -> void:
		var k0 := maxf(0.0, k - STREAK_SPAN)
		if k - k0 < 0.01:
			return
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for i in STREAK_POINTS:
			var t := float(i) / float(STREAK_POINTS - 1)
			pts.append(bezier(f["p"], progress(lerpf(k0, k, t))))
			cols.append(Color(STREAK_COLOR, STREAK_COLOR.a * t * t * grow(k)))
		_glow_layer.draw_polyline_colors(pts, cols, STREAK_W * float(f["s"]), true)

	func _draw_glow() -> void:
		for f in _list:
			var k := float(f.get("k", 0.0))
			_streak(f, k)
			var p := bezier(f["p"], progress(k))
			var px := PostGameScreen.FLY_PX * 2.4 * grow(k)
			_glow_layer.draw_texture_rect(_glow_tex, Rect2(p - Vector2(px, px) / 2.0, Vector2(px, px)), false)
		if glow > 0.02 and _screen != null:
			var c := _screen.count_target()
			var gp := 96.0
			_glow_layer.draw_texture_rect(_glow_tex, Rect2(c - Vector2(gp, gp) / 2.0, Vector2(gp, gp)), false,
				Color(1, 1, 1, clampf(glow, 0.0, 1.0)))
