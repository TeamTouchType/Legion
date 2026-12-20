class_name CampaignMapScreen
extends Control
## The campaign map: the run's rooms (MapRoom) pinned to a parchment map on a wooden table, joined by thread, the player's
## marker on the room they stand on. Drawn on a stage with the window's shape, never smaller than the 1600 x 1000 design: the
## bar spans it, the legend and the previews keep to its corners, and a wider window shows more of the map. The map is wider
## than the screen and pans in a layer under the fixed HUD.
##
## The threads ahead are red, the road taken is gold. Hovering a room shows its preview (bottom right) and greys every room
## off the routes through it. Clicking a room the player can enter walks the marker there, then `room_chosen`. Returning from
## a room, the one just done burns or flips over (MapRoom); the rooms left behind and those no longer in reach are greyed.
##
## The start: a new run opens on the map with the marker on the Draft node (the player's card back, left of the first floor).
## While the run is in its draft (CampaignRun.state "draft") it is the only room that can be entered; clicking it emits
## draft_chosen. Once the deck is drafted it is ticked and dark grey, like a room done.

## A room the player can enter was chosen (after the marker reached it).
signal room_chosen(id: int)
## The Draft node was clicked while the run is in its draft: Main opens the opening draft.
signal draft_chosen
## The map's menu: back to the main menu (the run stays saved).
signal leave_requested
## The map's menu: give up the run.
signal abandon_requested
## The map's menu: Quit: the run is saved and the game quits, as the main menu's Quit.
signal quit_requested
## Peek mode (the map viewed from the rewards or from the opening draft): the map as it stands, rooms hoverable but never
## entered, the run's live HP and gold, and a button that emits this to go back.
signal peek_closed

## The design's frame: the stage's least size (`stage.size` is the live one).
const STAGE := StageLayout.STAGE
## Panning: a press that moves this far is a drag (it does not enter a room); a wheel notch moves this far.
const DRAG_PX := 6.0
const WHEEL_PX := 90.0
## Where the player's room sits across the screen when the map opens (a share of the screen's width).
const FOCUS_AT := 0.32
## Seconds a room takes to grey, or to light again.
const FOCUS_S := 0.18
## The map art (its torn edges transparent, tools/gen_campaign_map_art.py) and the wooden table behind it.
const MAP_ART := "res://assets/art/campaign/map_parchment.webp"
const TABLE_ART := "res://assets/art/campaign/wood_table.webp"
## The table's shade (a touch darker than the texture, so the parchment and the HUD stand out).
const TABLE_TINT := Color(0.95, 0.93, 0.92)
## The map's shadow on the table: layers of the map art in black, each this far down-right and this opaque.
const MAP_SHADOW := [[Vector2(3, 6), 0.32], [Vector2(7, 14), 0.2], [Vector2(12, 22), 0.1]]
## The Draft node's key in `pos` (MapLayout's start spot).
const DRAFT_ID := -1
## How far the marker's tip reaches into the top of the room it stands on.
const MARKER_IN := 10.0
## Where the hovered room's preview stands on the design's frame: its foot, and its right edge (the bar's icons' right
## edge). On a larger stage it keeps the same distance from the bottom right corner (_place_preview).
const PREVIEW_FOOT := 978.0
const PREVIEW_RIGHT := 1552.0
## The legend's distance from the window's left and bottom edges.
const LEGEND_EDGE := 16.0
const LEGEND_SIZE := Vector2(190, 230)
## The width of the map's menu (the cog's dropdown).
const MENU_W := 270.0
## The toast of a room clicked while the rewards are open, and how long it shows.
const PEEK_TOAST := "Finish picking your rewards first!"
const TOAST_S := 2.4
## The threads: ahead, the road taken and its glow.
const THREAD_FUTURE := Color("b8342cea")
const THREAD_TAKEN := Color("e6c886")
const THREAD_GLOW := Color("f0c06a88")
## The dark edge under every thread, so it reads on the light parchment.
const THREAD_INK := Color(0.12, 0.06, 0.03, 0.55)
## The draft's three-card fan is wide and short, so its top bar button is drawn larger to read the same.
const DRAFT_BUTTON_PX := 27.0
## The boss's mark is bigger than the other kinds' in the legend (the icon's share of the circle) and in the preview (px).
const BOSS_LEGEND_ICON_K := 0.74
const PREVIEW_ICON := 14.0
const BOSS_PREVIEW_ICON := 20.0
const KIND_NAME := {"combat": "Combat", "elite": "Elite", "unknown": "Unknown", "rest": "Rest", "boss": "Boss", "draft": "Draft"}
## The marker's walk (s).
const WALK_S := 0.7

