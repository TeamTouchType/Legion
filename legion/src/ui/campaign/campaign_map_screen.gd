class_name CampaignMapScreen
extends Control
## The campaign map (owner, 8 Dec 2026; design campaign-map.png / .html "Gilt Map C · Campaign Table"): the run's
## rooms pinned to a parchment map on a candle-lit table, joined by thread, the player's marker on the room they
## stand on. Drawn on a stage with the window's shape, never smaller than the 1600 x 1000 design (owner, 18 Dec 2026, #17:
## it was a fixed 1600 x 1000 frame, letterboxed on a wide window): the bar spans it, the legend and the previews keep to
## its corners, and a wider window shows more of the map.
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
## card image of room you just completed should animate set on fire for a second or two and turn dark grey"); a ? or
## rest room flips over to its done back instead (owner, 10 Dec 2026, batch b #14). The rooms left behind and the rooms
## no longer in reach are greyed (batch b #27); hovering a room greys every room off the routes through it (#22).
##
## The start (owner, 10 Dec 2026: "When you start a campaign you should go to the map before the draft to let you see
## it, then there should be an option that's first where your player starts, the first tier of enemies/room should not
## be visitable until that first draft tier is clicked, clicking it takes you to the draft screen"): a new run opens on
## the map with the player's marker on the Draft node (the player's card back, at the start spot left of the first
## floor). While the run is in its draft (CampaignRun.state "draft") the Draft node is the only room that can be
## entered; clicking it emits draft_chosen. Once the deck is drafted it is ticked and dark grey, like a room done.
##
## The map art is the parchment with its torn edges cut out (map_parchment.webp, tools/gen_campaign_map_art.py) over a
## dark wooden table (wood_table.webp, tiled over the whole window; owner, 10 Dec 2026).

## A room the player can enter was chosen (after the marker reached it).
signal room_chosen(id: int)
## The Draft node was clicked while the run is in its draft: Main opens the opening draft.
signal draft_chosen
## The map's menu: back to the main menu (the run stays saved).
signal leave_requested
## The map's menu: give up the run.
signal abandon_requested
## The map's menu: Quit (owner, 9 Dec 2026, batch 4): the run is saved and the game quits, as the main menu's Quit.
signal quit_requested
## Peek mode (owner, 9 Dec 2026, batch 4: "a view map option on the rewards screen that hides the rewards and shows
## the map but doesn't let you click on it ... a button top right to re-open the rewards screen"): the map as it
## stands, rooms hoverable but never entered, the run's live HP and gold, no menu or Deck button, and a Rewards button
## that emits this. Owner, 10 Dec 2026: the map can be viewed from the opening draft too (the button reads Draft); the
## button sits left of the HP and gold, and the settings cog stays top right.
signal peek_closed

## The design's frame: the stage's least size (`stage.size` is the live one).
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
## Their backs once done (owner, 10 Dec 2026, batch b #14: "complete" and "rest-complete"): leaving one of these rooms
## flips its card over to this back (no burn), and a visited one shows it from then on.
const DONE_ART := {"unknown": "res://assets/art/campaign/question_complete.png",
	"rest": "res://assets/art/campaign/rest_complete.png"}
## The flip (owner, 10 Dec 2026, batch b #14): seconds for the whole turn, the lift and the swell at its middle, and
## how dark the card is when edge-on.
const FLIP_S := 0.55
const FLIP_LIFT := 10.0
const FLIP_SWELL := 0.1
const FLIP_SHADE := 0.55
## The draft's icon (owner, 10 Dec 2026, batch b #23: "a three-card icon for both instead of the hand or the stack"):
## the Draft node's badge, the peek's way back to the draft and the lobby's Draft option all show three cards.
const DRAFT_ICON := "cards-fan"
## The menu's icon on the bar (owner, 10 Dec 2026, batch b #38: a burger in place of the settings cog).
const MENU_ICON := "menu"
## The marks on a room's card, at its top right (CardFrame.mark): a check once it is done, the rewards' present while they
## are still being picked (owner, 18 Dec 2026, #11). Both wear the top bar icons' own colour (GiltIconButton.ringed, #13:
## "it should match our other icons in colour exactly").
const DONE_MARK := "check"
const REWARDS_ICON := "gift"
const MARK_COL := Gilt.PARCH
## A room greyed (owner, 10 Dec 2026, batch b #27 and #22): left behind, out of reach from where the player stands, or
## off every route through the hovered room; its card this opaque, its threads faded (MapThreads). The fade of a
## hover eases over FOCUS_S.
const GREY_A := 0.38
const FOCUS_S := 0.18
## The boss's hover (batch b #15): its ring of fire's reach out from the card's edge and the rect's extra margin.
const FIRE_REACH := 30.0
const FIRE_MARGIN := 8.0
## The map art (its torn edges transparent) and the wooden table behind it (owner, 10 Dec 2026).
const MAP_ART := "res://assets/art/campaign/map_parchment.webp"
const TABLE_ART := "res://assets/art/campaign/wood_table.webp"
## The table's shade (a touch darker than the texture, so the parchment and the HUD stand out).
const TABLE_TINT := Color(0.95, 0.93, 0.92)
## The map's shadow on the table: layers of the map art in black, each this far down-right and this opaque.
const MAP_SHADOW := [[Vector2(3, 6), 0.32], [Vector2(7, 14), 0.2], [Vector2(12, 22), 0.1]]
## The Draft node (owner, 10 Dec 2026): its key in `pos` (MapLayout's start spot) and the kind its node draws as.
const DRAFT_ID := -1
const DRAFT_KIND := "draft"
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
## A rest's hover outline (owner, 10 Dec 2026, batch b #15): orange, the campfire's.
const HOVER_REST := Color("ff9a3c")
const HOVER_LIFT := 4.0
## The pause before the room just done starts to burn (owner, 9 Dec 2026, batch 4).
const BURN_DELAY := 0.5
const HOVER_GROW := 0.07
const HOVER_S := 0.14
## The reachable rooms' blue glow (the game's "can act" glow, CardOverlays.ready_glow) is drawn this much bolder
## than at the cards' small map size, so it reads on the light parchment.
const REACH_GLOW_K := 1.8
## Where the hovered room's preview stands on the design's frame: its foot, and its right edge (the bar's icons' right
## edge). On a larger stage it keeps the same distance from the bottom right corner (_place_preview).
const PREVIEW_FOOT := 978.0
const PREVIEW_RIGHT := 1552.0
## The legend's distance from the window's left and bottom edges (owner, 18 Dec 2026, #16: "lower, tighter to the bottom
## left of the screen").
const LEGEND_EDGE := 16.0
const LEGEND_SIZE := Vector2(190, 230)
## The width of the map's menu (the cog's dropdown).
const MENU_W := 270.0
## The toast of a room clicked while the rewards are open (owner, 10 Dec 2026), and how long it shows.
const PEEK_TOAST := "Finish picking your rewards first!"
const TOAST_S := 2.4
## Colours of the design. The threads ahead: a slightly brighter red (owner, 9 Dec 2026, second round).
const THREAD_FUTURE := Color("b8342cea")
const THREAD_TAKEN := Color("e6c886")
const THREAD_GLOW := Color("f0c06a88")
## The dark edge under every thread, so it reads on the light parchment.
const THREAD_INK := Color(0.12, 0.06, 0.03, 0.55)
const CARD_LINE := Color("d4af6acc")
const ELITE_LINE := Color("e0605a")
const UNKNOWN_LINE := Color("b98af0")
const BOSS_LINE := Color("e0605a")
## The badge icon of each kind of room (Lucide).
const KIND_ICON := {"combat": "swords", "elite": "skull", "unknown": "circle-help", "rest": "flame-kindling",
	"boss": "skull-crossbones", "draft": DRAFT_ICON}
