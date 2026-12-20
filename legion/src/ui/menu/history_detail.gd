class_name HistoryDetail
extends Control
## One record of the game history in full (HistoryScreen's right panel; owner, 10 Dec 2026 b, #13; designs
## run-history-campaign.png, run-history-duel.png), laid out as the designs:
##   the hero      the banner art (the map on the table / the opponent's card), the kind line, the title, the date and
##                 the time played; on the right VICTORY / DEFEAT / ABANDONED and the line under it
##   five tiles    campaign: Floor reached, Final HP, Elites slain, Cards in deck, Gems earned
##                 duel:     Series score, Games won, Turns played, Cards in deck, Gems earned
##   campaign      PATH TAKEN: the map's room badges of the road taken (HistoryParts.PathStrip), each showing the card
##                 the map showed for it on hover (HistoryParts.RoomTip; owner, 14 Dec 2026, #30)
##   duel          GAMES: one card per game (HistoryParts.GameCard)
##   FINAL DECK    six of the deck's cards (the game's card faces) and "+N" for the rest (it opens the full deck)
##   the actions   Save deck (the run end's SaveDeckButton) and View full deck (the deck modal, DeckView)
## The section header carries no card count: the Cards in deck tile shows it (UI rule: nothing said twice).
## Display only.

## View full deck, or the "+N" tile, was pressed.
signal full_deck_requested
## Save deck saved the record's deck under `deck_name`.
signal deck_saved(deck_name: String)

const HERO_H := 220.0
## The body's padding (left, top, right, bottom) and the gap between its parts (the design's).
const PAD := Vector4(34, 24, 34, 22)
const GAP := 16
## The least left under the actions, and how far the column's scroll bar (6 px) stands out into the page's margin.
const FOOT_MIN := 12.0
const PARTS_BAR_OUT := 6
const CARD := Vector2(120, 168)
const PREVIEW := 6
const CARD_GAP := 12
## Game cards narrower than this scroll sideways (a long series).
const GAME_MIN_W := 230.0
## The games' scroll bar, and the room it takes under the cards.
const SCROLL_BAR_H := 4.0
const SCROLL_BAR_ROOM := 12.0
const RESULT_PX := 54
## The hero title's size, and the least it is set to before it is cut short.
const TITLE_PX := 34
const TITLE_MIN_PX := 26
## The longer ABANDONED is set smaller, so the title keeps its room.
const RESULT_PX_LONG := 40
const RESULT_TRACK := 12.0
## The big result's gradients ([top, middle, bottom]; the post-game screen's victory gold) and glows.
const RESULT_LOOK := {
	"victory": [[Color("a87b3e"), Color("e9c77a"), Color("fff4cf")], Color("f0c06a55")],
	"defeat": [[Color("8e2a22"), Color("e8605a"), Color("ffd0c4")], Color("e8564a50")],
	"abandoned": [[Color("5e5650"), Color("a89a82"), Color("e4d6ba")], Color("8a7a7030")],
}

var record: Dictionary
var hero: Hero
var body: VBoxContainer
var _parts: VBoxContainer
var _parts_margin: MarginContainer
var _actions: HBoxContainer
var save_button: SaveDeckButton
var view_button: GiltButton
var tiles: Array[HistoryParts.StatTile] = []
var cards: Array[CardWidget] = []


