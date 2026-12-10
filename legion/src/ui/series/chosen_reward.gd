class_name ChosenReward
extends Control
## One reward chosen between games, as the "Chosen" list of the rewards page shows it (O28, owner 7 Dec 2026):
## the card the reward was about as a small card, with a round badge on its top right corner that says what
## happened to it (show, don't tell; no tag, no sentence):
##
## - added (Draft a card, Add a card, Duplicate a card, Add a basic unit): a green plus;
## - upgraded: a gold up chevron, and the new upgrade's seal on the card itself;
## - removed: a red minus, and the card greyed;
## - basic units changed: the new basic unit with the ivory swap arrows.
##
## Right-click inspects the card (`inspected`). A fresh entry can pop in (pop_in): the card rises and fades in,
## then its badge springs out of the corner.
##
##     var c := ChosenReward.new("Upgraded Wolf Rider: Economy")
##     c.inspected.connect(gs.inspect.inspect_widget)

## Right-click on the card (the card details).
signal inspected(w: CardWidget)

## The small card and the badge (diameter); the badge's centre sits BADGE_IN px inside the card's corner, so it
## stands out of the card by BADGE / 2 - BADGE_IN. E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (60 x 84.8 before).
const CARD := Vector2(60, 90)
const BADGE := 22.0
const BADGE_IN := 4.0
## What each kind of change looks like: [Lucide icon, colour].
const LOOK := {
	"added": ["plus", Color("6fd38a")],
	"upgraded": ["chevron-up", Color("f0cf7a")],
	"removed": ["minus", Color("e8605a")],
	"changed": ["refresh-cw", Color("e6dccb")],
}
## The reward kinds (GameRewardPanels.reward_kind) that add a card.
const ADDS := ["draft", "add", "duplicate", "extra_basic"]

## The parsed entry (see entry_of).
var entry: Dictionary = {}
var card: CardWidget
var badge: Badge


## The card's size (CARD unless the holder asks for another; owner, 8 Dec 2026: two across the rewards' panel).
var card_px: Vector2 = CARD


## `text`: one sentence of the rewards view's `taken` list ("Drafted Faerie Flight"); `card_size` the card's size.
func _init(text: String = "", card_size: Vector2 = CARD) -> void:
	name = "ChosenReward"
	entry = entry_of(text)
	card_px = card_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var over := BADGE / 2.0 - BADGE_IN
	custom_minimum_size = card_px + Vector2(over, over)
	card = CardWidget.new()
	card.name = "Card"
	var id := int(entry.get("id", -1))
	card.setup(GameRewardPanels.card_view(Series.card_summary(id), entry.get("upgrades", [])) if id >= 0 else {}, "hand")
	GameUi.resize_card(card, card_px)
	card.position = Vector2(0, over)
	card.flip_on_hover = false
	card.auto_hover = id >= 0
	card.mouse_default_cursor_shape = Control.CURSOR_ARROW
	if String(entry.get("change", "")) == "removed":
		card.modulate = Color(0.62, 0.6, 0.58, 0.8)
	card.right_pressed.connect(func(w): inspected.emit(w))
	add_child(card)
	var look: Array = LOOK.get(String(entry.get("change", "added")), LOOK["added"])
	badge = Badge.new(String(look[0]), look[1] as Color)
	badge.name = "Badge_" + String(entry.get("change", "added"))
	badge.size = Vector2(BADGE, BADGE)
	badge.position = Vector2(card_px.x - BADGE_IN - BADGE / 2.0, over + BADGE_IN - BADGE / 2.0)
	badge.pivot_offset = badge.size / 2.0
	add_child(badge)


## Gives the card a new size `sz` (the holder fits the cards to its row: GameRewardPanels.fit_chosen).
func set_card_px(sz: Vector2) -> void:
	if sz == card_px:
		return
	card_px = sz
	var over := BADGE / 2.0 - BADGE_IN
	custom_minimum_size = card_px + Vector2(over, over)
	if is_instance_valid(card):
		GameUi.resize_card(card, card_px)
	if is_instance_valid(badge):
		badge.position = Vector2(card_px.x - BADGE_IN - BADGE / 2.0, over + BADGE_IN - BADGE / 2.0)
	_place_card.call_deferred()


func _notification(what: int) -> void:
	# The card keeps its small size in this plain Control (no container sizes it; a CardWidget set up as "hand"
	# would otherwise keep the hand card's size).
	if what == NOTIFICATION_READY or what == NOTIFICATION_RESIZED:
		_place_card.call_deferred()