## The boss's mark is bigger than the other kinds' (owner, 9 Dec 2026: "For the boss use a bigger skull and crossbones
## icon"; the crown also means Power and floor progress): its room badge, the icon's share of a badge (the others
## KIND_ICON_K), the legend's glyph inside the usual circle, the hovered preview's icon and the floor track's end mark.
const BOSS_BADGE := 48.0
const KIND_ICON_K := 0.5
## The draft's three-card fan is wide and short (it fills half its height), so it reads smaller than the other glyphs at
## the same size (owner, 11 Dec 2026: "the draft icon in the campaign menu is a bit small it should be bigger"): its badge
## glyph and its top bar button are drawn larger.
const DRAFT_ICON_K := 0.66
const DRAFT_BUTTON_PX := 27.0
const BOSS_ICON_K := 0.68
const BOSS_LEGEND_ICON_K := 0.74
const PREVIEW_ICON := 14.0
const BOSS_PREVIEW_ICON := 20.0
const TRACK_BOSS_ICON := 20.0
## The glyph's share of a room badge for room kind `kind` (the boss and the draft are drawn larger).
static func kind_icon_k(kind: String) -> float:
	match kind:
		"boss":
			return BOSS_ICON_K
		DRAFT_KIND:
			return DRAFT_ICON_K
	return KIND_ICON_K


const KIND_NAME := {"combat": "Combat", "elite": "Elite", "unknown": "Unknown", "rest": "Rest", "boss": "Boss", "draft": "Draft"}
const KIND_COL := {"combat": Color("e6c886"), "elite": Color("e0605a"), "unknown": Color("c9a6f5"), "rest": Color("f0a85a"), "boss": Color("e0605a"),
	"draft": Color("e6c886")}
## The ? mark of a ? room once entered: greyed and dimmed with its charred card.
const CHARRED_MARK := Color(0.5, 0.48, 0.47, 0.55)
## Seconds: the marker's walk, the burn, a passed room's fade.
const WALK_S := 0.7
const BURN_S := 1.6
## The burn's parts (shares of its `secs`): the char sets in at CHAR_AT for CHAR_DUR; then the embers stop and die out
## over EMBER_LIFE seconds (their lifetime). With BURN_S the whole animation runs 1.6 x 1.15 + 0.9 = 2.74 s (burn_length).
const CHAR_AT := 0.55
const CHAR_DUR := 0.6
const EMBER_LIFE := 0.9
## The crackle under the burn's whoosh (owner, 14 Dec 2026, #29: "a crackling fire sound effect that takes longer to
## resolve closer to the length of the whole animation, quick rise and slightly slower fade"): it rises over
## CRACKLE_RISE, burns at CRACKLE_DB and fades over CRACKLE_FADE to end with the last embers (crackle_envelope).
const CRACKLE := "room_burn_crackle"
const CRACKLE_RISE := 0.12
const CRACKLE_FADE := 0.9
const CRACKLE_DB := -4.0