## The page of record `r`. `saved_as`: the name its deck was saved under earlier while the screen was open ("" none).
func _init(r: Dictionary, saved_as: String = "") -> void:
	record = r
	name = "Detail"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero = Hero.new(r)
	add_child(hero)
	body = VBoxContainer.new()
	body.name = "Body"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = PAD.x
	body.offset_top = HERO_H + PAD.y
	body.offset_right = -PAD.z
	body.offset_bottom = -PAD.w
	body.add_theme_constant_override("separation", GAP)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	var parts := _add_parts()
	var row := HBoxContainer.new()
	row.name = "Stats"
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parts.add_child(row)
	for t in stat_tiles(r):
		var tile := HistoryParts.StatTile.new(String(t[0]), String(t[1]), String(t[2]))
		row.add_child(tile)
		tiles.append(tile)
	if String(r["kind"]) == RunHistory.KIND_CAMPAIGN:
		parts.add_child(_section("Path taken"))
		parts.add_child(HistoryParts.PathStrip.new(r["path"], int(r["floors"]), String(r["result"]) == "defeat",
			r.get("arts", [])))
	else:
		parts.add_child(_section("Games"))
		parts.add_child(_games(r["games"]))
	parts.add_child(_section("Final deck"))
	parts.add_child(_deck_row(r))
	var acts := HBoxContainer.new()
	_actions = acts
	acts.name = "Actions"
	acts.alignment = BoxContainer.ALIGNMENT_END
	acts.add_theme_constant_override("separation", 14)
	acts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(acts)
	save_button = SaveDeckButton.new(r["deck"], save_name(r))
	save_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	save_button.disabled = (r["deck"] as Array).is_empty()
	if saved_as != "":
		save_button.saved_name = saved_as
		save_button.text = "Saved"
		save_button.icon_name = "check"
		save_button.disabled = true
	save_button.saved.connect(func(n: String): deck_saved.emit(n))
	acts.add_child(save_button)
	view_button = GiltButton.new("View full deck", "primary")
	view_button.name = "ViewDeck"
	view_button.min_width = 300.0
	view_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	view_button.set_meta(Sfx.FAMILY_META, "primary")
	view_button.disabled = (r["deck"] as Array).is_empty()
	view_button.pressed.connect(func(): full_deck_requested.emit())
	acts.add_child(view_button)
	_fit_parts()


## The five tiles of record `r`: [icon, value, label] each.
static func stat_tiles(r: Dictionary) -> Array:
	var gems := ["gem", "+%s" % GemBank.text(int(r["gems"])) if int(r["gems"]) > 0 else "0", "Gems earned"]
	var deck := ["layers", str((r["deck"] as Array).size()), "Cards in deck"]
	if String(r["kind"]) == RunHistory.KIND_CAMPAIGN:
		return [["crown", "%d / %d" % [int(r["floor"]), int(r["floors"])], "Floor reached"],
			["heart", "%d / %d" % [int(r["hp"]), int(r["max_hp"])], "Final HP"],
			["skull", str(int(r["elites"])), "Elites slain"], deck, gems]
	var games: Array = r["games"]
	var won := games.filter(func(g): return bool(g["won"])).size()
	var turns := 0
	for g in games:
		turns += int(g["turns"])
	var sc: Array = r["score"]
	return [["swords", "%d — %d" % [int(sc[0]), int(sc[1])], "Series score"],
		["trophy", "%d of %d" % [won, games.size()], "Games won"], ["hourglass", str(turns), "Turns played"], deck, gems]


## The name Save deck gives record `r`'s deck: "Campaign deck", the series' deck name, or "Series deck".
static func save_name(r: Dictionary) -> String:
	if String(r["kind"]) == RunHistory.KIND_CAMPAIGN:
		return "Campaign deck"
	return String(r.get("deck_name", "")) if String(r.get("deck_name", "")) != "" else "Series deck"


func _section(text: String) -> GiltSection:
	var s := GiltSection.new(text, 13)
	s.name = "Section_" + text.replace(" ", "")
	return s


## The column of everything above the actions. The actions always stay in the frame: the column scrolls when it is too tall
## for the room above them (games with many rewards).
func _add_parts() -> VBoxContainer:
	_parts = VBoxContainer.new()
	_parts.name = "Parts"
	_parts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_parts.add_theme_constant_override("separation", GAP)
	_parts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parts_margin = MarginContainer.new()
	_parts_margin.name = "PartsMargin"
	_parts_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_parts_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_parts_margin)
	var scroll := SmoothScroll.new()
	scroll.name = "PartsScroll"
	UIStyle.apply_thin_scrollbar(scroll)
	scroll.add_child(_parts)
	_parts_margin.add_child(scroll)
	_parts.minimum_size_changed.connect(_fit_parts)
	resized.connect(_fit_parts)
	return _parts


func _fit_parts() -> void:
	var need := _parts.get_combined_minimum_size().y + GAP
	var room := size.y - HERO_H - PAD.y - GAP - _actions.get_combined_minimum_size().y - FOOT_MIN
	_parts_margin.custom_minimum_size.y = clampf(need, 0.0, maxf(0.0, room))
	# It clips only when it scrolls (a lifted card may reach over the edge), its bar in the page's margin.
	var scrolls := need - GAP > room
	(_parts_margin.get_child(0) as Control).clip_contents = scrolls
	_parts_margin.add_theme_constant_override("margin_right", -PARTS_BAR_OUT if scrolls else 0)


