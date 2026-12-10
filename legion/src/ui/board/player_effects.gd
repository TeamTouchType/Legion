class_name PlayerEffects
extends Control
## Persistent-effect icons beside a player's plate (owner, 10 Dec 2026): "an icon similar to the status icons to the
## right of the player info pane that appears when a persistent effect is occurring that is not easily visible on the
## field". One enamelled badge per effect (tools/gen_status_badges.py, assets/icons/effects/badge_<key>.svg; the
## glyph says the card: an owl for Owlbear Druid, a spectre for Demented Apparition...). The frame says whether the
## effect helps this plate's player (round) or hinders them (rounded square), as the status badges do.
##
## The effects come from the player view's "effects" (MatchView.persistent_effects): only the cards in BADGES show.
## Hovering an icon shows the status icons' instant tip (StatusTip): the card's name over the effect's wording from the
## card (the owner asked for this tooltip); clicking it emits `opened` (the board opens that card in the Card details
## pane).
##
## The plate places this column just right of itself (PlayerPlate._on_resized): icons run down from the plate's top
## and wrap into a further column after `rows`.

## A click on the icon of card `uid` (definition `id`).
signal opened(uid: int, id: int)

## The cards with an icon, and their badge key (assets/icons/effects/badge_<key>.svg).
const BADGES := {228: "instant_grat", 36: "dante", 221: "succubus", 41: "delayed_grat", 189: "owlbear", 147: "demented"}
const BADGE_DIR := "res://assets/icons/effects/"
## Icon side and the gap between icons (px).
const ICON := 30.0
const GAP := 6.0
## Hovered icon: grows by this much (reduce motion: it only brightens).
const HOVER_GROW := 1.12
## The wording quoted for an effect that waits for the next turn (the card's sentence that starts with it).
const NEXT_TURN_MARK := "At the start of your next turn"

## Most icons per column (the plate sets it from its height).
var rows: int = 4:
	set(v):
		rows = maxi(1, v)
		_layout()
## The entries shown, in order (MatchView.persistent_effects entries that have a badge).
var entries: Array = []

static var _tex := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "PlayerEffects"


## The badge of `key` (null when its file is missing).
static func badge(key: String) -> Texture2D:
	if not _tex.has(key):
		var path := BADGE_DIR + "badge_" + key + ".svg"
		_tex[key] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex[key]


## The badge key of effect entry `e` ("" when its card has no icon).
static func key_of(e: Dictionary) -> String:
	return String(BADGES.get(int(e.get("id", -1)), ""))


## The effect's wording, quoted from the card (card text is never reworded): a waiting effect's "At the start of
## your next turn: ..." sentence (Instant / Delayed Gratification), Dante's and a destroyed Succubus Harpie's On
## Leave, and the Ongoing text of a card restricting this player.
static func describe(e: Dictionary) -> String:
	var id := int(e.get("id", -1))
	var d := CardDB.get_def(id) if CardDB.has(id) else {}
	var when := String(e.get("when", ""))
	var text := ""
	match id:
		228, 41:
			text = clause(String(d.get("on_summon", "")), NEXT_TURN_MARK)
		36:
			text = String(d.get("on_destruction", ""))
		221:
			text = String(d.get("ongoing" if when == "ongoing" else "on_destruction", ""))
		189, 147:
			text = String(d.get("ongoing", ""))
	if text.strip_edges() == "":
		text = String(d.get("description", ""))
	return text.strip_edges()


## The sentence of `text` that starts at `mark` (up to and with its full stop); all of `text` when `mark` is absent.
static func clause(text: String, mark: String) -> String:
	var i := text.find(mark)
	if i < 0:
		return text
	var j := text.find(".", i)
	return text.substr(i) if j < 0 else text.substr(i, j - i + 1)


## The tip of effect entry `e` as one text (tests, logs): the card's name, then the effect.
static func tip_text(e: Dictionary) -> String:
	return "%s\n%s" % [String(e.get("name", "")), describe(e)]


## Shows the effects of `list` (MatchView.persistent_effects entries) that have a badge; rebuilt only on a change.
func set_effects(list: Array) -> void:
	var shown := list.filter(func(e): return key_of(e) != "")
	if shown == entries:
		return
	entries = shown
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for e in entries:
		var ic := Icon.new(e)
		ic.pressed.connect(func(): opened.emit(int(e.get("uid", -1)), int(e.get("id", -1))))
		add_child(ic)
	_layout()


## The icon controls, in order.
func icons() -> Array:
	return get_children().filter(func(c): return c is Icon and not c.is_queued_for_deletion())


func _layout() -> void:
	var list := icons()
	for i in list.size():
		var ic: Control = list[i]
		ic.position = Vector2(floorf(float(i) / float(rows)) * (ICON + GAP), float(i % rows) * (ICON + GAP))
		ic.size = Vector2(ICON, ICON)
	var cols := ceili(float(list.size()) / float(rows))
	size = Vector2(maxf(0.0, cols * (ICON + GAP) - GAP), maxf(0.0, mini(list.size(), rows) * (ICON + GAP) - GAP))


## One effect icon: the badge with a drop shadow, a hover lift, the card-name tip and a click.
class Icon extends Control:
	signal pressed
	var entry: Dictionary
	var key: String
	var hot: bool = false

	func _init(e: Dictionary) -> void:
		entry = e
		key = PlayerEffects.key_of(e)
		name = "Effect_" + key
		custom_minimum_size = Vector2(PlayerEffects.ICON, PlayerEffects.ICON)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_entered.connect(func(): _hover(true))
		mouse_exited.connect(func(): _hover(false))
		tree_exiting.connect(func(): StatusTip.hide_for(self))
		gui_input.connect(_on_input)

	## The status icons' instant tip (StatusTip): the card's name over the effect's wording.
	func _hover(on: bool) -> void:
		hot = on
		queue_redraw()
		if on:
			StatusTip.show_for(self, String(entry.get("name", "")), get_global_transform_with_canvas() * Rect2(Vector2.ZERO, size), PlayerEffects.describe(entry))
		else:
			StatusTip.hide_for(self)

	func _on_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			StatusTip.hide_for(self)
			pressed.emit()

	func _draw() -> void:
		var tex := PlayerEffects.badge(key)
		if tex == null:
			return
		var k := PlayerEffects.HOVER_GROW if hot and not UIStyle.reduce_motion else 1.0
		var d := size * k
		var r := Rect2((size - d) / 2.0, d)
		draw_texture_rect(tex, Rect2(r.position + Vector2(0, d.y * 0.07), d), false, Color(0, 0, 0, 0.5))   # drop shadow
		draw_texture_rect(tex, r, false, Color(1.12, 1.12, 1.12) if hot else Color.WHITE)