## The run shown.
var run: CampaignRun
## Peek mode (see peek_closed) and the live HP and gold it shows (-1: the run's own).
var peek := false
## What the peek's way back returns to: "rewards" (a room's rewards) or "draft" (the opening draft).
var peek_back := "rewards"
var peek_hp := -1
var peek_gold := -1
## Peek mode: the room whose rewards are still being picked (-1: none). Its card is not burnt yet and shows the present;
## clicking it goes back to the rewards (owner, 18 Dec 2026, #11 / #12).
var open_room := -1
## The scaled stage holding the design's frame.
var stage: Control
## Room id -> its node on the map; the marker; the preview panel.
var rooms: Dictionary = {}
## The Draft node at the start spot (not in `rooms`: it is not a room of the map).
var draft_node: MapRoom
## The HUD's settings cog (the map's menu; in peek it opens Settings at once).
var menu_cog: MenuCog
## The rules reference opened from the bar's book (owner, 14 Dec 2026, #27).
var appendix: GameAppendix
## The top bar (the series pages' band: title, floor track, HP, gold, deck, cog).
var top_bar: GiltTopBar
## The map's toast (a room clicked while the rewards are open), made on first use.
var toast: Label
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
var _burn_shader: Shader
var _fire_shader: Shader
## The greying of each room (id -> 0..1, -1: the start) as drawn, and where it is easing to (#22 / #27).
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
	_burn_shader = load("res://src/ui/campaign/burn.gdshader")
	_fire_shader = load("res://src/ui/campaign/canvas_campaign_fire_ring.gdshader")
	add_child(_backdrop())
	stage = Control.new()
	stage.name = "Stage"
	stage.size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	add_child(stage)
	_size_stage()
	_build()
	resized.connect(_fit)
	_fit()
	if not peek:
		_after_room.call_deferred()


## The wooden table filling the whole screen behind the map art and its transparent torn edges (owner, 10 Dec 2026:
## "behind it should be a wooden texture"): TABLE_ART tiled, fixed while the map slides over it.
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
	var k := minf(size.x / STAGE.x, size.y / STAGE.y) if size.x > 0.0 and size.y > 0.0 else 1.0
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
	# Owner, 9 Dec 2026 (second round): the parchment map, a little smaller than the screen and centred on its height;
	# every room sits on it (MapLayout.art_rect). Owner, 10 Dec 2026: its torn, curled edges are transparent, showing
	# the wooden table.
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
	# Drawn after every room, a hovered one too (owner, 9 Dec 2026, batch 4: a hovered card must not cover the marker).
	# A hovered room rises over its neighbours by tree order inside PinnedNodes (MapRoom.set_hover), never by z_index,
	# which would also lift it over the marker and the HUD.
	layer.add_child(marker)
	marker.position = marker_spot(run.position)
	_grade = _candle_grade()
	stage.add_child(_grade)
	_hud()
	refresh()
	focus_on(marker.position.x + MapMarker.TIP.x, false)


## The design's "Candle Grade", lightened (owner, 9 Dec 2026: "too aggressive ... the whole page looks dark"): the
## middle is left as it is; only the edges darken a little, most in the corners.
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


## The boss card's centre on the map.
func boss_at() -> Vector2:
	return pos[int(run.map["boss"])]


## Where room `id`'s card centre sits on the map (the boss: its card's centre; -1: the start spot).
func room_centre(id: int) -> Vector2:
	return pos[id]


## Where the marker stands for room `id` (-1: the start, the Draft node left of the first floor): its tip in the top
## of the card.
func marker_spot(id: int) -> Vector2:
	var c: Vector2 = pos[id]
	var rk := DRAFT_KIND if id == DRAFT_ID else String(run.room(id)["kind"])
	var h := card_size(rk).y
	return c - Vector2(0, h / 2.0 - MARKER_IN) - MapMarker.TIP


## The card size of a room of `kind` (a rest is a card too since batch 4: its card back).
static func card_size(kind: String) -> Vector2:
	match kind:
		"boss": return BOSS_CARD
		"elite": return ELITE_CARD
	return CARD


## The hover outline's colour for a room of `kind` (HOVER_LINE for combats; the boss's is its ring of fire).
static func hover_line(kind: String) -> Color:
	match kind:
		"elite", "boss": return HOVER_DANGER
		"unknown": return HOVER_UNKNOWN
		"rest": return HOVER_REST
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


## The Draft node (owner, 10 Dec 2026): the player's card back pinned at the start spot, with the draft's badge.
func _draft_node() -> MapRoom:
	var node := MapRoom.new(DRAFT_ID, DRAFT_KIND, CARD + Vector2(PAD, PAD) * 2.0)
	node.name = "DraftRoom"
	_pin_card(node, {"kind": DRAFT_KIND, "rot": -3.0}, CARD)
	node.home = room_centre(DRAFT_ID) - node.size / 2.0
	node.position = node.home
	node.pivot_offset = node.size / 2.0
	node.pressed.connect(func(_id: int): _on_draft_pressed())
	node.hovered.connect(_on_draft_hovered)
	return node


