class_name CampaignMapScreen
extends Control
## The campaign map (owner, 8 Dec 2026; design campaign-map.png / .html "Gilt Map C · Campaign Table"): the run's
## rooms pinned to a parchment map on a candle-lit table, joined by thread, the player's marker on the room they
## stand on. Drawn on a 1600 x 1000 stage scaled to fit the window (the design's frame).
##
## Rooms: a fight is its encounter deck's unit card (the real card face, CardWidget) pinned at a tilt with its
## badge on the card's bottom edge, tilting with it (swords: combat, skull: elite); a ? room is the card back with a
## glowing "?"; a rest is a round ember token; the boss is its full card. The rooms the player can enter pulse in the
## game's "can act" blue (CardOverlays.ready_glow, UIStyle.READY); the threads ahead are red, the road taken is
## gold. Hovering a room shows its preview (bottom right). Clicking a room the player can enter walks the marker
## there, then `room_chosen`. The map art sits a little smaller than the screen on a dark warm gradient
## (MapLayout.art_rect; owner, 9 Dec 2026, second round).
##
## Returning from a room: the room just done catches fire for a moment and is left a dark grey card (owner: "the
## card image of room you just completed should animate set on fire for a second or two and turn dark grey"); the
## rooms left behind are faded at once.

## A room the player can enter was chosen (after the marker reached it).
signal room_chosen(id: int)
## The map's menu: back to the main menu (the run stays saved).
signal leave_requested
## The map's menu: give up the run.
signal abandon_requested
## The map's menu: Quit (owner, 9 Dec 2026, batch 4): the run is saved and the game quits, as the main menu's Quit.
signal quit_requested
## Peek mode (owner, 9 Dec 2026, batch 4: "a view map option on the rewards screen that hides the rewards and shows
## the map but doesn't let you click on it ... a button top right to re-open the rewards screen"): the map as it
## stands, rooms hoverable but never entered, the run's live HP and gold, no menu or Deck button, and a Rewards button
## top right that emits this.
signal peek_closed

## The design's frame.
const STAGE := Vector2(1600, 1000)
## The map is wider than the screen (owner, 8 Dec 2026: "too close together ... wider than a screen and scrolling /
## clicking and dragging moves the whole map left/right"). Where the rooms sit: MapLayout (owner, 9 Dec 2026: the
## floors further apart, each floor laid out for short threads, then a small seeded nudge). The map pans in a layer
## under the fixed HUD.
## Panning: a press that moves this far is a drag (it does not enter a room); a wheel notch moves this far.
const DRAG_PX := 6.0
const WHEEL_PX := 90.0
## Where the player's room sits across the screen when the map opens (a share of the screen's width).
const FOCUS_AT := 0.32
## The pinned card (2:3), its badge (centred on the card's bottom edge), the rest token, the boss card, and the
## margin of a room's node around its card (room for the glow, the badge and the hover outline). Owner, 9 Dec 2026:
## bigger.
const CARD := Vector2(84, 126)
## An elite's card, a bit bigger than a regular fight's (owner, 9 Dec 2026, batch 4).
const ELITE_CARD := Vector2(98, 147)
const BADGE := 34.0
const TOKEN := 84.0
## The card backs of the rooms with no enemy deck (owner, 9 Dec 2026, batch 4).
const BACK_ART := {"unknown": "res://assets/art/campaign/question_back.png", "rest": "res://assets/art/campaign/rest_back.png"}
const BOSS_CARD := Vector2(180, 270)
const PAD := 18.0
## How far the marker's tip reaches into the top of the room it stands on.
const MARKER_IN := 10.0
## Hovering a room (owner, 9 Dec 2026): its outline, and the nudge (lift in px, grow) eased in over HOVER_S.
const HOVER_LINE := Color("fff1c8")
## The hover outline of the rooms with their own colour (owner, 9 Dec 2026, batch 4): elites and the boss red, ? rooms
## purple (the ? card's violet); it shows on a room that can be entered too, in place of its blue glow.
const HOVER_DANGER := Color("ff5a4a")
const HOVER_UNKNOWN := Color("c49bff")
const HOVER_LIFT := 4.0
## The pause before the room just done starts to burn (owner, 9 Dec 2026, batch 4).
const BURN_DELAY := 0.5
const HOVER_GROW := 0.07
const HOVER_S := 0.14
## The reachable rooms' blue glow (the game's "can act" glow, CardOverlays.ready_glow) is drawn this much bolder
## than at the cards' small map size, so it reads on the light parchment.
const REACH_GLOW_K := 1.8
## Where the hovered room's preview stands (its foot: the Deck button's foot).
const PREVIEW_FOOT := 978.0
## The preview's right edge (the stats pills' right edge).
const PREVIEW_RIGHT := 1552.0
## The width of the map's menu (the cog's dropdown).
const MENU_W := 270.0
## Colours of the design. The threads ahead: a slightly brighter red (owner, 9 Dec 2026, second round).
const THREAD_FUTURE := Color("b8342cea")
const THREAD_TAKEN := Color("e6c886")
const THREAD_GLOW := Color("f0c06a88")
## The dark edge under every thread, so it reads on the light parchment.
const THREAD_INK := Color(0.12, 0.06, 0.03, 0.55)
## The screen behind the map art (owner, 9 Dec 2026, second round): a dark warm radial gradient.
const BACK_MID := Color("2e2017")
const BACK_EDGE := Color("0b0806")
const CARD_LINE := Color("d4af6acc")
const ELITE_LINE := Color("e0605a")
const UNKNOWN_LINE := Color("b98af0")
const BOSS_LINE := Color("e0605a")
## The badge icon of each kind of room (Lucide).
const KIND_ICON := {"combat": "swords", "elite": "skull", "unknown": "circle-help", "rest": "flame-kindling",
	"boss": "skull-crossbones"}
## The boss's mark is bigger than the other kinds' (owner, 9 Dec 2026: "For the boss use a bigger skull and crossbones
## icon"; the crown also means Power and floor progress): its room badge, the icon's share of a badge (the others
## KIND_ICON_K), the legend's glyph inside the usual circle, the hovered preview's icon and the floor track's end mark.
const BOSS_BADGE := 48.0
const KIND_ICON_K := 0.5
const BOSS_ICON_K := 0.68
const BOSS_LEGEND_ICON_K := 0.74
const PREVIEW_ICON := 14.0
const BOSS_PREVIEW_ICON := 20.0
const TRACK_BOSS_ICON := 20.0
const KIND_NAME := {"combat": "Combat", "elite": "Elite", "unknown": "Unknown", "rest": "Rest", "boss": "Boss"}
const KIND_COL := {"combat": Color("e6c886"), "elite": Color("e0605a"), "unknown": Color("c9a6f5"), "rest": Color("f0a85a"), "boss": Color("e0605a")}
## The ? mark of a ? room once entered: greyed and dimmed with its charred card.
const CHARRED_MARK := Color(0.5, 0.48, 0.47, 0.55)
## Seconds: the marker's walk, the burn, a passed room's fade.
const WALK_S := 0.7
const BURN_S := 1.6