## The run shown.
var run: CampaignRun
## Peek mode (see peek_closed) and the live HP and gold it shows (-1: the run's own).
var peek := false
## What the peek's way back returns to: "rewards" (a room's rewards) or "draft" (the opening draft).
var peek_back := "rewards"
var peek_hp := -1
var peek_gold := -1
## Peek mode: the room whose rewards are still being picked (-1: none). Its card is not burnt yet and shows the present;
## clicking it goes back to the rewards.
var open_room := -1
## The scaled stage holding the design's frame.
var stage: Control
## Room id -> its node on the map; the marker; the preview panel.
var rooms: Dictionary = {}
## The Draft node at the start spot (not in `rooms`: it is not a room of the map).
var draft_node: MapRoom
## The HUD's settings cog (the map's menu; in peek it opens Settings at once).
var menu_cog: MenuCog
## The rules reference opened from the bar's book.
var appendix: GameAppendix
## The top bar (the series pages' band: title, floor track, HP, gold, deck, cog).
var top_bar: GiltTopBar
## The map's toast (a room clicked while the rewards are open), made on first use.
var toast: Label
var _toast_tw: Tween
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
## True once the map was panned (by the player or a walk): until then a change of the window's shape keeps the marker in
## focus.
var _panned := false
var legend: Control
var _grade: Control
## The greying of each room (id -> 0..1, -1: the start) as drawn, and where it is easing to.
var _dim: Dictionary = {}
var _dim_to: Dictionary = {}
## The rooms on a route through the hovered room (CampaignMap.through), empty while none is hovered.
var _focus: Dictionary = {}
## The room whose routes are lit (-2: none).
var focus_id := -2


func _init(p_run: CampaignRun) -> void:
	run = p_run
	name = "CampaignMap"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	add_child(_backdrop())
	stage = StageLayout.make(self)
	stage.clip_contents = true
	_size_stage()
	_build()
	resized.connect(_fit)
	_fit()
	if not peek:
		_after_room.call_deferred()


## The wooden table filling the whole screen behind the map art and its transparent torn edges: TABLE_ART tiled, fixed while the map slides over it.
func _backdrop() -> TextureRect:
	var bg := TextureRect.new()
	bg.name = "Backdrop"
	bg.texture = load(TABLE_ART)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_TILE
	bg.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	bg.modulate = TABLE_TINT
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


## Gives the stage the window's shape: the whole window, at the scale that keeps it at least STAGE.
func _size_stage() -> void:
	var k := StageLayout.fit(size)
	stage.scale = Vector2(k, k)
	stage.position = Vector2.ZERO
	stage.size = (size / k).max(STAGE) if size.x > 0.0 and size.y > 0.0 else STAGE


## Follows the window: the stage, then everything that keeps to its edges.
func _fit() -> void:
	if stage == null:
		return
	_size_stage()
	var s := stage.size
	top_bar.size = Vector2(s.x, GiltTopBar.H)
	_grade.size = s
	legend.size = LEGEND_SIZE.max(legend.get_combined_minimum_size())
	legend.position = Vector2(LEGEND_EDGE, s.y - LEGEND_EDGE - legend.size.y)
	# A window taller than the design: the map stays in the middle of its height.
	layer.position.y = floorf((s.y - STAGE.y) / 2.0)
	_place_preview()
	if _panned:
		pan_by(0.0)
	else:
		focus_on(marker.position.x + MapMarker.TIP.x, false)


## The preview at the stage's bottom right, whatever its size.
func _place_preview() -> void:
	preview.position = stage.size - (STAGE - Vector2(PREVIEW_RIGHT, PREVIEW_FOOT)) - preview.size


# ---------------------------------------------------------------- building