func _place_card() -> void:
	if is_instance_valid(card):
		card.size = card_px
		card.pivot_offset = card_px / 2.0


## What a `taken` sentence was about: {kind (GameRewardPanels.reward_kind), change ("added", "upgraded",
## "removed", "changed"), id (the card, -1 when it is not found), upgrades (the new upgrade's key, upgrades)}.
static func entry_of(text: String) -> Dictionary:
	var k := GameRewardPanels.reward_kind(text)
	var kind := String(k["kind"])
	var detail := String(k["detail"])
	var out := {"kind": kind, "change": "added", "id": -1, "upgrades": []}
	match kind:
		"upgrade":
			out["change"] = "upgraded"
			if detail.contains(": "):
				var un := detail.get_slice(": ", detail.get_slice_count(": ") - 1)
				detail = detail.trim_suffix(": " + un)
				for d in CardStamps.defs():
					if String(d.get("name", "")) == un:
						out["upgrades"] = [String(d["key"])]
		"duplicate":
			# "Duplicated Krakeshin: Vitality" (owner, 10 Dec 2026): the copy keeps the duplicated copy's upgrades.
			if detail.contains(": "):
				var names := detail.get_slice(": ", detail.get_slice_count(": ") - 1)
				var keys: Array = []
				for un in names.split(", "):
					for d in CardStamps.defs():
						if String(d.get("name", "")) == un:
							keys.append(String(d["key"]))
				if not keys.is_empty():
					detail = detail.trim_suffix(": " + names)
					out["upgrades"] = keys
		"remove":
			out["change"] = "removed"
		"basic":
			out["change"] = "changed"
			# "3 basic units to Basic Mage (Fire)": the basic unit they became.
			if detail.contains(" to "):
				detail = detail.get_slice(" to ", detail.get_slice_count(" to ") - 1)
	out["id"] = card_id(detail)
	return out


## The id of the card named `label` ("Faerie Flight", or a basic unit's "Basic Mage (Fire)" with its Type), -1
## when no card has that name.
static func card_id(label: String) -> int:
	var nm := label.strip_edges()
	var type := ""
	if nm.ends_with(")") and nm.contains(" ("):
		type = nm.get_slice(" (", nm.get_slice_count(" (") - 1).trim_suffix(")")
		nm = nm.trim_suffix(" (%s)" % type)
	var found := -1
	for d in CardDB.all():
		if String(d.get("name", "")) != nm:
			continue
		if type == "" or String(d.get("type", "")) == type:
			return int(d["id"])
		if found == -1:
			found = int(d["id"])
	return found


## A new entry eases in: the card rises a little and fades in, then the badge springs out of the corner. `delay`
## staggers several. Instant under reduce motion.
func pop_in(delay: float = 0.0) -> void:
	if UIStyle.reduce_motion or not is_inside_tree():
		return
	card.modulate.a = 0.0
	var rest := card.position
	card.position = rest + Vector2(0, 10)
	badge.scale = Vector2.ZERO
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.set_parallel(true)
	var a := 0.8 if String(entry.get("change", "")) == "removed" else 1.0
	tw.tween_property(card, "modulate:a", a, UIStyle.dur(0.24)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "position", rest, UIStyle.dur(0.26)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(badge, "scale", Vector2.ONE, UIStyle.dur(0.22)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(UIStyle.dur(0.16))


## The change badge: a dark round medallion with a soft glow and a thin ring in the change's colour, its glyph
## in that colour, and a small shadow under it.
class Badge extends Control:
	var icon := "plus"
	var col := Color.WHITE

	func _init(p_icon: String, p_col: Color) -> void:
		icon = p_icon
		col = p_col
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0
		draw_circle(c + Vector2(0, 1.5), r + 1.0, Color(0, 0, 0, 0.55), true, -1.0, true)
		draw_circle(c, r + 2.5, Color(col, 0.12), true, -1.0, true)
		draw_circle(c, r, Color("16110d"), true, -1.0, true)
		draw_circle(c, r - 2.0, Color(col, 0.16), true, -1.0, true)
		draw_arc(c, r - 0.5, 0.0, TAU, 40, col, 1.4, true)
		var t := Gilt.icon(icon)
		if t != null:
			var g := r * 1.15
			draw_texture_rect(t, Rect2(c - Vector2(g, g) / 2.0, Vector2(g, g)), false, col.lightened(0.15))