## The run shown.
var run: CampaignRun
## Peek mode (see peek_closed) and the live HP and gold it shows (-1: the run's own).
var peek := false
## The peek's Rewards button width (fixed: it shares the HUD row with the HP and gold pills).
const PEEK_BUTTON_W := 176.0
var peek_hp := -1
var peek_gold := -1
## The scaled stage holding the design's frame.
var stage: Control
## Room id -> its node on the map; the marker; the preview panel.
var rooms: Dictionary = {}
var marker: Control
var preview: Control
var threads: MapThreads
## True while the marker walks (clicks are ignored).
var walking := false
## Room id -> its card's centre on the map, and -1 -> the start spot (MapLayout).
var pos: Dictionary = {}
## The panning layer (the table, threads, rooms and marker) and its width.
var layer: Control
var map_w := 0.0
var _press_at := Vector2.ZERO
var _pressing := false
## True from a press that became a drag until the next press (its release does not enter a room).
var dragged := false
var _pan_tw: Tween
var _burn_shader: Shader


func _init(p_run: CampaignRun) -> void:
	run = p_run
	name = "CampaignMap"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_burn_shader = load("res://src/ui/campaign/burn.gdshader")
	add_child(_backdrop())
	stage = Control.new()
	stage.name = "Stage"
	stage.size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	add_child(stage)
	_build()
	resized.connect(_fit)
	_fit()
	if not peek:
		_after_room.call_deferred()


## The dark warm gradient filling the whole screen, behind the map art and its transparent torn edges.
func _backdrop() -> TextureRect:
	var bg := TextureRect.new()
	bg.name = "Backdrop"
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([BACK_MID, BACK_EDGE])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.1, 0.5)
	t.width = 256
	t.height = 160
	bg.texture = t
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


## Scales the stage to fit the window, centred (letterboxed in the backdrop's dark).
func _fit() -> void:
	if stage == null:
		return
	var k := minf(size.x / STAGE.x, size.y / STAGE.y) if size.x > 0.0 else 1.0
	stage.scale = Vector2(k, k)
	stage.position = ((size - STAGE * k) / 2.0).floor()


# ---------------------------------------------------------------- building

func _build() -> void:
	pos = MapLayout.compute(run.map, run.derive("layout"))
	map_w = MapLayout.width(run.floors())
	layer = Control.new()
	layer.name = "MapLayer"
	layer.size = Vector2(map_w, STAGE.y)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(layer)
	var table := TextureRect.new()
	table.name = "MapArt"
	table.texture = load("res://assets/art/campaign/map_background.webp")
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# Owner, 9 Dec 2026 (second round): the parchment map, with transparent torn edges, a little smaller than the
	# screen and centred on its height, over the dark backdrop; every room sits on it (MapLayout.art_rect).
	table.stretch_mode = TextureRect.STRETCH_SCALE
	var art := MapLayout.art_rect(run.floors(), STAGE.y)
	table.position = art.position
	table.size = art.size
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(table)
	threads = MapThreads.new(self)
	threads.name = "Threads"
	threads.size = layer.size
	layer.add_child(threads)
	var holder := Control.new()
	holder.name = "PinnedNodes"
	holder.size = layer.size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(holder)
	for r in run.map["rooms"]:
		var node := _room_node(r)
		holder.add_child(node)
		rooms[int(r["id"])] = node
	marker = MapMarker.new(PlayerProfile.avatar())
	marker.name = "PlayerMarker"
	# Drawn after every room, a hovered one too (owner, 9 Dec 2026, batch 4: a hovered card must not cover the marker).
	# A hovered room rises over its neighbours by tree order inside PinnedNodes (MapRoom.set_hover), never by z_index,
	# which would also lift it over the marker and the HUD.
	layer.add_child(marker)
	marker.position = marker_spot(run.position)
	stage.add_child(_candle_grade())
	_hud()
	refresh()
	focus_on(marker.position.x + MapMarker.TIP.x, false)