func _build() -> void:
	pos = MapLayout.compute(run.map, run.derive("layout"))
	map_w = MapLayout.width(run.floors())
	layer = Control.new()
	layer.name = "MapLayer"
	layer.size = Vector2(map_w, STAGE.y)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(layer)
	var art := MapLayout.art_rect(run.floors(), STAGE.y, GiltTopBar.H)
	# The map's soft shadow on the table: the art's own shape in black, a few layers down-right.
	for i in MAP_SHADOW.size():
		var sh := TextureRect.new()
		sh.name = "MapShadow%d" % i
		sh.texture = load(MAP_ART)
		sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sh.stretch_mode = TextureRect.STRETCH_SCALE
		sh.position = art.position + (MAP_SHADOW[i][0] as Vector2)
		sh.size = art.size
		sh.modulate = Color(0, 0, 0, float(MAP_SHADOW[i][1]))
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(sh)
	var table := TextureRect.new()
	table.name = "MapArt"
	table.texture = load(MAP_ART)
	table.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# The parchment, a little smaller than the screen and centred on its height: every room sits on it (MapLayout.art_rect).
	table.stretch_mode = TextureRect.STRETCH_SCALE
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
	draft_node = _draft_node()
	holder.add_child(draft_node)
	for r in run.map["rooms"]:
		var node := _room_node(r)
		holder.add_child(node)
		rooms[int(r["id"])] = node
	marker = MapMarker.new(PlayerProfile.avatar())
	marker.name = "PlayerMarker"
	# Drawn after every room, a hovered one too: a hovered card must not cover the marker.
	# A hovered room rises over its neighbours by tree order inside PinnedNodes (MapRoom.set_hover), never by z_index,
	# which would also lift it over the marker and the HUD.
	layer.add_child(marker)
	marker.position = marker_spot(run.position)
	_grade = _candle_grade()
	stage.add_child(_grade)
	_hud()
	refresh()
	focus_on(marker.position.x + MapMarker.TIP.x, false)


## The middle is left as it is; only the edges darken a little, most in the corners.
func _candle_grade() -> Control:
	var c := TextureRect.new()
	c.name = "CandleGrade"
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


## Where room `id`'s card centre sits on the map (the boss: its card's centre; -1: the start spot).
func room_centre(id: int) -> Vector2:
	return pos[id]


## Where the marker stands for room `id` (-1: the start, the Draft node left of the first floor): its tip in the top
## of the card.
func marker_spot(id: int) -> Vector2:
	var c: Vector2 = pos[id]
	var h := MapRoom.card_size(RoomBadge.DRAFT_KIND if id == DRAFT_ID else String(run.room(id)["kind"])).y
	return c - Vector2(0, h / 2.0 - MARKER_IN) - MapMarker.TIP


func _room_node(r: Dictionary) -> MapRoom:
	var node := _placed(MapRoom.make(int(r["id"]), String(r["kind"]), r))
	node.pressed.connect(_on_room_pressed)
	node.hovered.connect(_on_room_hovered)
	node.inspect_requested.connect(inspect_room)
	return node


## The Draft node: the player's card back pinned at the start spot, with the draft's badge.
func _draft_node() -> MapRoom:
	var node := _placed(MapRoom.make(DRAFT_ID, RoomBadge.DRAFT_KIND, {"rot": -3.0}))
	node.name = "DraftRoom"
	node.pressed.connect(func(_id: int): _on_draft_pressed())
	node.hovered.connect(_on_draft_hovered)
	return node


## `node` at rest on its room's spot of the map.
func _placed(node: MapRoom) -> MapRoom:
	node.home = room_centre(node.id) - node.size / 2.0
	node.position = node.home
	return node


# ---------------------------------------------------------------- the HUD