## The room's pinned card, `sz` on the map (owner, 9 Dec 2026, second round): one tilted node "Card" holding the
## real card face (the CardWidget the game draws everywhere, its "big" layout scaled down to `sz`; the ? room: the
## card back art with its "?"), the pin and tick (CardFrame) and the room's badge on the card's bottom edge, so all
## of it tilts together. The card face takes the burn material (the room just done burns, then stays charred).
func _pin_card(node: MapRoom, r: Dictionary, sz: Vector2) -> void:
	var kind := String(r["kind"])
	if kind == "boss":
		node.add_child(_fire_ring(sz))
		node.fire = node.get_child(node.get_child_count() - 1) as ColorRect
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
	if kind == DRAFT_KIND:
		# The Draft node: the player's own card back (Options > Customisation), the deck still to be drafted.
		var back := TextureRect.new()
		back.name = "Art"
		back.texture = CardBack.texture()
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		back.size = sz
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mat.set_shader_parameter("size", sz)
		back.material = mat
		tilt.add_child(back)
		node.card = back
	elif kind in BACK_ART:
		# The ? and rest rooms (owner, 9 Dec 2026, batch 4): their own card backs, the "?" and the campfire drawn in.
		var art := TextureRect.new()
		art.name = "Art"
		node.back_tex = load(String(BACK_ART[kind]))
		node.done_tex = load(String(DONE_ART[kind]))
		art.texture = node.back_tex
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
	# The card face has its own border: only the Draft node's bare card back keeps the drawn outline.
	frame.outline = kind == DRAFT_KIND
	tilt.add_child(frame)
	node.frame = frame
	var bpx := BOSS_BADGE if kind == "boss" else BADGE
	var b := Badge.new(String(KIND_ICON[kind]), KIND_COL[kind], bpx, kind_icon_k(kind))
	b.name = "NodeBadge"
	b.position = Vector2(sz.x / 2.0 - bpx / 2.0, sz.y - bpx / 2.0)
	tilt.add_child(b)


## The boss's ring of fire (owner, 10 Dec 2026, batch b #15), behind its card: a ColorRect the card grown by FIRE_REACH
## and FIRE_MARGIN, drawing canvas_campaign_fire_ring.gdshader; hidden until the boss is hovered (MapRoom._set_hover_k).
func _fire_ring(sz: Vector2) -> ColorRect:
	var m := FIRE_REACH + FIRE_MARGIN
	var ring := ColorRect.new()
	ring.name = "FireRing"
	ring.color = Color.WHITE
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.position = Vector2(PAD, PAD) - Vector2(m, m)
	ring.size = sz + Vector2(m, m) * 2.0
	var mat := ShaderMaterial.new()
	mat.shader = _fire_shader
	mat.set_shader_parameter("rect_size", ring.size)
	mat.set_shader_parameter("card_size", sz)
	mat.set_shader_parameter("corner", GiltCardFace.radius_for(sz.x))
	mat.set_shader_parameter("reach", FIRE_REACH)
	mat.set_shader_parameter("intensity", 0.0)
	ring.material = mat
	ring.visible = false
	return ring


# ---------------------------------------------------------------- the HUD

func _hud() -> void:
	# Owner, 10 Dec 2026: "the top bar should look more like the rewards screen top bar, then put the health and coins
	# and title and progress and menu button/rewards button in that top bar": the series pages' band (GiltTopBar, as
	# SeriesPage's), the road's title in its middle between diamonds, the floor track at its left, and at its right the
	# way back (peek), HP, gold, the deck and the cog, SeriesPage.TOOL_GAP apart.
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
	bar.left_box.add_child(FloorTrack.make(run.floors(), run.floor_no()))
	var right := bar.right_box
	right.name = "RunStats"
	right.add_child(BarStat.new("heart", str(peek_hp if peek and peek_hp >= 0 else run.hp), "HP", Color("e0605a"), "Health"))
	right.add_child(BarStat.new("coins", GemBank.text(peek_gold if peek and peek_gold >= 0 else run.gold), "Gold", Gilt.GOLD_L,
		"Gold"))
	if peek:
		# Peek: the way back (an icon, owner 10 Dec 2026), between the gold and the deck (owner, 10 Dec 2026, batch b
		# #11: "third one in from the left, like the map icon is on the draft/reward screen", where the map sits just
		# before the deck). The draft's is the three cards (batch b #23).
		var draft := peek_back == "draft"
		var back := GiltIconButton.new(DRAFT_ICON if draft else REWARDS_ICON, DRAFT_BUTTON_PX if draft else SeriesPage.COG_PX)
		back.name = "RewardsButton"
		back.tooltip_text = "Draft" if draft else "Rewards"
		# #24 (owner, 11 Dec 2026): the top bar's icons sit in the round container. No colour of its own: the ring's, as
		# its neighbours (owner, 18 Dec 2026, #5 / #13: it was GOLD_L, "too yellow").
		back.ringed = true
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		back.pressed.connect(func(): peek_closed.emit())
		right.add_child(back)
	# The deck (owner, 10 Dec 2026: "move the view deck button to always be up there like appendix"): shown in peek too
	# (the room's live deck). Before the opening draft it opens an empty deck (owner, 10 Dec 2026, batch b #26: "show
	# the deck icon even when empty before drafting, bringing up an empty modal").
	var deck_btn := GiltIconButton.new("layers", SeriesPage.COG_PX)
	deck_btn.ringed = true
	deck_btn.name = "DeckButton"
	deck_btn.tooltip_text = "Deck"
	deck_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deck_btn.pressed.connect(show_deck)
	right.add_child(deck_btn)
	# The appendix (owner, 14 Dec 2026, #27: "available on the campaign map as well, same place as on the rewards/draft
	# screen"): the rewards and draft bars' book (GameAppendix.PageTool), between the deck and the menu as there, opening
	# the same rules reference over the map.
	appendix = GameAppendix.new(null, self)
	appendix.build_plate()
	var book := GameAppendix.PageTool.new(null, appendix)
	book.ringed = true
	book.name = "AppendixButton"
	right.add_child(book)
	# The map's menu (owner, 9 Dec 2026), its icon a burger (owner, 10 Dec 2026, batch b #38); in peek (owner, 10 Dec
	# 2026: "we should still have the settings button top right") it opens Settings, as the post-game screen's cog.
	var cog := MenuCog.new()
	cog.name = "MenuButton"
	cog.icon_name = MENU_ICON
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
	# Owner, 9 Dec 2026, batch 4: Elite sits just before Boss.
	for k in ["combat", "unknown", "rest", "elite", "boss"]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.add_child(Badge.new(KIND_ICON[k], KIND_COL[k], 26.0, BOSS_LEGEND_ICON_K if k == "boss" else kind_icon_k(k)))
		var l := Gilt.body(String(KIND_NAME[k]), 15, Gilt.PARCH)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		v.add_child(h)
	return p