## The design's "Candle Grade", lightened (owner, 9 Dec 2026: "too aggressive ... the whole page looks dark"): the
## middle is left as it is; only the edges darken a little, most in the corners.
func _candle_grade() -> Control:
	var c := TextureRect.new()
	c.name = "CandleGrade"
	c.size = STAGE
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	var ink := Color(0.043, 0.035, 0.031)
	g.offsets = PackedFloat32Array([0.0, 0.62, 0.86, 1.0])
	g.colors = PackedColorArray([Color(ink, 0.0), Color(ink, 0.0), Color(ink, 0.22), Color(ink, 0.5)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.2, 0.5)
	t.width = 512
	t.height = 320
	c.texture = t
	c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	c.stretch_mode = TextureRect.STRETCH_SCALE
	return c


## The boss card's centre on the map.
func boss_at() -> Vector2:
	return pos[int(run.map["boss"])]


## Where room `id`'s card centre sits on the map (the boss: its card's centre; -1: the start spot).
func room_centre(id: int) -> Vector2:
	return pos[id]


## Where the marker stands for room `id` (-1: the start, left of the first floor): its tip in the top of the card.
func marker_spot(id: int) -> Vector2:
	var c: Vector2 = pos[id]
	if id == -1:
		return c - MapMarker.TIP
	var rk := String(run.room(id)["kind"])
	var h := card_size(rk).y
	return c - Vector2(0, h / 2.0 - MARKER_IN) - MapMarker.TIP


## The card size of a room of `kind` (a rest is a card too since batch 4: its card back).
static func card_size(kind: String) -> Vector2:
	match kind:
		"boss": return BOSS_CARD
		"elite": return ELITE_CARD
	return CARD


## The hover outline's colour for a room of `kind` (HOVER_LINE for combats and rests).
static func hover_line(kind: String) -> Color:
	match kind:
		"elite", "boss": return HOVER_DANGER
		"unknown": return HOVER_UNKNOWN
	return HOVER_LINE


## The space room `kind` takes on the map around its centre `c` (its card, tilted up to 5 degrees, and its badge):
## no two rooms' spaces overlap (tests).
static func room_rect(kind: String, c: Vector2) -> Rect2:
	match kind:
		"boss":
			return Rect2(c - BOSS_CARD / 2.0, BOSS_CARD + Vector2(0, BOSS_BADGE / 2.0))
	# A card tilted 5 degrees about its centre reaches out about 6 px each side, 4 px up and down.
	var cs := card_size(kind)
	return Rect2(c - cs / 2.0 - Vector2(6, 4), cs + Vector2(12, 8 + BADGE / 2.0))


func _room_node(r: Dictionary) -> Control:
	var kind := String(r["kind"])
	var node: MapRoom
	match kind:
		"boss":
			node = MapRoom.new(int(r["id"]), kind, BOSS_CARD + Vector2(PAD, PAD) * 2.0)
			_pin_card(node, r, BOSS_CARD)
		_:
			node = MapRoom.new(int(r["id"]), kind, card_size(kind) + Vector2(PAD, PAD) * 2.0)
			_pin_card(node, r, card_size(kind))
	node.home = room_centre(int(r["id"])) - node.size / 2.0
	node.position = node.home
	node.pivot_offset = node.size / 2.0
	node.pressed.connect(_on_room_pressed)
	node.hovered.connect(_on_room_hovered)
	node.inspect_requested.connect(inspect_room)
	return node


## The room's pinned card, `sz` on the map (owner, 9 Dec 2026, second round): one tilted node "Card" holding the
## real card face (the CardWidget the game draws everywhere, its "big" layout scaled down to `sz`; the ? room: the
## card back art with its "?"), the pin and tick (CardFrame) and the room's badge on the card's bottom edge, so all
## of it tilts together. The card face takes the burn material (the room just done burns, then stays charred).
func _pin_card(node: MapRoom, r: Dictionary, sz: Vector2) -> void:
	var kind := String(r["kind"])
	var tilt := Control.new()
	tilt.name = "Card"
	tilt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tilt.size = sz
	tilt.position = Vector2(PAD, PAD)
	tilt.pivot_offset = sz / 2.0
	tilt.rotation_degrees = 0.0 if kind == "boss" else float(r.get("rot", 0.0))
	node.add_child(tilt)
	node.tilt = tilt
	var mat := ShaderMaterial.new()
	mat.shader = _burn_shader
	if kind in BACK_ART:
		# The ? and rest rooms (owner, 9 Dec 2026, batch 4): their own card backs, the "?" and the campfire drawn in.
		var art := TextureRect.new()
		art.name = "Art"
		art.texture = load(String(BACK_ART[kind]))
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.size = sz
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mat.set_shader_parameter("size", sz)
		art.material = mat
		tilt.add_child(art)
		node.card = art
	else:
		var big: Vector2 = CardWidget.SIZES["big"]
		var cw := CardWidget.new().setup(MatchView.summary_view(Series.card_summary(int(r["art"]))), "big")
		cw.name = "BossCard" if kind == "boss" else "RoomCard"
		cw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mat.set_shader_parameter("size", big)
		cw.material = mat
		# The widget keeps its own "big" size (it re-applies it and its pivot): a holder scales it to `sz`.
		var fit := Control.new()
		fit.name = "Fit"
		fit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fit.scale = Vector2.ONE * (sz.x / big.x)
		fit.add_child(cw)
		tilt.add_child(fit)
		node.card = cw
	var frame := CardFrame.new(sz, kind)
	frame.name = "CardFrame"
	# The card face has its own border: only the ? room's art keeps the drawn outline.
	frame.outline = false
	tilt.add_child(frame)
	node.frame = frame
	var bpx := BOSS_BADGE if kind == "boss" else BADGE
	var b := Badge.new(String(KIND_ICON[kind]), KIND_COL[kind], bpx, BOSS_ICON_K if kind == "boss" else KIND_ICON_K)
	b.name = "NodeBadge"
	b.position = Vector2(sz.x / 2.0 - bpx / 2.0, sz.y - bpx / 2.0)
	tilt.add_child(b)


# ---------------------------------------------------------------- the HUD

func _hud() -> void:
	var shade := TextureRect.new()
	shade.name = "HudShade"
	shade.size = Vector2(STAGE.x, 110)
	shade.texture = Gilt.vgrad([Color(0.043, 0.035, 0.031, 0.95), Color(0.043, 0.035, 0.031, 0.0)])
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(shade)
	var title := VBoxContainer.new()
	title.name = "ActTitle"
	title.position = Vector2(48, 19)
	title.add_theme_constant_override("separation", 4)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The seed is in the menu (owner, 9 Dec 2026), not on the title.
	var act := Gilt.eyebrow("CAMPAIGN", 13, Gilt.GOLD, 5.0)
	act.name = "ActLabel"
	title.add_child(act)
	var head := SeriesTitle.new(CampaignRun.TITLE.to_upper(), 26, 3.0)
	head.name = "RoadTitle"
	title.add_child(head)
	stage.add_child(title)
	var stats := HBoxContainer.new()
	stats.name = "RunStats"
	stats.add_theme_constant_override("separation", 12)
	stats.alignment = BoxContainer.ALIGNMENT_END
	stats.position = Vector2(1000, 30)
	stats.size = Vector2(552, 44)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Owner, 9 Dec 2026 (second round): the health is the current number alone, gold has the coin, and the cog
	# sits in the same pill, so the three make one row.
	stats.add_child(StatPill.new("heart", str(peek_hp if peek and peek_hp >= 0 else run.hp), "HP", Color("e0605a")))
	stats.add_child(StatPill.new("coins", GemBank.text(peek_gold if peek and peek_gold >= 0 else run.gold), "Gold", Gilt.GOLD_L))
	if peek:
		# Peek: the way back to the rewards in the cog's place; no menu, no Deck button (the deck is being changed).
		var back := GiltButton.new("Rewards", "secondary", "gift")
		back.name = "RewardsButton"
		back.custom_minimum_size = Vector2(PEEK_BUTTON_W, StatPill.HEIGHT)
		back.pressed.connect(func(): peek_closed.emit())
		stats.add_child(back)
		stage.add_child(stats)
		var track_p := FloorTrack.new(run.floors(), run.floor_no())
		track_p.name = "FloorTrack"
		track_p.position = Vector2(600, 74)
		track_p.size = Vector2(400, 14)
		stage.add_child(track_p)
		stage.add_child(_legend())
		preview = EncounterPreview.new()
		preview.name = "EncounterPreview"
		preview.position = Vector2(1252, 771)
		preview.visible = false
		stage.add_child(preview)
		return
	# The main menu's top-right cog (owner, 9 Dec 2026), opening this map's own menu.
	var cog_pill := PanelContainer.new()
	cog_pill.name = "CogPill"
	cog_pill.add_theme_stylebox_override("panel", StatPill.pill_style())
	cog_pill.custom_minimum_size = Vector2(StatPill.HEIGHT, StatPill.HEIGHT)
	cog_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cog := MenuCog.new()
	cog.name = "MenuButton"
	cog.handler = func(): _open_menu(cog)
	cog_pill.add_child(cog)
	stats.add_child(cog_pill)
	stage.add_child(stats)
	var track := FloorTrack.new(run.floors(), run.floor_no())
	track.name = "FloorTrack"
	track.position = Vector2(600, 74)
	track.size = Vector2(400, 14)
	stage.add_child(track)
	stage.add_child(_legend())
	var deck_btn := GiltButton.new("Deck · %d" % run.deck.size(), "secondary", "layers")
	deck_btn.name = "DeckButton"
	deck_btn.position = Vector2(48, 930)
	deck_btn.custom_minimum_size = Vector2(190, 48)
	deck_btn.pressed.connect(show_deck)
	stage.add_child(deck_btn)
	preview = EncounterPreview.new()
	preview.name = "EncounterPreview"
	preview.position = Vector2(1252, 771)
	preview.visible = false
	stage.add_child(preview)


func _legend() -> Control:
	var p := GiltPanel.new(Vector4(18, 18, 18, 18), true)
	p.name = "MapLegend"
	p.position = Vector2(48, 676)
	p.size = Vector2(190, 230)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(Gilt.eyebrow("LEGEND", 11, Gilt.GOLD, 4.0))
	# Owner, 9 Dec 2026, batch 4: Elite sits just before Boss.
	for k in ["combat", "unknown", "rest", "elite", "boss"]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.add_child(Badge.new(KIND_ICON[k], KIND_COL[k], 26.0, BOSS_LEGEND_ICON_K if k == "boss" else KIND_ICON_K))
		var l := Gilt.body(String(KIND_NAME[k]), 15, Gilt.PARCH)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		v.add_child(h)
	return p


## The map's menu (the cog's dropdown): the run's seed (a line, not a choice), Main menu, Quit and Abandon campaign. A
## second press of the cog closes it. The rows wear the in-game menu's consequence colours: Main menu and Quit keep
## the run (it is saved), so they are plain; Abandon campaign ends it, so it is red (owner, 9 Dec 2026, batch 4).
func _open_menu(from: Control) -> GiltDropdown:
	for c in get_children():
		if c is GiltDropdown and (c as GiltDropdown).is_open():
			(c as GiltDropdown).close()
			return null
	var dd := GiltDropdown.new(menu_items(run.seed_code))
	dd.name = "MapMenu"
	# "Abandon campaign" is longer than the dropdown's usual width: this menu is a little wider.
	dd.panel.size.x = MENU_W
	for row in dd.rows:
		(row as Control).custom_minimum_size.x = MENU_W - GiltDropdown.PAD * 2.0
	dd.chosen.connect(func(id: String):
		if id == "leave":
			leave_requested.emit()
		elif id == "quit":
			quit_requested.emit()
		elif id == "abandon":
			abandon_requested.emit())
	dd.open_at(self, from.get_global_rect(), from)
	return dd


## The map menu's rows for a run of seed code `code` (GiltDropdown items): the seed (a line), Main menu, Quit and
## Abandon campaign (red); the icons of the in-game menu's Return to menu, Quit to desktop and Abandon campaign.
static func menu_items(code: String) -> Array:
	return [[CampaignRun.pretty_code(code), "seed", "shuffle", "plain"], ["Main menu", "leave", "log-out"],
		["Quit", "quit", "x"], ["Abandon campaign", "abandon", "flag", "danger"]]


## The View deck modal's size on the 1600 x 1000 stage (owner, 9 Dec 2026, batch 4: "bigger, take up more of the
## screen"; was 980 x 720).
const DECK_MODAL := Vector2(1400, 880)


## The run's deck in a modal (each copy, with its upgrades): the shared deck layout (DeckView, as the series' View
## deck; design review M13, owner 9 Dec 2026, batch 4).
func show_deck() -> GiltModal:
	return DeckView.open_modal(self, DeckView.run_cards(run.deck, run.upgrades), "Your deck", "Deck · %d" % run.deck.size(),
		DECK_MODAL)


# ---------------------------------------------------------------- panning

## The layer's x for a pan of `x` (it never shows past the map's ends).
func clamp_pan(x: float) -> float:
	return clampf(x, minf(0.0, STAGE.x - map_w), 0.0)


## Pans the map by `dx` stage pixels (positive: the map moves right).
func pan_by(dx: float) -> void:
	if _pan_tw != null:
		_pan_tw.kill()
	layer.position.x = clamp_pan(layer.position.x + dx)


## Pans so map x `x` sits at FOCUS_AT of the screen's width (eased when `animate`).
func focus_on(x: float, animate: bool = true) -> void:
	var to := clamp_pan(STAGE.x * FOCUS_AT - x)
	if _pan_tw != null:
		_pan_tw.kill()
	if not animate or UIStyle.reduce_motion or not is_inside_tree():
		layer.position.x = to
		return
	_pan_tw = create_tween()
	_pan_tw.tween_property(layer, "position:x", to, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Wheel and trackpad pan the map; a press that moves DRAG_PX becomes a drag that pans it (and enters no room).
func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or layer == null or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if peek and e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo \
			and (e as InputEventKey).keycode == KEY_ESCAPE and not _modal_open():
		get_viewport().set_input_as_handled()
		peek_closed.emit()             # Esc returns to the rewards, as the Rewards button does
		return
	if _modal_open():
		return
	var k := stage.scale.x if stage.scale.x > 0.0 else 1.0
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT:
				if mb.pressed:
					pan_by(WHEEL_PX * maxf(mb.factor, 1.0))
			MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
				if mb.pressed:
					pan_by(-WHEEL_PX * maxf(mb.factor, 1.0))
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_pressing = true
					dragged = false
					_press_at = mb.position
				else:
					_pressing = false
	elif e is InputEventPanGesture:
		var pg := e as InputEventPanGesture
		pan_by(-(pg.delta.x if absf(pg.delta.x) > absf(pg.delta.y) else pg.delta.y) * 18.0)
	elif e is InputEventMouseMotion and _pressing:
		var mm := e as InputEventMouseMotion
		if not dragged and mm.position.distance_to(_press_at) >= DRAG_PX:
			dragged = true
			preview.visible = false
		if dragged:
			pan_by(mm.relative.x / k)


## The card details of room `id`'s card (its CardInspector, flying out of the card on the map); null for a room
## without a card face (a ? or rest room) or while one is already open.
func inspect_room(id: int) -> CardInspector:
	var node: MapRoom = rooms.get(id)
	if node == null or not (node.card is CardWidget) or CardInspector.open_count() > 0:
		return null
	var cw := node.card as CardWidget
	preview.visible = false
	Sfx.play("select")
	return CardInspector.open(self, cw.view, Callable(), CardInspector.source_rect(cw))


func _modal_open() -> bool:
	if CardInspector.open_count() > 0:
		return true
	for c in get_children():
		if c is GiltModal or c is GiltDropdown:
			return true
	return false


# ---------------------------------------------------------------- state

## Shows every room's state: entered (dark grey, ticked), passed (faded), reachable (glowing, clickable).
func refresh() -> void:
	var can := run.reachable()
	for id in rooms:
		var node: MapRoom = rooms[id]
		node.reachable = id in can and not walking
		node.peeked = peek
		node.visited = id in run.visited and id != run.just_done
		node.passed = run.is_passed(id)
		node.apply()
	threads.queue_redraw()


## After a room: the room just done burns (then stays dark grey), the run forgets it was just done and is saved.
func _after_room() -> void:
	var id := run.just_done
	if id == -1 or not rooms.has(id):
		return
	var node: MapRoom = rooms[id]
	run.just_done = -1
	run.save()
	node.burn(BURN_S)


func _on_room_hovered(id: int, on: bool) -> void:
	if not on:
		preview.visible = false
		return
	(preview as EncounterPreview).show_room(run, id)
	# Its foot on the Deck button's line and its right edge on the HUD's, whatever its size.
	preview.position = Vector2(PREVIEW_RIGHT - preview.size.x, PREVIEW_FOOT - preview.size.y)
	preview.visible = true


func _on_room_pressed(id: int) -> void:
	if peek or walking or dragged or not (id in run.reachable()):
		return
	walking = true
	refresh()
	Sfx.play("zone_pick")
	var to := marker_spot(id)
	if UIStyle.reduce_motion:
		marker.position = to
		room_chosen.emit(id)
		return
	focus_on(to.x + MapMarker.TIP.x)
	var tw := create_tween()
	tw.tween_property(marker, "position", to, WALK_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(0.15)
	tw.tween_callback(func(): room_chosen.emit(id))


# ---------------------------------------------------------------- parts

## One room on the map. A card (the tilted "Card" node: the card face with the burn shader, the brass pin and the
## badge on its bottom edge) or a token; while it can be entered it pulses in the game's "can act" blue (owner,
## 9 Dec 2026, second round: CardOverlays.ready_glow, one clean glow), it is faded once passed, dark grey and ticked
## once entered. Hovering any room lifts it a little and outlines it (owner, 9 Dec 2026; a room that can be entered
## keeps its blue glow instead of the outline); only a room that can be entered shows the pointing hand.
class MapRoom extends Control:
	signal pressed(id: int)
	signal hovered(id: int, on: bool)
	## A right-click on a fight's card (owner, 9 Dec 2026, batch 4: "right click on the card displayed on the map node to
	## see its details").
	signal inspect_requested(id: int)
	var id := -1
	var kind := ""
	var token := false
	## The tilted card node (null for a token): the card face, its frame and its badge are its children.
	var tilt: Control
	## The card face taking the burn material (a CardWidget, or the ? room's art).
	var card: Control
	var frame: CardFrame
	var reachable := false
	## The map is only being viewed (CampaignMapScreen.peek): the room cannot be entered, so no hand cursor.
	var peeked := false
	var visited := false
	var passed := false
	## Where the room rests on the map (the hover lifts it from here).
	var home := Vector2.ZERO
	var _hover := false
	## 0..1: how far the hover look (outline, lift, grow) has eased in.
	var _hover_k := 0.0
	var _hover_tw: Tween

	func _init(p_id: int, p_kind: String, sz: Vector2) -> void:
		id = p_id
		kind = p_kind
		name = "Room%d" % id
		size = sz
		custom_minimum_size = sz
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(set_hover.bind(true))
		mouse_exited.connect(set_hover.bind(false))

	func _ready() -> void:
		set_process(reachable)

	## The blue glow breathes (CardOverlays.ready_pulse, steady under reduced motion): redrawn each frame while
	## the room can be entered.
	func _process(_d: float) -> void:
		queue_redraw()

	## True while the pointer is over the room.
	func hovering() -> bool:
		return _hover

	## The hover look on or off: the outline, a small lift and grow (eased; at once with reduced motion), the
	## preview; the hovered room is drawn over its neighbours.
	func set_hover(on: bool) -> void:
		if _hover == on:
			return
		_hover = on
		if on and get_parent() != null:
			get_parent().move_child(self, -1)   # over its neighbours; still under the marker (drawn after PinnedNodes)
		hovered.emit(id, on)
		if _hover_tw != null:
			_hover_tw.kill()
		var to := 1.0 if on else 0.0
		if UIStyle.reduce_motion or not is_inside_tree():
			_set_hover_k(to)
			return
		_hover_tw = create_tween()
		_hover_tw.tween_method(_set_hover_k, _hover_k, to, UIStyle.dur(CampaignMapScreen.HOVER_S)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	func _set_hover_k(k: float) -> void:
		_hover_k = k
		# The lift is smaller than the grow at the room's foot, so the pointer never slips off its lower edge.
		var motion := 0.0 if UIStyle.reduce_motion else k
		scale = Vector2.ONE * (1.0 + CampaignMapScreen.HOVER_GROW * motion)
		position = home - Vector2(0, CampaignMapScreen.HOVER_LIFT * motion)
		queue_redraw()

	func apply() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if reachable and not peeked else Control.CURSOR_ARROW
		var mat := (card as CanvasItem).material as ShaderMaterial if card != null else null
		if mat != null:
			mat.set_shader_parameter("char_amt", 1.0 if visited else 0.0)
		var glyph := _glyph()
		if glyph != null:
			glyph.modulate = CampaignMapScreen.CHARRED_MARK if visited else Color.WHITE
		modulate = Color(1, 1, 1, 0.38) if passed else Color.WHITE
		if frame != null:
			frame.ticked = visited
			frame.queue_redraw()
		set_process(reachable and not UIStyle.reduce_motion)
		queue_redraw()

	## The ? room's mark (null for the other rooms).
	func _glyph() -> Control:
		return card.get_node_or_null("UnknownGlyph") as Control if card != null else null

	## The room just done catches fire and is left charred grey (`secs`), with a few embers.
	func burn(secs: float) -> void:
		# Owner, 9 Dec 2026, batch 4: the burn starts BURN_DELAY after the map shows, not at once.
		if not UIStyle.reduce_motion and is_inside_tree():
			await get_tree().create_timer(CampaignMapScreen.BURN_DELAY).timeout
			if not is_inside_tree():
				return
		var mat := (card as CanvasItem).material as ShaderMaterial if card != null else null
		Sfx.play("destroy")
		if mat == null or UIStyle.reduce_motion or not is_inside_tree():
			visited = true
			apply()
			return
		var embers := CPUParticles2D.new()
		embers.name = "Embers"
		var csz := CampaignMapScreen.card_size(kind)
		embers.position = Vector2(size.x / 2.0, CampaignMapScreen.PAD + csz.y * 0.8)
		embers.amount = 30
		embers.lifetime = 0.9
		embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		embers.emission_rect_extents = Vector2(csz.x / 2.0, 12)
		embers.direction = Vector2(0, -1)
		embers.spread = 25.0
		embers.gravity = Vector2(0, -60)
		embers.initial_velocity_min = 20.0
		embers.initial_velocity_max = 60.0
		embers.scale_amount_min = 1.5
		embers.scale_amount_max = 3.5
		embers.color = Color("ffb050")
		embers.one_shot = false
		add_child(embers)
		var tw := create_tween()
		tw.tween_method(func(v): mat.set_shader_parameter("burn", v), 0.0, 1.0, secs).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_method(func(v): mat.set_shader_parameter("char_amt", v), 0.0, 1.0, secs * 0.6).set_delay(secs * 0.55)
		var glyph := _glyph()
		if glyph != null:   # the ? room's mark greys with its card
			tw.parallel().tween_property(glyph, "modulate", CampaignMapScreen.CHARRED_MARK, secs * 0.6).set_delay(secs * 0.55)
		tw.tween_callback(func():
			embers.emitting = false
			mat.set_shader_parameter("burn", 0.0)
			visited = true
			apply())
		tw.tween_interval(1.0)
		tw.tween_callback(embers.queue_free)

	## The game's "can act" glow (UIStyle.READY, breathing with CardOverlays.ready_pulse) round a card `sz` (corner
	## `rad`) centred at `at`, tilted `rot`: drawn REACH_GLOW_K bolder. Leaves the draw transform as it found it.
	func _reach_glow(at: Vector2, rot: float, sz: Vector2, rad: float) -> void:
		var k := CampaignMapScreen.REACH_GLOW_K
		draw_set_transform(at, rot, Vector2(k, k))
		CardOverlays.ready_glow(self, Rect2(-sz / (2.0 * k), sz / k), rad / k, 1.0, CardOverlays.ready_pulse())
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _gui_input(e: InputEvent) -> void:
		# On release, so a press that turns into a drag of the map enters no room (the screen knows it dragged).
		if reachable and e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			pressed.emit(id)
		elif card is CardWidget and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			accept_event()
			inspect_requested.emit(id)

	func _draw() -> void:
		var c := CampaignMapScreen
		if token:
			var cc := size / 2.0
			var r := c.TOKEN / 2.0
			if reachable:
				_reach_glow(cc, 0.0, Vector2(r, r) * 2.0, r)
			if _hover_k > 0.0 and not reachable:
				draw_arc(cc, r + 8.5, 0.0, TAU, 64, Color(0.1, 0.06, 0.03, 0.7 * _hover_k), 2.0, true)
				draw_arc(cc, r + 6.0, 0.0, TAU, 64, Color(c.HOVER_LINE, _hover_k), 3.0, true)
			# Owner, 9 Dec 2026, batch 4: one clean circle, its shading and shadow centred on it (the offset shadow and
			# the off-centre highlight read as a second, misaligned disc).
			for k in 6:
				draw_circle(cc + Vector2(0, 3), r + 4.0 - float(k) * 0.8, Color(0, 0, 0, 0.07), true, -1.0, true)
			var lit := Color("f0a85a") if not visited else Color("6a6260")
			var dark := Color("8a3a16") if not visited else Color("2a2624")
			for k in 10:
				var t := float(k) / 9.0
				draw_circle(cc, r * (1.0 - t * 0.9), dark.lerp(lit, t), true, -1.0, true)
			draw_arc(cc, r, 0.0, TAU, 64, Color("2a1c0c"), 1.5, true)
			draw_arc(cc, r - 6.0, 0.0, TAU, 64, Color(0, 0, 0, 0.25), 2.0, true)
			var ic := Gilt.icon("flame-kindling")
			if ic != null:
				draw_texture_rect(ic, Rect2(cc - Vector2(18, 18), Vector2(36, 36)), false, Color("fff1dc") if not visited else Color("bdb5ae"))
			return
		var sz: Vector2 = c.card_size(kind)
		var rot := deg_to_rad(tilt.rotation_degrees) if tilt != null else 0.0
		# Drawn about the card's centre, tilted like it.
		draw_set_transform(Vector2(c.PAD, c.PAD) + sz / 2.0, rot, Vector2.ONE)
		var local := Rect2(-sz / 2.0, sz)
		var rad := GiltCardFace.radius_for(sz.x) if not (kind in c.BACK_ART) else 4.0
		GiltDraw.box(self, Rect2(local.position + Vector2(3, 8), local.size), Color(0, 0, 0, 0.6), Color.TRANSPARENT, rad)
		# Elites, the boss and ? rooms wear their own colour under the pointer (batch 4), in place of the blue glow of a
		# room that can be entered; a combat that can be entered keeps its blue glow alone (the lift and grow are the
		# cue), so the two never stack into a double border.
		var coloured := kind in ["elite", "boss", "unknown"]
		var line_k := _hover_k if (not reachable or coloured) else 0.0
		if reachable and not (coloured and _hover_k >= 0.5):
			_reach_glow(Vector2(c.PAD, c.PAD) + sz / 2.0, rot, sz, rad)
			draw_set_transform(Vector2(c.PAD, c.PAD) + sz / 2.0, rot, Vector2.ONE)
		if line_k > 0.0:
			GiltDraw.box(self, local.grow(8.0), Color.TRANSPARENT, Color(0.1, 0.06, 0.03, 0.7 * line_k), 10.0, 2.0)
			GiltDraw.box(self, local.grow(5.5), Color.TRANSPARENT, Color(c.hover_line(kind), line_k), 8.0, 3.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A pinned card's frame over its art (design "Pinned Card"): the gold outline (red for an elite, violet for a ?
## room), the fine inner trim, the brass pin at the top and, once entered, the tick (design "Visited Mark").
class CardFrame extends Control:
	var kind := ""
	var outline := true
	var ticked := false

	func _init(sz: Vector2, p_kind: String) -> void:
		size = sz
		kind = p_kind
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if outline:
			var line: Color = CampaignMapScreen.CARD_LINE
			if kind == "elite":
				line = CampaignMapScreen.ELITE_LINE
			elif kind == "unknown":
				line = CampaignMapScreen.UNKNOWN_LINE
			GiltDraw.box(self, r, Color.TRANSPARENT, line, 4.0)
			GiltDraw.box(self, r.grow(-3.0), Color.TRANSPARENT, Color("f3dda455"), 3.0)
		var pin := Vector2(size.x / 2.0, 5.0)
		draw_circle(pin + Vector2(3, 5), 6.5, Color(0, 0, 0, 0.5), true, -1.0, true)
		for k in 6:
			var t := float(k) / 5.0
			draw_circle(pin - Vector2(1.5, 1.5) * (1.0 - t), 7.5 * (1.0 - t * 0.85), Color("5a3a16").lerp(Color("fff1c8"), t), true, -1.0, true)
		draw_arc(pin, 7.5, 0.0, TAU, 24, Color("2a1c0c"), 0.8, true)
		if ticked:
			# On the card's top-right corner, clear of the pin and of the player's marker above it (design review 1, m18).
			var c := Vector2(size.x + 6.0, 2.0)
			draw_circle(c, 13.0, Color("2a1f12"), true, -1.0, true)
			draw_arc(c, 12.5, 0.0, TAU, 32, Color("c9a15e"), 1.0, true)
			var ic := Gilt.icon("check")
			if ic != null:
				draw_texture_rect(ic, Rect2(c - Vector2(8, 8), Vector2(16, 16)), false, Gilt.GOLD_L)


## A room's round badge: dark disc, a coloured ring and the kind's icon.
class Badge extends Control:
	var icon_name := ""
	var col := Color.WHITE
	## The icon's size as a share of the badge's diameter.
	var icon_k := 0.5

	func _init(p_icon: String, p_col: Color, px: float, p_icon_k: float = 0.5) -> void:
		icon_name = p_icon
		col = p_col
		icon_k = p_icon_k
		custom_minimum_size = Vector2(px, px)
		size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := minf(size.x, size.y) / 2.0
		var cc := size / 2.0
		draw_circle(cc, r, Color("0d0b0a"), true, -1.0, true)
		draw_arc(cc, r - 0.5, 0.0, TAU, 40, col, 1.0, true)
		var ic := Gilt.icon(icon_name)
		if ic != null:
			var s := r * 2.0 * icon_k
			draw_texture_rect(ic, Rect2(cc - Vector2(s, s) / 2.0, Vector2(s, s)), false, col)


## The threads between rooms (design "Threads"): a soft shadow under each; ahead red, the road taken gold with a
## glow; threads out of rooms left behind faded.
class MapThreads extends Control:
	var map_screen: CampaignMapScreen

	func _init(s: CampaignMapScreen) -> void:
		map_screen = s
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var run := map_screen.run
		var path := [-1] + run.visited
		var taken := {}
		for i in range(1, path.size()):
			taken["%d>%d" % [path[i - 1], path[i]]] = true
		# The start: threads from the marker's start spot to the first floor.
		for id in CampaignMap.floor_ids(run.map, 0):
			_thread(map_screen.room_centre(-1), map_screen.room_centre(id), taken.has("-1>%d" % id), run.position != -1 and not taken.has("-1>%d" % id))
		for r in run.map["rooms"]:
			for to in r["links"]:
				var key := "%d>%d" % [int(r["id"]), int(to)]
				var faded := run.is_passed(int(r["id"])) or run.is_passed(int(to))
				_thread(map_screen.room_centre(int(r["id"])), map_screen.room_centre(int(to)), taken.has(key), faded and not taken.has(key))

	func _thread(a: Vector2, b: Vector2, is_taken: bool, faded: bool) -> void:
		var pts := curve(a, b)
		draw_polyline(_shift(pts, Vector2(3, 5)), Color(0, 0, 0, 0.3 if not faded else 0.1), 3.0, true)
		var ink := CampaignMapScreen.THREAD_INK
		if faded:
			ink.a *= 0.35
		if is_taken:
			draw_polyline(pts, CampaignMapScreen.THREAD_GLOW, 9.0, true)
			draw_polyline(pts, ink, 5.5, true)
			draw_polyline(pts, CampaignMapScreen.THREAD_TAKEN, 3.2, true)
		else:
			var col := CampaignMapScreen.THREAD_FUTURE
			if faded:
				col.a = 0.25
			draw_polyline(pts, ink, 4.8, true)
			draw_polyline(pts, col, 2.8, true)

	## The thread from `a` to `b` as drawn (a gentle sag), as points.
	static func curve(a: Vector2, b: Vector2) -> PackedVector2Array:
		var mid := (a + b) / 2.0 + Vector2(0, (b.x - a.x) * 0.08)
		var out := PackedVector2Array()
		for i in 17:
			var t := float(i) / 16.0
			out.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
		return out

	static func _shift(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		for v in p:
			out.append(v + d)
		return out


## The player's marker (design "Player Marker"): a gold map pin with the player's avatar in a circle in its head
## (owner, 9 Dec 2026: PlayerProfile.avatar(); the person icon when there is none).
class MapMarker extends Control:
	const SIZE := Vector2(56, 72)
	const TIP := Vector2(28, 72)
	const HEAD := 28.0
	const FACE := 46.0
	var avatar: GiltAvatar

	func _init(tex: Texture2D = null) -> void:
		size = SIZE
		custom_minimum_size = SIZE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if tex != null:
			avatar = GiltAvatar.new(tex, FACE)
			avatar.name = "Avatar"
			avatar.ring = Color("3a2410")
			avatar.position = Vector2(HEAD, HEAD) - Vector2(FACE, FACE) / 2.0
			add_child(avatar)

	func _draw() -> void:
		var c := Vector2(HEAD, HEAD)
		var pts := PackedVector2Array()
		for i in 33:
			var a := PI * 0.75 + (TAU * 0.75) * float(i) / 32.0
			pts.append(c + Vector2(cos(a), sin(a)) * HEAD)
		pts.append(TIP)
		var shadow := PackedVector2Array()
		for p in pts:
			shadow.append(p + Vector2(2, 5))
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.6))
		var cols := PackedColorArray()
		for p in pts:
			cols.append(Color("f6e2a8").lerp(Color("7a5426"), clampf(p.y / SIZE.y, 0.0, 1.0)))
		draw_polygon(pts, cols)
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color("3a2410"), 1.0, true)
		draw_circle(c, FACE / 2.0, Color("1a1410"), true, -1.0, true)
		if avatar == null:
			var ic := Gilt.icon("user")
			if ic != null:
				draw_texture_rect(ic, Rect2(c - Vector2(13, 13), Vector2(26, 26)), false, Gilt.GOLD_L)


## A HUD pill (design "Stat HP" / "Stat Gold"): icon and figure. Owner, 9 Dec 2026 (second round): the cog sits
## in the same pill (pill_style). The units ("HP", "Gold") are not shown: the heart and the coin say it (UI text
## rule); `unit` names the pill (StatHP, StatGold).
class StatPill extends PanelContainer:
	const HEIGHT := 44.0

	## The pill's look: dark fill, a thin gold line, round ends.
	static func pill_style() -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("100d0bee")
		sb.border_color = Color("c9a15e66")
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(int(HEIGHT / 2.0))
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		return sb

	func _init(icon: String, value: String, unit: String, col: Color) -> void:
		name = "Stat" + unit
		add_theme_stylebox_override("panel", pill_style())
		custom_minimum_size = Vector2(0, HEIGHT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 9)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		var ic := Gilt.icon_rect(icon, 17.0, col)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
		var v := Gilt.heading(value, 16, Color("efe5d2"), 2.0, false)
		v.name = "Value"
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(v)


## The floor track under the title (design "Floor Track"): a diamond per floor, the current one larger, the floors
## passed gold, the rest dim; the boss's skull and crossbones at the end.
class FloorTrack extends Control:
	var floors := 12
	var at := 0

	func _init(n: int, current: int) -> void:
		floors = n
		at = current
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var step := 12.0
		var w := step * float(floors) + 16.0
		var x := (size.x - w) / 2.0
		var y := size.y / 2.0
		# A dark pill behind the diamonds, so they read over the parchment.
		var mark := CampaignMapScreen.TRACK_BOSS_ICON
		GiltDraw.box(self, Rect2(Vector2(x - 17.0, y - 13.0), Vector2(w + 17.0 + mark - 2.0, 26.0)), Color("100d0bdd"),
			Color("c9a15e66"), 13.0)
		for i in floors:
			var f := i + 1
			var big := f == at
			var px := 11.0 if big else 7.0
			GiltDraw.diamond(self, Vector2(x + step * i + 4.0, y), px, -1.0, 1.0 if f <= at else 0.35)
		var ic := Gilt.icon(String(CampaignMapScreen.KIND_ICON["boss"]))
		if ic != null:
			draw_texture_rect(ic, Rect2(Vector2(x + step * floors + 1.0, y - mark / 2.0), Vector2(mark, mark)), false,
				CampaignMapScreen.KIND_COL["boss"])


## The preview of a hovered room (design "Encounter Preview"): its kind, name and rewards. No line about the room
## (design review 1, m17, 9 Dec 2026: the reward chips show it; show, don't tell).
class EncounterPreview extends PanelContainer:
	## The panel's width and inner margin.
	const WIDTH := 300.0
	const PAD := 18.0
	var _kind: Label
	var _title: Label
	var _chips: HBoxContainer
	var _icon: TextureRect

	func _init() -> void:
		custom_minimum_size = Vector2(WIDTH, 0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("100d0bf5")
		sb.border_color = Color("c9a6f5")
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.set_content_margin_all(PAD)
		sb.shadow_color = Color(0, 0, 0, 0.8)
		sb.shadow_size = 14
		add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 12)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		_icon = Gilt.icon_rect("sparkles", 14.0, Color("c9a6f5"))
		_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(_icon)
		_kind = Gilt.eyebrow("UNKNOWN", 12, Color("c9a6f5"), 4.0)
		top.add_child(_kind)
		v.add_child(top)
		_title = Gilt.heading("", 20, Gilt.IVORY, 2.0, true)
		# A long deck name wraps inside the panel's width (the panel never grows past the screen's edge).
		_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_title.custom_minimum_size.x = WIDTH - PAD * 2.0
		v.add_child(_title)
		v.add_child(GiltSection.new("Rewards", 11))
		_chips = HBoxContainer.new()
		_chips.add_theme_constant_override("separation", 8)
		v.add_child(_chips)

	func show_room(run: CampaignRun, id: int) -> void:
		var r := run.room(id)
		var kind := String(r["kind"])
		var col: Color = CampaignMapScreen.KIND_COL[kind]
		(get_theme_stylebox("panel") as StyleBoxFlat).border_color = col
		_icon.texture = Gilt.icon(String(CampaignMapScreen.KIND_ICON[kind]))
		var ipx: float = CampaignMapScreen.BOSS_PREVIEW_ICON if kind == "boss" else CampaignMapScreen.PREVIEW_ICON
		_icon.custom_minimum_size = Vector2(ipx, ipx)
		_icon.modulate = col
		_kind.text = String(CampaignMapScreen.KIND_NAME[kind]).to_upper()
		_kind.add_theme_color_override("font_color", col)
		match kind:
			"combat", "elite", "boss":
				_title.text = run.enemy_name(id)
			"rest":
				_title.text = "A Quiet Camp"
			_:
				_title.text = "A Strange Altar"
		for c in _chips.get_children():
			_chips.remove_child(c)   # out of the row at once, so the panel's size counts only the new chips
			c.queue_free()
		var gold := int((run.cfg.get("gold", {}) as Dictionary).get(kind, 0))
		if gold > 0:
			_chips.add_child(_chip("coins", GemBank.text(gold)))
		match kind:
			"combat", "elite":
				_chips.add_child(_chip("layers", "A card"))
			"rest":
				_chips.add_child(_chip("heart", "Heal"))
			"boss":
				_chips.add_child(_chip("trophy", "Victory"))
		reset_size()

	static func _chip(icon: String, text: String) -> Control:
		var p := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = Color("c9a15e88")
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(14)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		p.add_theme_stylebox_override("panel", sb)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		h.add_child(Gilt.icon_rect(icon, 12.0, Gilt.GOLD))
		var l := Gilt.body(text, 13, Gilt.PARCH)
		h.add_child(l)
		p.add_child(h)
		return p