func _hud() -> void:
	# The series pages' band: the road's title in its middle between diamonds, the floor track at its left, and at its right
	# HP, gold, the way back (peek), the deck, the rules and the menu, SeriesPage.TOOL_GAP apart.
	var bar := GiltTopBar.new("", "", false)
	bar.name = "MapTopBar"
	bar.back_button.visible = false
	bar.back_button.disabled = true
	bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bar.position = Vector2.ZERO
	bar.size = Vector2(stage.size.x, GiltTopBar.H)
	bar.set_title(CampaignRun.TITLE)
	bar.right_box.add_theme_constant_override("separation", SeriesPage.TOOL_GAP)
	stage.add_child(bar)
	top_bar = bar
	bar.left_box.add_child(RunBar.FloorTrack.make(run.floors(), run.floor_no()))
	var right := bar.right_box
	right.name = "RunStats"
	right.add_child(RunBar.Stat.new("heart", str(peek_hp if peek and peek_hp >= 0 else run.hp), "HP", Color("e0605a"), "Health"))
	right.add_child(RunBar.Stat.new("coins", GemBank.text(peek_gold if peek and peek_gold >= 0 else run.gold), "Gold", Gilt.GOLD_L,
		"Gold"))
	if peek:
		# The way back, between the gold and the deck, where the map's button sits on the page it was opened from.
		var draft := peek_back == "draft"
		var back := GiltIconButton.new(RoomBadge.DRAFT_ICON if draft else MapRoom.REWARDS_ICON, DRAFT_BUTTON_PX if draft else SeriesPage.COG_PX)
		back.name = "RewardsButton"
		back.tooltip_text = "Draft" if draft else "Rewards"
		back.ringed = true
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		back.pressed.connect(func(): peek_closed.emit())
		right.add_child(back)
	# The deck, shown in peek too (the room's live deck). Before the opening draft it opens an empty deck.
	var deck_btn := GiltIconButton.new("layers", SeriesPage.COG_PX)
	deck_btn.ringed = true
	deck_btn.name = "DeckButton"
	deck_btn.tooltip_text = "Deck"
	deck_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deck_btn.pressed.connect(show_deck)
	right.add_child(deck_btn)
	# The appendix: the rewards and draft bars' book, opening the same rules reference over the map.
	appendix = GameAppendix.new(null, self)
	appendix.build_plate()
	var book := GameAppendix.PageTool.new(null, appendix)
	book.ringed = true
	book.name = "AppendixButton"
	right.add_child(book)
	# The map's menu; in peek it opens Settings, as the post-game screen's cog.
	var cog := MenuCog.new()
	cog.name = "MenuButton"
	cog.icon_name = SeriesPage.MENU_ICON
	cog.tooltip_text = "Settings" if peek else "Menu"
	menu_cog = cog
	if peek:
		cog.handler = func(): cog.open_section("settings")
	else:
		cog.handler = func(): _open_menu(cog)
	right.add_child(cog)
	legend = _legend()
	stage.add_child(legend)
	preview = EncounterPreview.new()
	preview.name = "EncounterPreview"
	preview.visible = false
	stage.add_child(preview)


func _legend() -> Control:
	var p := GiltPanel.new(Vector4(18, 18, 18, 18), true)
	p.name = "MapLegend"
	p.size = LEGEND_SIZE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	v.add_child(Gilt.eyebrow("LEGEND", 11, Gilt.GOLD, 4.0))
	for k in ["combat", "unknown", "rest", "elite", "boss"]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.add_child(RoomBadge.new(RoomBadge.KIND_ICON[k], RoomBadge.KIND_COL[k], 26.0, BOSS_LEGEND_ICON_K if k == "boss" else RoomBadge.kind_icon_k(k)))
		var l := Gilt.body(String(KIND_NAME[k]), 15, Gilt.PARCH)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		v.add_child(h)
	return p


## The map's menu (the cog's dropdown): the run's seed (a line, not a choice), Settings, Main menu, Quit and Abandon campaign.
## A second press of the cog closes it. Main menu and Quit keep the run (it is saved), so they are plain; Abandon campaign
## ends it, so it is red.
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
		if id == "settings":
			open_settings()
		elif id == "leave":
			leave_requested.emit()
		elif id == "quit":
			quit_requested.emit()
		elif id == "abandon":
			abandon_requested.emit())
	dd.open_at(self, from.get_global_rect(), from)
	return dd


## The map menu's rows for a run of seed code `code` (GiltDropdown items), with the icons of the cog's Settings and the in-game
## menu.
static func menu_items(code: String) -> Array:
	return [[CampaignRun.pretty_code(code), "seed", "shuffle", "plain", "Seed"], ["Settings", "settings", "settings"],
		["Main menu", "leave", "log-out"], ["Quit to desktop", "quit", "x"], ["Abandon campaign", "abandon", "flag", "danger"]]