## The map's menu (the cog's dropdown): the run's seed (a line, not a choice), Settings (owner, 10 Dec 2026: "We should
## show the settings in the campaign menu"; the cog's Settings section, as on every menu screen), Main menu, Quit and
## Abandon campaign. A second press of the cog closes it. The rows wear the in-game menu's consequence colours: Main menu and Quit keep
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


## The map menu's rows for a run of seed code `code` (GiltDropdown items): the seed (a line), Settings, Main menu, Quit
## to desktop (owner, 10 Dec 2026, batch b #32) and Abandon campaign (red); the icons of the cog's Settings and the in-game menu's Return to menu, Quit to desktop
## and Abandon campaign.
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


## The View deck modal's size on the 1600 x 1000 stage (owner, 9 Dec 2026, batch 4: "bigger, take up more of the
## screen"; was 980 x 720).
const DECK_MODAL := Vector2(1400, 880)


## The empty deck modal's size (before the opening draft; owner, 10 Dec 2026, batch b #26).
const EMPTY_DECK_MODAL := Vector2(560, 380)
## Its main button (owner, 14 Dec 2026, #6), at least this wide.
const DRAFT_CARDS := "Draft cards"
const DRAFT_CARDS_W := 260.0


## The run's deck in a modal (each copy, with its upgrades): the shared deck layout (DeckView, as the series' View
## deck; design review M13, owner 9 Dec 2026, batch 4). Before the opening draft (owner, 10 Dec 2026, batch b #26) a
## smaller modal with the empty state (the draft's three cards in the gold ring) and, while the Draft node can be
## entered, a Draft button that goes to the draft.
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
	var es := CollectionUi.empty_state(DRAFT_ICON, "No cards yet")
	es.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.body.add_child(es)
	return m


func _empty_deck() -> GiltModal:
	var m := empty_deck_modal()
	var es := m.body.get_node("EmptyState")
	# Owner, 14 Dec 2026 (#6): "no cards yet modal at start of campaign should have a button for 'draft cards'": the
	# modal's main action, the gold line button, goes to the draft as the map's Draft node does (from a peek out of the
	# draft, back to it, as the bar's three cards do). The round close button and the scrim still just close it.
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
		EnterKey.flag(b)   # Enter presses it (owner, 14 Dec 2026, #21)
	m.open(self)
	return m


# ---------------------------------------------------------------- panning

## Seconds of a burn of `secs` from its first flame to its last ember: the flames, the char (from CHAR_AT for
## CHAR_DUR of `secs`) and the embers' last life after they stop.
static func burn_length(secs: float = BURN_S) -> float:
	return maxf(secs, secs * (CHAR_AT + CHAR_DUR)) + EMBER_LIFE


## The crackle's shape for a clip of `clip_s` seconds under a burn of `secs`: [full at, fade from, silent at] (seconds
## from the burn's start). It ends with the burn (burn_length), or with the clip when that is shorter; it fades over
## CRACKLE_FADE (less for a very short clip), never before it has risen.
static func crackle_envelope(clip_s: float, secs: float = BURN_S) -> Array:
	var end := burn_length(secs)
	if clip_s > 0.0:
		end = minf(end, clip_s)
	var rise := minf(CRACKLE_RISE, end * 0.25)
	var fade_from := maxf(rise, end - CRACKLE_FADE)
	return [rise, fade_from, end]


## Plays the burn's crackle shaped to a burn of `secs` (crackle_envelope): a quick rise from silence, then a slower fade
## that ends with the animation (or the clip). The voice's own tween carries it, so it ends cleanly even if the map goes
## first. Returns the voice (null when muted, silent or no voice is free).
static func play_crackle(secs: float = BURN_S) -> AudioStreamPlayer:
	var v := Sfx.play_voice(CRACKLE, CRACKLE_DB)
	if v == null:
		return null
	var stream := v.stream
	var env := crackle_envelope(stream.get_length() if stream != null else 0.0, secs)
	var gain := func(k: float):
		if is_instance_valid(v) and v.stream == stream:
			v.volume_db = CRACKLE_DB + linear_to_db(maxf(k, 0.0001))
	gain.call(0.0)
	var tw := v.create_tween()
	tw.tween_method(gain, 0.0, 1.0, float(env[0])).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(float(env[1]) - float(env[0]))
	tw.tween_method(gain, 1.0, 0.0, float(env[2]) - float(env[1])).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if is_instance_valid(v) and v.stream == stream:
			v.stop())
	# The clip over by itself (shorter than the shape): the voice goes back to the pool untouched by the rest.
	v.finished.connect(tw.kill, CONNECT_ONE_SHOT)
	return v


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
## out of reach (greyed the same, owner 10 Dec 2026 batch b #27), reachable (glowing, clickable).
func refresh() -> void:
	var can := run.reachable()
	for id in rooms:
		var node: MapRoom = rooms[id]
		node.reachable = id in can and not walking
		node.peeked = peek
		# The room just done shows the present until its burn turns it into the check (#12); a ? room had nothing to pick.
		node.unpicked = id == open_room or (id == run.just_done and String(run.room(id)["kind"]) != "unknown")
		node.leads_back = peek and id == open_room
		node.visited = id in run.visited and id != run.just_done and id != open_room
		node.passed = run.is_passed(id)
		node.off_route = out_of_reach(id)
		node.apply()
	if draft_node != null:
		# The Draft node: the only room that can be entered while the run is in its draft, then done (ticked, grey).
		# Seen from the draft it leads back to it (#3).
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