## The games side by side. They share the page's width; when it is too narrow for all of them they keep a readable width and
## scroll sideways.
func _games(games: Array) -> Control:
	var row := HBoxContainer.new()
	row.name = "Games"
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in games.size():
		var c := HistoryParts.GameCard.new(games[i], i + 1)
		c.custom_minimum_size.x = GAME_MIN_W
		row.add_child(c)
	var scroll := SmoothScroll.new()
	scroll.name = "GamesScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.get_h_scroll_bar().custom_minimum_size.y = SCROLL_BAR_H
	scroll.add_child(row)
	# The bar takes its own room under the cards, only while there is one.
	var fit := func() -> void:
		var need := row.get_combined_minimum_size()
		scroll.custom_minimum_size.y = need.y + (SCROLL_BAR_ROOM if need.x > scroll.size.x else 0.0)
	row.minimum_size_changed.connect(fit)
	scroll.resized.connect(fit)
	return scroll


func _deck_row(r: Dictionary) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.name = "FinalDeck"
	h.add_theme_constant_override("separation", CARD_GAP)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ids := HistoryParts.preview_ids(r, PREVIEW)
	for id in ids:
		var w := CardWidget.new().setup(DeckView.card_view(Series.card_summary(int(id)), []), "hand")
		GameUi.resize_card(w, CARD)
		w.auto_hover = true
		w.right_pressed.connect(_inspect)
		w.pressed.connect(_inspect)
		h.add_child(w)
		cards.append(w)
	var rest := (r["deck"] as Array).size() - ids.size()
	if rest > 0:
		var more := HistoryParts.MoreTile.new(rest, CARD)
		more.pressed.connect(func(): full_deck_requested.emit())
		h.add_child(more)
	return h


## Opens the Card Details modal of preview card `w` over the screen (a click or a right-click: the preview cards do
## nothing else).
func _inspect(w: CardWidget) -> void:
	if is_inside_tree() and CardInspector.is_inspectable(w.view):
		CardInspector.open(_host(), w.view, Callable(), w.get_global_rect())


func _host() -> Node:
	var n: Node = self
	while n.get_parent() != null and not (n is HistoryScreen):
		n = n.get_parent()
	return n