## Opens the Settings section over the map (MenuCog.open_section: the main menu cog's Settings, centred over the dimmed
## screen; Esc or its close button bring the map back). Returns the section's host, or null.
func open_settings() -> MenuCog.SectionHost:
	if menu_cog == null:
		return null
	menu_cog.open_section("settings")
	return menu_cog.section


## The View deck modal's size on the 1600 x 1000 stage, and the empty one's (before the opening draft).
const DECK_MODAL := Vector2(1400, 880)
const EMPTY_DECK_MODAL := Vector2(560, 380)
## The empty one's main button, at least this wide.
const DRAFT_CARDS := "Draft cards"
const DRAFT_CARDS_W := 260.0


## The run's deck in a modal (each copy, with its upgrades): the shared deck layout (DeckView). Before the opening draft a
## smaller modal with the empty state (the draft's three cards in the gold ring) and, while the Draft node can be entered, a
## Draft button that goes to the draft.
func show_deck() -> GiltModal:
	Sfx.play("select")
	if run.deck.is_empty():
		return _empty_deck()
	return DeckView.open_modal(self, DeckView.run_cards(run.deck, run.upgrades), "Your deck", "Deck · %d" % run.deck.size(),
		DECK_MODAL)


## The modal of a deck with no cards (not opened yet): the map's, and the opening draft's before its first pick.
static func empty_deck_modal() -> GiltModal:
	var m := GiltModal.new("Deck · 0", "Your deck", EMPTY_DECK_MODAL)
	m.name = "DeckModal"
	m.scrim_closes = true
	var es := CollectionUi.empty_state(RoomBadge.DRAFT_ICON, "No cards yet")
	es.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.body.add_child(es)
	return m


func _empty_deck() -> GiltModal:
	var m := empty_deck_modal()
	var es := m.body.get_node("EmptyState")
	# Goes to the draft as the map's Draft node does (from a peek out of the draft, back to it). The round close button and
	# the scrim still just close the modal.
	var go := Callable()
	if draft_open():
		go = _on_draft_pressed
	elif peek and peek_back == "draft":
		go = peek_closed.emit
	if go.is_valid():
		var b := GiltButton.new(DRAFT_CARDS, "primary")
		b.name = "DraftCards"
		b.min_width = DRAFT_CARDS_W
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.set_meta(Sfx.FAMILY_META, "primary")
		b.pressed.connect(func():
			m.close()
			go.call())
		es.add_child(b)
		EnterKey.flag(b)
	m.open(self)
	return m


# ---------------------------------------------------------------- panning

## The layer's x for a pan of `x` (it never shows past the map's ends; a window wider than the whole map centres it).
func clamp_pan(x: float) -> float:
	var room := stage.size.x - map_w
	return floorf(room / 2.0) if room >= 0.0 else clampf(x, room, 0.0)


## Pans the map by `dx` stage pixels (positive: the map moves right).
func pan_by(dx: float) -> void:
	if _pan_tw != null:
		_pan_tw.kill()
	_panned = true
	layer.position.x = clamp_pan(layer.position.x + dx)