## True for a room the player can no longer reach (owner, 10 Dec 2026, batch b #27: "invalid paths slightly greyed like
## paths behind you"): not visited, and not where they stand or ahead of it. The rooms left behind are among them.
func out_of_reach(id: int) -> bool:
	if id == DRAFT_ID or id in run.visited or id == run.position:
		return false
	return not CampaignMap.ahead(run.map, run.position).has(id)


## How greyed room `id` should be (0..1): 1 when out of reach (#27) or, while a room is hovered, off every route from
## the player to the boss through it (#22: the same grey); the road taken never greys.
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


## Lights only the routes from the player to the boss through room `id` (owner, 10 Dec 2026, batch b #22); -2 (or a room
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


## True while the map is viewed from the opening draft in progress: the Draft node returns to it (owner, 18 Dec 2026, #3).
func from_draft() -> bool:
	return peek and peek_back == "draft" and run.drafting()


## Back to the page the map is viewed from (the draft, the rewards), from its card on the map.
func _go_back() -> void:
	if dragged:
		return
	Sfx.play("zone_pick")
	peek_closed.emit()


## After a room: the room just done burns (then stays dark grey), the run forgets it was just done and is saved. A ? or
## rest room flips over to its done back instead (owner, 10 Dec 2026, batch b #14).
func _after_room() -> void:
	var id := run.just_done
	if id == -1 or not rooms.has(id):
		return
	var node: MapRoom = rooms[id]
	run.just_done = -1
	run.save()
	if node.done_tex != null:
		node.flip(FLIP_S)
	else:
		node.burn(BURN_S)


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
		# Owner, 10 Dec 2026: the next room waits for the rewards.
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