## The banner (design "Run Hero"): the art under a dark wash (heavier at the left and the foot, so the words read), the
## kind line, the title and the date and time on the left; the result and its line on the right.
class Hero:
	extends Control

	var record: Dictionary
	var tex: Texture2D
	var focus := Vector2(0.5, 0.3)
	var result: PostGameText
	var sub_label: Label

	func _init(r: Dictionary) -> void:
		record = r
		name = "Hero"
		set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		offset_bottom = HistoryDetail.HERO_H
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		tex = HistoryParts.banner_texture(r)
		var campaign := String(r["kind"]) == RunHistory.KIND_CAMPAIGN
		focus = Vector2(0.15, 0.3) if campaign else Vector2(0.5, 0.22)
		var left := VBoxContainer.new()
		left.name = "Left"
		left.add_theme_constant_override("separation", 6)
		left.anchor_top = 1.0
		left.anchor_bottom = 1.0
		left.offset_left = HistoryDetail.PAD.x
		left.offset_right = 640
		left.offset_top = -110
		left.offset_bottom = -26
		left.alignment = BoxContainer.ALIGNMENT_END
		left.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(left)
		var kind := HBoxContainer.new()
		kind.name = "Kind"
		kind.add_theme_constant_override("separation", 7)
		kind.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left.add_child(kind)
		var ki := Gilt.icon_rect("map" if campaign else "swords", 13.0, Gilt.GOLD)
		ki.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		kind.add_child(ki)
		var kt := HistoryText.kind_text(r).to_upper()
		if not campaign:
			var bo := int(r["best_of"])
			kt += "  ·  " + ("SINGLE GAME" if bo <= 1 else "BEST OF %d" % bo)
		var kl := Gilt.eyebrow(kt, 12, Gilt.GOLD, 4.0)
		kl.name = "KindText"
		kind.add_child(kl)
		var t := Gilt.heading(String(r["title"]), HistoryDetail.TITLE_PX, Gilt.IVORY, 3.0)
		t.name = "Title"
		t.clip_text = true
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		left.add_child(t)
		var when := HBoxContainer.new()
		when.name = "When"
		when.add_theme_constant_override("separation", 6)
		when.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left.add_child(when)
		for part in [["calendar", HistoryText.date_text(int(r["t"]))], ["hourglass", HistoryText.duration_text(int(r["secs"]))]]:
			var ic := Gilt.icon_rect(String(part[0]), 13.0, Gilt.GOLD)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			when.add_child(ic)
			var l := Gilt.body(String(part[1]), 15, Gilt.PARCH)
			l.name = "Date" if part[0] == "calendar" else "Duration"
			when.add_child(l)
			if part[0] == "calendar":
				var gap := Control.new()
				gap.custom_minimum_size.x = 12
				when.add_child(gap)
		var res := String(r["result"])
		var look: Array = HistoryDetail.RESULT_LOOK[res]
		result = PostGameText.new(String(HistoryParts.RESULT_WORD[res]).to_upper(),
			Gilt.font("h", 600, HistoryDetail.RESULT_TRACK),
			HistoryDetail.RESULT_PX_LONG if res == "abandoned" else HistoryDetail.RESULT_PX)
		result.name = "Result"
		result.grad = look[0]
		result.grad_mid = 0.5
		result.shadows = [{"offset": Vector2(0, 3), "blur": 6.0, "color": Color(0, 0, 0, 0.9)},
			{"offset": Vector2.ZERO, "blur": 16.0, "color": look[1]}]
		result.align = PostGameText.Align.RIGHT
		result.trail = HistoryDetail.RESULT_TRACK
		result.refresh()
		add_child(result)
		sub_label = Gilt.eyebrow(HistoryText.subline(r), 17, Gilt.PARCH, 1.5)
		sub_label.name = "Subline"
		sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sub_label.visible = sub_label.text != ""
		add_child(sub_label)
		resized.connect(_place)

	## The result sits on the title's line whatever its size (its foot level with the title's), the line under it level
	## with the date; the title stops short of the result.
	func _place() -> void:
		var ls := result.line_size()
		var right := size.x - HistoryDetail.PAD.z
		result.size = Vector2(ls.x + HistoryDetail.RESULT_TRACK, ls.y)
		var f := Gilt.font("h", 600, HistoryDetail.RESULT_TRACK)
		var px := HistoryDetail.RESULT_PX_LONG if String(record["result"]) == "abandoned" else HistoryDetail.RESULT_PX
		# Baseline at the title's (the title's foot is 52 px above the hero's foot: the date line and the gap under it).
		var base := size.y - 26.0 - 22.0 - 12.0
		result.position = Vector2(right - result.size.x + HistoryDetail.RESULT_TRACK / 2.0, base - f.get_ascent(px))
		sub_label.size = Vector2(500, 24)
		sub_label.position = Vector2(right - 500.0, size.y - 26.0 - 22.0)
		var left := get_node("Left") as Control
		left.offset_right = minf(640.0, result.position.x - 24.0)
		# A title longer than its room is set smaller (down to TITLE_MIN_PX) before it is cut short.
		var t := left.get_node("Title") as Label
		var tf := t.get_theme_font("font")
		var room := left.offset_right - left.offset_left
		var tpx := HistoryDetail.TITLE_PX
		while tpx > HistoryDetail.TITLE_MIN_PX and tf.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tpx).x > room:
			tpx -= 1
		t.add_theme_font_size_override("font_size", tpx)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("0f0c0b"))
		GiltDraw.tex_cover(self, tex, r, Color(0.78, 0.74, 0.7), focus)
		var a := Color(0.043, 0.035, 0.031, 0.82)
		var b := Color(0.043, 0.035, 0.031, 0.18)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x * 0.62, 0), Vector2(size.x * 0.62, size.y), Vector2(0, size.y)]),
			PackedColorArray([a, b, b, a]))
		draw_polygon(PackedVector2Array([Vector2(size.x * 0.62, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(size.x * 0.62, size.y)]),
			PackedColorArray([b, Color(a, 0.55), Color(a, 0.55), b]))
		var f0 := Color(0.059, 0.047, 0.043, 0.0)
		var f1 := Color(0.059, 0.047, 0.043, 0.92)
		draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.35), Vector2(size.x, size.y * 0.35), Vector2(size.x, size.y), Vector2(0, size.y)]),
			PackedColorArray([f0, f0, f1, f1]))
		GiltDraw.hline(self, Vector2(0, size.y - 0.5), Vector2(size.x, size.y - 0.5), Gilt.LINE_SOFT, Gilt.LINE_SOFT)