## Pans so map x `x` sits at FOCUS_AT of the screen's width (eased when `animate`).
func focus_on(x: float, animate: bool = true) -> void:
	var to := clamp_pan(stage.size.x * FOCUS_AT - x)
	_panned = _panned or animate
	if not animate or UIStyle.reduce_motion or not is_inside_tree():
		if _pan_tw != null:
			_pan_tw.kill()
		layer.position.x = to
		return
	_pan_tw = UIStyle.retween(self, _pan_tw)
	_pan_tw.tween_property(layer, "position:x", to, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Wheel and trackpad pan the map; a press that moves DRAG_PX becomes a drag that pans it (and enters no room).
func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or layer == null or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if peek and e is InputEventKey and KeyBinds.is_cancel(e) and not _modal_open():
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
	if CardInspector.open_count() > 0 or (appendix != null and appendix.is_open()):
		return true
	for c in get_children():
		if c is GiltModal or c is GiltDropdown or c is MenuCog.SectionHost:
			return true
	return false


# ---------------------------------------------------------------- state

## Shows every room's state: entered (dark grey and ticked; a ? or rest room its done back), passed (greyed),
## out of reach (greyed the same), reachable (glowing, clickable).
func refresh() -> void:
	var can := run.reachable()
	for id in rooms:
		var node: MapRoom = rooms[id]
		node.reachable = id in can and not walking
		node.peeked = peek
		# The room just done shows the present until its burn turns it into the check; a ? room had nothing to pick.
		node.unpicked = id == open_room or (id == run.just_done and String(run.room(id)["kind"]) != "unknown")
		node.leads_back = peek and id == open_room
		node.visited = id in run.visited and id != run.just_done and id != open_room
		node.passed = run.is_passed(id)
		node.off_route = out_of_reach(id)
		node.apply()
	if draft_node != null:
		# The Draft node: the only room that can be entered while the run is in its draft, then done (ticked, grey).
		# Seen from the draft it leads back to it.
		draft_node.reachable = draft_open() and not walking
		draft_node.leads_back = from_draft()
		draft_node.peeked = peek
		draft_node.visited = not run.drafting()
		draft_node.passed = false
		draft_node.apply()
	_update_dims(false)


## The rooms still ahead of the player: where they stand (-1: the start) and every room they can go on to.
func live_rooms() -> Dictionary:
	var live := CampaignMap.ahead(run.map, run.position)
	live[run.position] = true
	return live


## True for a room the player can no longer reach: not visited, and not where they stand or ahead of it. The rooms left behind are among them.
func out_of_reach(id: int) -> bool:
	if id == DRAFT_ID or id in run.visited or id == run.position:
		return false
	return not CampaignMap.ahead(run.map, run.position).has(id)


## How greyed room `id` should be (0..1): 1 when out of reach or, while a room is hovered, off every route from
## the player to the boss through it; the road taken never greys.
func dim_target(id: int) -> float:
	if id == DRAFT_ID or id in run.visited:
		return 0.0
	if out_of_reach(id):
		return 1.0
	if focus_id != -2 and not _focus.has(id):
		return 1.0
	return 0.0


## How faded the thread from `a` to `b` is drawn (0..1): the road taken never; else as its most greyed end.
func thread_fade(a: int, b: int, taken: bool) -> float:
	if taken:
		return 0.0
	return maxf(float(_dim.get(a, 0.0)), float(_dim.get(b, 0.0)))


## Lights only the routes from the player to the boss through room `id`; -2 (or a room
## out of reach) lights every route again. The grey eases in over FOCUS_S.
func set_focus(id: int) -> void:
	if id != -2 and not live_rooms().has(id):
		id = -2
	focus_id = id
	_focus = CampaignMap.through(run.map, run.position, id) if id != -2 else {}
	_update_dims(true)


## Sets every room's (and the start's) grey target; at once unless `animate` (then _process eases them).
func _update_dims(animate: bool) -> void:
	_dim_to[DRAFT_ID] = 0.0
	for id in rooms:
		_dim_to[id] = dim_target(id)
	var at_once := not animate or UIStyle.reduce_motion or not is_inside_tree()
	for id in _dim_to:
		if at_once or not _dim.has(id):
			_dim[id] = _dim_to[id]
	_apply_dims()
	set_process(not at_once and _dims_moving())


func _dims_moving() -> bool:
	for id in _dim_to:
		if not is_equal_approx(float(_dim.get(id, 0.0)), float(_dim_to[id])):
			return true
	return false


func _apply_dims() -> void:
	for id in rooms:
		(rooms[id] as MapRoom).set_dim(float(_dim.get(id, 0.0)))
	if threads != null:
		threads.queue_redraw()


func _process(delta: float) -> void:
	var step := delta / maxf(UIStyle.dur(FOCUS_S), 0.001)
	for id in _dim_to:
		_dim[id] = move_toward(float(_dim.get(id, 0.0)), float(_dim_to[id]), step)
	_apply_dims()
	if not _dims_moving():
		set_process(false)


## True while the Draft node can be clicked: the run is in its opening draft (and the map is not only being viewed).
func draft_open() -> bool:
	return run.drafting() and not peek


## True while the map is viewed from the opening draft in progress: the Draft node returns to it.
func from_draft() -> bool:
	return peek and peek_back == "draft" and run.drafting()


## Back to the page the map is viewed from (the draft, the rewards), from its card on the map.
func _go_back() -> void:
	if dragged:
		return
	Sfx.play("zone_pick")
	peek_closed.emit()


## After a room: the room just done burns (then stays dark grey), the run forgets it was just done and is saved. A ? or
## rest room flips over to its done back instead.
func _after_room() -> void:
	var id := run.just_done
	if id == -1 or not rooms.has(id):
		return
	var node: MapRoom = rooms[id]
	run.just_done = -1
	run.save()
	if node.done_tex != null:
		@warning_ignore("missing_await")   # fire and forget: the room flips over its own time
		node.flip(MapRoom.FLIP_S)
	else:
		@warning_ignore("missing_await")   # fire and forget: the room burns over its own time
		node.burn(MapRoom.BURN_S)


func _on_room_hovered(id: int, on: bool) -> void:
	if not on:
		preview.visible = false
		if focus_id == id:
			set_focus(-2)
		return
	set_focus(id)
	(preview as EncounterPreview).show_room(run, id)
	_place_preview()
	preview.visible = true


func _on_draft_hovered(_id: int, on: bool) -> void:
	if not on:
		preview.visible = false
		if focus_id == DRAFT_ID:
			set_focus(-2)
		return
	set_focus(DRAFT_ID)
	(preview as EncounterPreview).show_draft(run)
	_place_preview()
	preview.visible = true


## The Draft node was clicked: while the run is in its draft, draft_chosen (Main opens the opening draft); seen from that
## draft, back to it.
func _on_draft_pressed() -> void:
	if from_draft():
		_go_back()
		return
	if walking or dragged or not draft_open():
		return
	walking = true
	refresh()
	Sfx.play("zone_pick")
	draft_chosen.emit()


func _on_room_pressed(id: int) -> void:
	if peek and id == open_room:
		_go_back()
		return
	if peek and peek_back == "rewards" and not dragged and id in run.reachable():
		show_toast(PEEK_TOAST, id)
		return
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


## A short message over the map (the game's toast look: ToastLabel's dark gold-lined label, its pointer), just
## above room `id`'s card (centred at the top when -1); it fades out after TOAST_S.
func show_toast(text: String, id: int = -1) -> Label:
	if toast == null or not is_instance_valid(toast):
		var tl := ToastLabel.new()
		tl.name = "MapToast"
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.add_theme_color_override("font_color", UIStyle.BAD)
		tl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		tl.add_theme_constant_override("outline_size", 4)
		var tsb := UIStyle.flat(Color(0.06, 0.05, 0.045, 0.94), Color(UIStyle.GOLD, 0.7), 1, 8)
		tsb.content_margin_left = 14
		tsb.content_margin_right = 14
		tsb.content_margin_top = 6
		tsb.content_margin_bottom = 6
		tl.add_theme_stylebox_override("normal", tsb)
		tl.add_theme_font_size_override("font_size", 17)
		tl.autowrap_mode = TextServer.AUTOWRAP_OFF
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(tl)
		toast = tl
	var t := toast as ToastLabel
	t.text = text
	t.visible = true
	t.size = Vector2.ZERO
	t.reset_size()
	var sz := t.get_combined_minimum_size()
	var at := Vector2((stage.size.x - sz.x) / 2.0, GiltTopBar.H + 24.0)
	t.pointer = 0
	if id != -1 and rooms.has(id):
		var node: MapRoom = rooms[id]
		var top := layer.position + node.position + Vector2(node.size.x / 2.0, MapRoom.PAD)
		at = Vector2(clampf(top.x - sz.x / 2.0, 12.0, stage.size.x - sz.x - 12.0), maxf(GiltTopBar.H + 8.0, top.y - sz.y - 14.0))
		t.pointer = 1
		t.pointer_x = top.x - at.x
	t.position = at
	t.queue_redraw()
	Sfx.play("deny")
	if not is_inside_tree():
		return t
	# The same warning again starts its time afresh.
	_toast_tw = UIStyle.retween(t, _toast_tw).set_parallel(true)
	t.modulate.a = 1.0 if UIStyle.reduce_motion else 0.0
	_toast_tw.tween_property(t, "modulate:a", 1.0, 0.0 if UIStyle.reduce_motion else UIStyle.dur(ToastLabel.FADE))
	_toast_tw.tween_callback(t.hide).set_delay(TOAST_S)
	return t


# ---------------------------------------------------------------- parts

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
			var t0 := taken.has("-1>%d" % id)
			_thread(map_screen.room_centre(-1), map_screen.room_centre(id), t0, map_screen.thread_fade(-1, id, t0))
		for r in run.map["rooms"]:
			for to in r["links"]:
				var t := taken.has("%d>%d" % [int(r["id"]), int(to)])
				_thread(map_screen.room_centre(int(r["id"])), map_screen.room_centre(int(to)), t,
					map_screen.thread_fade(int(r["id"]), int(to), t))

	## One thread; `fade` 0..1 greys it (left behind, out of reach or off the hovered routes: one look).
	func _thread(a: Vector2, b: Vector2, is_taken: bool, fade: float) -> void:
		var pts := curve(a, b)
		draw_polyline(_shift(pts, Vector2(3, 5)), Color(0, 0, 0, lerpf(0.3, 0.1, fade)), 3.0, true)
		var ink := CampaignMapScreen.THREAD_INK
		ink.a *= lerpf(1.0, 0.35, fade)
		if is_taken:
			draw_polyline(pts, CampaignMapScreen.THREAD_GLOW, 9.0, true)
			draw_polyline(pts, ink, 5.5, true)
			draw_polyline(pts, CampaignMapScreen.THREAD_TAKEN, 3.2, true)
		else:
			var col := CampaignMapScreen.THREAD_FUTURE
			col.a = lerpf(col.a, 0.25, fade)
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


## The player's marker: a gold map pin with the player's avatar in a circle in its head (the person icon when there is none).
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


## The preview of a hovered room: its kind, name and rewards as chips.
class EncounterPreview extends PanelContainer:
	## The panel's width and inner margin.
	const WIDTH := 300.0
	const PAD := 18.0
	var _kind: Label
	var _title: Label
	## The reward chips; they wrap onto a second line rather than widen the panel (a rest's three).
	var _chips: HFlowContainer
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
		_chips = HFlowContainer.new()
		_chips.name = "Chips"
		_chips.custom_minimum_size.x = WIDTH - PAD * 2.0
		_chips.add_theme_constant_override("h_separation", 8)
		_chips.add_theme_constant_override("v_separation", 8)
		v.add_child(_chips)

	func show_room(run: CampaignRun, id: int) -> void:
		var r := run.room(id)
		var kind := String(r["kind"])
		var col: Color = RoomBadge.KIND_COL[kind]
		(get_theme_stylebox("panel") as StyleBoxFlat).border_color = col
		_icon.texture = Gilt.icon(String(RoomBadge.KIND_ICON[kind]))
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
				# The rest site's choices, with the rewards page's icons.
				_chips.add_child(_chip("heart", "Heal"))
				_chips.add_child(_chip(RewardRules.icon_of("duplicate"), "Duplicate"))
				_chips.add_child(_chip(RewardRules.icon_of("upgrade"), "Upgrade"))
			"boss":
				_chips.add_child(_chip("trophy", "Victory"))
		reset_size()

	## The Draft node's preview: its kind, a name, and the cards the draft gives (its picks per
	## category and the basic unit's copies, CampaignRun.cfg "draft").
	func show_draft(run: CampaignRun) -> void:
		var col: Color = RoomBadge.KIND_COL[RoomBadge.DRAFT_KIND]
		(get_theme_stylebox("panel") as StyleBoxFlat).border_color = col
		_icon.texture = Gilt.icon(String(RoomBadge.KIND_ICON[RoomBadge.DRAFT_KIND]))
		_icon.custom_minimum_size = Vector2(CampaignMapScreen.PREVIEW_ICON, CampaignMapScreen.PREVIEW_ICON)
		_icon.modulate = col
		_kind.text = String(CampaignMapScreen.KIND_NAME[RoomBadge.DRAFT_KIND]).to_upper()
		_kind.add_theme_color_override("font_color", col)
		_title.text = "Muster Your Legion"
		for c in _chips.get_children():
			_chips.remove_child(c)
			c.queue_free()
		_chips.add_child(_chip("layers", "%d cards" % CampaignRun.draft_size(run.cfg)))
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