## A short message over the map (the game's toast look: GamePromptBanner's dark gold-lined label, its pointer), just
## above room `id`'s card (centred at the top when -1); it fades out after TOAST_S.
func show_toast(text: String, id: int = -1) -> Label:
	if toast == null or not is_instance_valid(toast):
		var tl := GamePromptBanner.ToastLabel.new()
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
	var t := toast as GamePromptBanner.ToastLabel
	t.text = text
	t.visible = true
	t.size = Vector2.ZERO
	t.reset_size()
	var sz := t.get_combined_minimum_size()
	var at := Vector2((stage.size.x - sz.x) / 2.0, GiltTopBar.H + 24.0)
	t.pointer = 0
	if id != -1 and rooms.has(id):
		var node: MapRoom = rooms[id]
		var top := layer.position + node.position + Vector2(node.size.x / 2.0, PAD)
		at = Vector2(clampf(top.x - sz.x / 2.0, 12.0, stage.size.x - sz.x - 12.0), maxf(GiltTopBar.H + 8.0, top.y - sz.y - 14.0))
		t.pointer = 1
		t.pointer_x = top.x - at.x
	t.position = at
	t.queue_redraw()
	if not UIStyle.reduce_motion:
		t.modulate.a = 0.0
		t.create_tween().tween_property(t, "modulate:a", 1.0, UIStyle.dur(GamePromptBanner.TOAST_FADE))
	else:
		t.modulate.a = 1.0
	Sfx.play("deny")
	if is_inside_tree():
		get_tree().create_timer(TOAST_S).timeout.connect(func():
			if is_instance_valid(t) and t.text == text:
				t.visible = false)
	return t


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
	## Its rewards are still to be picked (or it has not burnt yet): the present in place of the check (#11).
	var unpicked := false
	## A click on it returns to the page the map is viewed from (CampaignMapScreen._go_back).
	var leads_back := false
	## True when the player can no longer reach the room (CampaignMapScreen.out_of_reach; batch b #27).
	var off_route := false
	## A ? or rest room's card back, and the back it shows once done (batch b #14); null for the other rooms.
	var back_tex: Texture2D
	var done_tex: Texture2D
	## The boss's ring of fire (batch b #15), null for the other rooms.
	var fire: ColorRect
	## 0..1: how greyed the room is drawn (CampaignMapScreen's dims: out of reach, or off the hovered routes).
	var dim := 0.0
	## True while the card turns over (the flip of batch b #14).
	var flipping := false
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
		if fire != null:
			fire.visible = k > 0.0
			var fm := fire.material as ShaderMaterial
			fm.set_shader_parameter("intensity", k)
			fm.set_shader_parameter("animate", 0.0 if UIStyle.reduce_motion else 1.0)
		queue_redraw()

	## Greys the room by `k` (0..1): its card fades to CampaignMapScreen.GREY_A.
	func set_dim(k: float) -> void:
		dim = k
		modulate = Color(1, 1, 1, lerpf(1.0, CampaignMapScreen.GREY_A, k))

	func apply() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if leads_back or (reachable and not peeked) \
			else Control.CURSOR_ARROW
		var mat := (card as CanvasItem).material as ShaderMaterial if card != null else null
		if mat != null:
			# A ? or rest room once done shows its done back in full colour (batch b #14); the others char.
			mat.set_shader_parameter("char_amt", 1.0 if visited and done_tex == null else 0.0)
		if done_tex != null and card is TextureRect and not flipping:
			(card as TextureRect).texture = done_tex if visited else back_tex
		var glyph := _glyph()
		if glyph != null:
			glyph.modulate = CampaignMapScreen.CHARRED_MARK if visited else Color.WHITE
		if frame != null:
			frame.mark = CampaignMapScreen.DONE_MARK if visited else CampaignMapScreen.REWARDS_ICON if unpicked else ""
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
		Sfx.play("room_burn")   # owner, 11 Dec 2026: a whooshing, crackling burn (was the destroy cue)
		CampaignMapScreen.play_crackle(secs)   # owner, 14 Dec 2026 (#29): its crackle under it, as long as the burn
		if mat == null or UIStyle.reduce_motion or not is_inside_tree():
			visited = true
			apply()
			return
		var embers := CPUParticles2D.new()
		embers.name = "Embers"
		var csz := CampaignMapScreen.card_size(kind)
		embers.position = Vector2(size.x / 2.0, CampaignMapScreen.PAD + csz.y * 0.8)
		embers.amount = 30
		embers.lifetime = CampaignMapScreen.EMBER_LIFE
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
		var char_s := secs * CampaignMapScreen.CHAR_DUR
		var char_at := secs * CampaignMapScreen.CHAR_AT
		tw.parallel().tween_method(func(v): mat.set_shader_parameter("char_amt", v), 0.0, 1.0, char_s).set_delay(char_at)
		var glyph := _glyph()
		if glyph != null:   # the ? room's mark greys with its card
			tw.parallel().tween_property(glyph, "modulate", CampaignMapScreen.CHARRED_MARK, char_s).set_delay(char_at)
		tw.tween_callback(func():
			embers.emitting = false
			mat.set_shader_parameter("burn", 0.0)
			visited = true
			apply())
		tw.tween_interval(1.0)
		tw.tween_callback(embers.queue_free)

	## A ? or rest room just done turns over to its done back (owner, 10 Dec 2026, batch b #14: "flip the current card
	## to its complete version instead of burning it"), BURN_DELAY after the map shows: the card lifts and swells a
	## little as it turns edge-on (shaded), the back swaps at the middle, and it settles. The card_flip sound. At once
	## under reduced motion.
	func flip(secs: float) -> void:
		if not UIStyle.reduce_motion and is_inside_tree():
			await get_tree().create_timer(CampaignMapScreen.BURN_DELAY).timeout
			if not is_inside_tree():
				return
		Sfx.play("card_flip")
		if UIStyle.reduce_motion or tilt == null or not is_inside_tree():
			visited = true
			apply()
			return
		flipping = true
		set_process(true)   # the shadow follows the turning card (_draw)
		var half := secs / 2.0
		var lift := Vector2(0, -CampaignMapScreen.FLIP_LIFT)
		var rest_pos := tilt.position
		var swell := 1.0 + CampaignMapScreen.FLIP_SWELL
		var shade := Color(CampaignMapScreen.FLIP_SHADE, CampaignMapScreen.FLIP_SHADE, CampaignMapScreen.FLIP_SHADE)
		var tw := create_tween()
		tw.tween_property(tilt, "scale", Vector2(0.0, swell), half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(tilt, "position", rest_pos + lift, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(tilt, "modulate", shade, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			flipping = false
			visited = true
			apply()
			set_process(true))
		tw.tween_property(tilt, "scale", Vector2.ONE, half).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(tilt, "position", rest_pos, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(tilt, "modulate", Color.WHITE, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(apply)

	## The game's "can act" glow (UIStyle.READY, breathing with CardOverlays.ready_pulse) round a card `sz` (corner
	## `rad`) centred at `at`, tilted `rot`: drawn REACH_GLOW_K bolder. Leaves the draw transform as it found it.
	func _reach_glow(at: Vector2, rot: float, sz: Vector2, rad: float) -> void:
		var k := CampaignMapScreen.REACH_GLOW_K
		draw_set_transform(at, rot, Vector2(k, k))
		CardOverlays.ready_glow(self, Rect2(-sz / (2.0 * k), sz / k), rad / k, 1.0, CardOverlays.ready_pulse())
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _gui_input(e: InputEvent) -> void:
		# On release, so a press that turns into a drag of the map enters no room (the screen knows it dragged).
		if (reachable or leads_back) and e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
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
		var rad := GiltCardFace.radius_for(sz.x) if not (kind in c.BACK_ART or kind == c.DRAFT_KIND) else 4.0
		# The card's shadow on the map (as narrow as the card while it turns over, batch b #14).
		var fs := tilt.scale if tilt != null else Vector2.ONE
		if fs.x > 0.02:
			GiltDraw.box(self, Rect2(-sz * fs / 2.0 + Vector2(3, 8), sz * fs), Color(0, 0, 0, 0.6), Color.TRANSPARENT, rad)
		# Elites, the boss and ? rooms wear their own colour under the pointer (batch 4), in place of the blue glow of a
		# room that can be entered; a combat that can be entered keeps its blue glow alone (the lift and grow are the
		# cue), so the two never stack into a double border.
		# Owner, 10 Dec 2026, batch b #15: a rest's is orange; the boss's is its ring of fire (FireRing), not a line.
		var coloured := kind in ["elite", "boss", "unknown", "rest"]
		var line_k := _hover_k if (not reachable or coloured) else 0.0
		if kind == "boss" and fire != null:
			line_k = 0.0
		if reachable and not (coloured and _hover_k >= 0.5):
			_reach_glow(Vector2(c.PAD, c.PAD) + sz / 2.0, rot, sz, rad)
			draw_set_transform(Vector2(c.PAD, c.PAD) + sz / 2.0, rot, Vector2.ONE)
		if line_k > 0.0:
			GiltDraw.box(self, local.grow(8.0), Color.TRANSPARENT, Color(0.1, 0.06, 0.03, 0.7 * line_k), 10.0, 2.0)
			GiltDraw.box(self, local.grow(5.5), Color.TRANSPARENT, Color(c.hover_line(kind), line_k), 8.0, 3.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## A pinned card's frame over its art (design "Pinned Card"): the gold outline (red for an elite, violet for a ?
## room), the fine inner trim, the brass pin at the top and its mark: the check once done (design "Visited Mark"), the
## present while its rewards are still being picked.
class CardFrame extends Control:
	var kind := ""
	var outline := true
	## The icon of the round mark at the card's top right ("" none): DONE_MARK or REWARDS_ICON.
	var mark := ""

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
		if mark != "":
			# On the card's top-right corner, clear of the pin and of the player's marker above it (design review 1, m18).
			var c := Vector2(size.x + 6.0, 2.0)
			draw_circle(c, 13.0, Color("2a1f12"), true, -1.0, true)
			draw_arc(c, 12.5, 0.0, TAU, 32, Color("c9a15e"), 1.0, true)
			var ic := Gilt.icon(mark)
			if ic != null:
				draw_texture_rect(ic, Rect2(c - Vector2(8, 8), Vector2(16, 16)), false, CampaignMapScreen.MARK_COL)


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
			var t0 := taken.has("-1>%d" % id)
			_thread(map_screen.room_centre(-1), map_screen.room_centre(id), t0, map_screen.thread_fade(-1, id, t0))
		for r in run.map["rooms"]:
			for to in r["links"]:
				var t := taken.has("%d>%d" % [int(r["id"]), int(to)])
				_thread(map_screen.room_centre(int(r["id"])), map_screen.room_centre(int(to)), t,
					map_screen.thread_fade(int(r["id"]), int(to), t))

	## One thread; `fade` 0..1 greys it (owner, 10 Dec 2026, batch b #27 / #22: the threads left behind, out of reach
	## and off the hovered routes all share this one look).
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


## A figure of the top bar (owner, 10 Dec 2026: in the band, as the menu bars' gem count, GiltTopBar.GemCount): the
## icon and the number, no pill. The units ("HP", "Gold") are not shown: the heart and the coin say it (UI text rule);
## `unit` names it (StatHP, StatGold); `tip` is its tooltip (owner, 10 Dec 2026, batch b #17: every top-bar icon has one).
class BarStat extends HBoxContainer:
	func _init(icon: String, value: String, unit: String, col: Color, tip: String = "") -> void:
		name = "Stat" + unit
		add_theme_constant_override("separation", 8)
		tooltip_text = tip
		# Under the pointer for its tooltip; the clicks go on through.
		mouse_filter = Control.MOUSE_FILTER_PASS if tip != "" else Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ic := Gilt.icon_rect(icon, 18.0, col)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(ic)
		var v := Gilt.heading(value, GiltTopBar.GEM_TEXT_PX, Gilt.IVORY, 2.0, false)
		v.name = "Value"
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(v)


## The floor track at the top bar's left (design "Floor Track"): a diamond per floor, the current one larger, the floors
## passed gold, the rest dim; the boss's skull and crossbones at the end.
class FloorTrack extends Control:
	var floors := 12
	var at := 0

	## The track for `n` floors standing on floor `current` (0: before the first), sized to hold its pill, with its
	## tooltip (owner, 10 Dec 2026, batch b #17); the map's bar and the campaign's draft and rewards bars (batch b #24).
	static func make(n: int, current: int) -> FloorTrack:
		var t := FloorTrack.new(n, current)
		t.name = "FloorTrack"
		t.custom_minimum_size = min_size(n)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.tooltip_text = tip(n, current)
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		return t

	## The track's tooltip: "Floor 3 of 12"; before the first floor, the floors to come ("12 floors").
	static func tip(n: int, current: int) -> String:
		return "Floor %d of %d" % [current, n] if current > 0 else "%d floors" % n

	## The least size that holds the track's pill for `n` floors (it is drawn centred in its rect).
	static func min_size(n: int) -> Vector2:
		var w := 12.0 * float(n) + 16.0
		return Vector2(ceilf(w + 17.0 * 2.0 + CampaignMapScreen.TRACK_BOSS_ICON), 28.0)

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
				# The rest site's choices (owner, 10 Dec 2026, batch b #10): Heal, Duplicate and Upgrade, with the rewards
				# page's icons.
				_chips.add_child(_chip("heart", "Heal"))
				_chips.add_child(_chip(GameRewardPanels.icon_of("duplicate"), "Duplicate"))
				_chips.add_child(_chip(GameRewardPanels.icon_of("upgrade"), "Upgrade"))
			"boss":
				_chips.add_child(_chip("trophy", "Victory"))
		reset_size()

	## The Draft node's preview (owner, 10 Dec 2026): its kind, a name, and the cards the draft gives (its picks per
	## category and the basic unit's copies, CampaignRun.cfg "draft").
	func show_draft(run: CampaignRun) -> void:
		var col: Color = CampaignMapScreen.KIND_COL[CampaignMapScreen.DRAFT_KIND]
		(get_theme_stylebox("panel") as StyleBoxFlat).border_color = col
		_icon.texture = Gilt.icon(String(CampaignMapScreen.KIND_ICON[CampaignMapScreen.DRAFT_KIND]))
		_icon.custom_minimum_size = Vector2(CampaignMapScreen.PREVIEW_ICON, CampaignMapScreen.PREVIEW_ICON)
		_icon.modulate = col
		_kind.text = String(CampaignMapScreen.KIND_NAME[CampaignMapScreen.DRAFT_KIND]).to_upper()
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
