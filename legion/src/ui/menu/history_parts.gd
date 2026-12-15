class_name HistoryParts
extends RefCounted
## The pieces of the game history page (HistoryScreen; owner, 10 Dec 2026 b, #13; designs run-history-campaign.png and
## run-history-duel.png): a record's row in the list, its result badge, a stat tile, the campaign's path, a duel game's
## card, the final deck's "+N more" tile, and the art each record shows. Display only: nothing here changes a record.
## The game's own pieces stand in for the design's where the game has them: the map's room badges (CampaignMapScreen
## .Badge, KIND_ICON, KIND_COL) for the path, the run-over page's outcome icons (trophy, skull) for the results, GiltAvatar
## for the round art, GiltTag for a game's reward chips and the menu bar's gem art for the gems.

## Result colours: the design's gold, ember and ash.
const WIN := Color("f0c06a")
const LOSS := Color("e8564a")
const ASH := Color("8a7a70")
## The outcome icons (the campaign's run-over page: trophy and skull) and the flag of a run left.
const RESULT_ICON := {"victory": "trophy", "defeat": "skull", "abandoned": "flag"}
const RESULT_WORD := {"victory": "Victory", "defeat": "Defeat", "abandoned": "Abandoned"}
## The campaign's banner and the source of its round thumbnail (the map on the table).
const MAP_ART := "res://assets/art/campaign/map_table.jpg"
const MAP_THUMB_REGION := Rect2(560, 200, 440, 440)
## A duel against a person / the bot with no opponent card recorded: the Multiplayer / Versus Bot pennants' art.
const PERSON_ART := 218
const BOT_ART := 146
## A game's reward chips: kind -> [icon, one, many ("%d")].
const EVENT_CHIPS := {
	"draft": ["layers", "Drafted a card", "Drafted %d cards"], "claim": ["gift", "Claimed a card", "Claimed %d cards"],
	"add": ["plus", "Added a card", "Added %d cards"], "duplicate": ["copy", "Duplicated a card", "Duplicated %d cards"],
	"upgrade": ["circle-arrow-up", "Upgraded a card", "Upgraded %d cards"],
	"remove": ["scissors", "Removed a card", "Removed %d cards"], "basic": ["repeat-2", "Changed basics", "Changed basics"],
	"heal": ["heart", "Healed", "Healed"]}

static var _map_thumb: Texture2D


## The colour of result `res`.
static func result_color(res: String) -> Color:
	return WIN if res == "victory" else (LOSS if res == "defeat" else ASH)


## The card art record `r` shows for its opponent (series), or -1 for a campaign record.
static func art_id(r: Dictionary) -> int:
	if String(r["kind"]) != RunHistory.KIND_SERIES:
		return -1
	if int(r.get("art", -1)) > 0 and ResourceLoader.exists(CardArt.path_for(int(r["art"]))):
		return int(r["art"])
	return BOT_ART if String(r.get("mode", "")) == "bot" else PERSON_ART


## The round thumbnail of record `r`: the map for a campaign, the opponent's card art for a series.
static func thumb_texture(r: Dictionary) -> Texture2D:
	if String(r["kind"]) == RunHistory.KIND_CAMPAIGN:
		if _map_thumb == null and ResourceLoader.exists(MAP_ART):
			var at := AtlasTexture.new()
			at.atlas = load(MAP_ART)
			at.region = MAP_THUMB_REGION
			at.set_meta(GiltAvatar.ZOOM_META, 1.0)
			_map_thumb = at
		return _map_thumb
	return card_art(art_id(r))


## The banner art of record `r` (the map on the table, or the opponent's card art).
static func banner_texture(r: Dictionary) -> Texture2D:
	if String(r["kind"]) == RunHistory.KIND_CAMPAIGN:
		return load(MAP_ART) if ResourceLoader.exists(MAP_ART) else null
	return card_art(art_id(r))


## Card `id`'s art, or null.
static func card_art(id: int) -> Texture2D:
	var p := CardArt.path_for(id)
	return load(p) if id > 0 and ResourceLoader.exists(p) else null


## The chip text of `n` reward events of kind `kind`.
static func event_text(kind: String, n: int) -> String:
	var c: Array = EVENT_CHIPS.get(kind, ["", kind.capitalize(), kind.capitalize()])
	return String(c[1]) if n <= 1 else (String(c[2]) % n if String(c[2]).contains("%d") else String(c[2]))


## The kinds of `events` with their counts, in first-seen order: [[kind, n], ...].
static func event_counts(events: Array) -> Array:
	var order: Array = []
	var n := {}
	for e in events:
		if not n.has(e):
			order.append(e)
		n[e] = int(n.get(e, 0)) + 1
	return order.map(func(k): return [k, int(n[k])])


## The cards the final deck preview shows, at most `count` distinct ids: the deck's MVP cards first (a series), then the
## other cards that are not basic units, dearest first, then the rest.
static func preview_ids(r: Dictionary, count: int = 6) -> Array:
	var mvps := {}
	if String(r["kind"]) == RunHistory.KIND_SERIES:
		for g in r["games"]:
			if int(g["mvp"]) > 0:
				mvps[int(g["mvp"])] = int(mvps.get(int(g["mvp"]), 0)) + 1
	var ids: Array = []
	for id in r["deck"]:
		if not ids.has(int(id)) and CardDB.has(int(id)):
			ids.append(int(id))
	var rank := func(id: int) -> Array:
		var d := CardDB.get_def(id)
		var c = d.get("cost", null)
		return [int(mvps.get(id, 0)), 0 if String(d.get("category", "")) == "basic_unit" else 1,
			int(c) if (c is int or c is float) else 0]
	ids.sort_custom(func(a, b):
		var ra: Array = rank.call(a)
		var rb: Array = rank.call(b)
		for i in ra.size():
			if ra[i] != rb[i]:
				return ra[i] > rb[i]
		return a < b)
	return ids.slice(0, count)


# ------------------------------------------------------------------ pieces

## A record's row in the list (design "Run"): the round art ringed in the result's colour, the title, the kind and the
## date, the result badge; hovered it warms; selected it wears the gold frame, a warm wash from the right and the
## chevron. A BaseButton (the shared click cue); the screen handles the keys.
class Row:
	extends BaseButton

	const H := 78.0
	var record: Dictionary
	var selected := false:
		set(v):
			selected = v
			_chev.visible = v
			queue_redraw()
	var _hot := 0.0
	var _tw: Tween
	var _chev: TextureRect

	func _init(r: Dictionary) -> void:
		record = r
		name = "Row"
		custom_minimum_size = Vector2(0, H)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var h := HBoxContainer.new()
		h.name = "Content"
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 14
		h.offset_right = -14
		h.add_theme_constant_override("separation", 14)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		var res := String(r["result"])
		var av := GiltAvatar.new(HistoryParts.thumb_texture(r), 50.0)
		av.name = "Thumb"
		av.ring = HistoryParts.result_color(res)
		av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(av)
		var info := VBoxContainer.new()
		info.name = "Info"
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation", 2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(info)
		var t := Gilt.heading(String(r["title"]), 15, Gilt.IVORY, 1.0)
		t.name = "Title"
		# A title too long for the line beside the badge wraps once (the design's selected row), never more.
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.max_lines_visible = 2
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(t)
		var sub := Gilt.eyebrow("%s  ·  %s" % [RunHistory.kind_text(r).to_upper(), RunHistory.date_text(int(r["t"]))], 12,
			Gilt.MUTED, 2.0)
		sub.name = "Sub"
		info.add_child(sub)
		var b := ResultBadge.new(res, 11, 24.0)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		_chev = Gilt.icon_rect("chevron-right", 16.0, Gilt.GOLD)
		_chev.name = "Chevron"
		_chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_chev.visible = false
		h.add_child(_chev)
		mouse_entered.connect(func():
			Sfx.hover_item()
			_ease(1.0))
		mouse_exited.connect(func(): _ease(0.0))

	func _ease(to: float) -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if UIStyle.reduce_motion or not is_inside_tree():
			_set_hot(to)
			return
		_tw = create_tween()
		_tw.tween_method(_set_hot, _hot, to, UIStyle.motion("hover" if to > _hot else "hover_out"))

	func _set_hot(k: float) -> void:
		_hot = k
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if selected:
			GiltDraw.box(self, r, Color(0.118, 0.086, 0.055, 0.95), Color.TRANSPARENT, 4.0)
			var w := Color(WIN, 0.13)
			var pts := PackedVector2Array([Vector2(0, 0), r.size * Vector2(1, 0), r.size, Vector2(0, r.size.y)])
			draw_polygon(pts, PackedColorArray([Color(w, 0.0), w, w, Color(w, 0.0)]))
			GiltDraw.box(self, r.grow(-0.75), Color.TRANSPARENT, Color(Gilt.GOLD, 0.9), 4.0, 1.5)
			return
		GiltDraw.box(self, r, Color(0.043, 0.035, 0.031, 0.35 + 0.35 * _hot), Gilt.LINE_SOFT.lerp(Gilt.LINE, _hot), 4.0)


## The result pill (design "Result"): the outcome's icon and word in its colour on a tint of it.
class ResultBadge:
	extends Control

	const TRACK := 2.5
	const PAD_X := 10.0
	const ICON := 12.0
	var result := "victory"
	var px := 12
	var height := 26.0

	func _init(res: String, p_px: int = 12, p_h: float = 26.0) -> void:
		result = res
		px = p_px
		height = p_h
		name = "Result"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var f := Gilt.heading_font(TRACK, 600)
		var w := f.get_string_size(_word(), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		custom_minimum_size = Vector2(ceilf(PAD_X + ICON + 6.0 + w + PAD_X - TRACK), height)

	func _word() -> String:
		return String(HistoryParts.RESULT_WORD[result]).to_upper()

	func _draw() -> void:
		var col := HistoryParts.result_color(result)
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.box(self, r.grow(-0.5), Color(col, 0.12), Color(col, 0.6), size.y / 2.0)
		var ic := Gilt.icon(String(HistoryParts.RESULT_ICON[result]))
		if ic != null:
			draw_texture_rect(ic, Rect2(Vector2(PAD_X, (size.y - ICON) / 2.0), Vector2(ICON, ICON)), false, col)
		var f := Gilt.heading_font(TRACK, 600)
		var asc := f.get_ascent(px)
		var y := (size.y - (asc + f.get_descent(px))) / 2.0 + asc
		draw_string(f, Vector2(PAD_X + ICON + 6.0, y), _word(), HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## A stat tile (design "Run Stats"): a dark well with a thin line; the icon in a round badge (or the gem art), the value
## in Cinzel and its label in italics.
class StatTile:
	extends Control

	var value_label: Label

	func _init(icon: String, value: String, label: String) -> void:
		name = "Stat_" + label.replace(" ", "")
		custom_minimum_size = Vector2(0, 72)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 16
		h.offset_right = -12
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		if icon == "gem":
			var g := TextureRect.new()
			g.name = "Gem"
			g.texture = load(GiltTopBar.GEM_ART) if ResourceLoader.exists(GiltTopBar.GEM_ART) else Gilt.icon("gem")
			g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			g.custom_minimum_size = Vector2(34, 34)
			g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			g.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(g)
		else:
			var b := CampaignMapScreen.Badge.new(icon, Gilt.GOLD, 34.0, 0.46)
			b.name = "Icon"
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(b)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(v)
		value_label = Gilt.heading(value, 20, Gilt.IVORY, 1.0, true, 600)
		value_label.name = "Value"
		v.add_child(value_label)
		var l := Gilt.eyebrow(label, 13, Gilt.MUTED, 1.0)
		l.name = "Label"
		l.clip_text = true
		v.add_child(l)

	func _draw() -> void:
		GiltDraw.box(self, Rect2(Vector2.ZERO, size), Color(0.051, 0.043, 0.039, 0.8), Gilt.LINE_SOFT, 3.0)


## The campaign's road (design "Path Taken"): one of the map's room badges per floor passed, joined by the gold thread,
## each with its floor under it; the boss's badge larger at the end. A run lost ends on the room that beat it (ringed in
## ember with a cross); floors never reached show as faint rings up to the boss.
class PathStrip:
	extends Control

	const NODE := 34.0
	const BOSS := 44.0
	const LINE_Y := 21.0
	var kinds: Array = []
	## The card each room showed on the map (RunHistory "arts": a card id, or -1 for a ? or rest room's own back); [] for
	## a record from before them (owner, 14 Dec 2026, #30), whose rooms then have no hover card.
	var arts: Array = []
	var floors := 12
	var lost := false

	func _init(p_kinds: Array, p_floors: int, p_lost: bool, p_arts: Array = []) -> void:
		name = "PathTaken"
		kinds = p_kinds
		arts = p_arts if p_arts.size() == p_kinds.size() else []
		floors = maxi(1, p_floors)
		lost = p_lost
		custom_minimum_size = Vector2(0, 70)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(_place)
		ready.connect(_place)   # a size given before it joined the tree sends no resized

	## The number of slots: every floor and the boss.
	func slots() -> int:
		return maxi(floors + 1, kinds.size())

	## The centre x of slot `i`.
	func slot_x(i: int) -> float:
		var n := slots()
		var pad := BOSS / 2.0 + 2.0
		return pad + (size.x - 2.0 * pad) * (float(i) / float(maxi(1, n - 1)))

	func _place() -> void:
		for c in get_children():
			remove_child(c)   # out at once, so the new badges keep their names (Node0...) on a second layout
			c.queue_free()
		for i in kinds.size():
			var k := String(kinds[i])
			var boss := k == "boss"
			var px := BOSS if boss else NODE
			var last_lost := lost and i == kinds.size() - 1
			var col: Color = HistoryParts.LOSS if last_lost else CampaignMapScreen.KIND_COL.get(k, Gilt.GOLD)
			var b := CampaignMapScreen.Badge.new(String(CampaignMapScreen.KIND_ICON.get(k, "circle-dot")), col, px,
				CampaignMapScreen.BOSS_ICON_K if boss else CampaignMapScreen.KIND_ICON_K)
			b.name = "Node%d" % i
			b.position = Vector2(roundf(slot_x(boss_slot(i)) - px / 2.0), roundf(LINE_Y - px / 2.0))
			b.pivot_offset = b.size / 2.0
			add_child(b)
			if not arts.is_empty():
				var tip := RoomTip.new(b, k, int(arts[i]))
				tip.name = "Tip%d" % i
				add_child(tip)
		queue_redraw()

	## The slot of path node `i` (the boss always takes the last slot).
	func boss_slot(i: int) -> int:
		return slots() - 1 if String(kinds[i]) == "boss" else i

	func _draw() -> void:
		var n := slots()
		var done := kinds.size()
		var reached := slot_x(boss_slot(done - 1)) if done > 0 else slot_x(0)
		if done > 1:
			GiltDraw.hline(self, Vector2(slot_x(0), LINE_Y), Vector2(reached, LINE_Y), Gilt.GOLD_L, Gilt.GOLD, 2.0)
		if reached < slot_x(n - 1):
			draw_dashed_line(Vector2(reached + NODE / 2.0 + 4.0, LINE_Y), Vector2(slot_x(n - 1) - BOSS / 2.0 - 4.0, LINE_Y),
				Color(Gilt.GOLD, 0.25), 1.0, 5.0, true, true)
		var has_boss := done > 0 and String(kinds[done - 1]) == "boss"
		for i in range(done, n):
			var boss := i == n - 1
			if boss and has_boss:
				continue
			var r := (BOSS if boss else NODE) / 2.0 - 0.5
			draw_circle(Vector2(slot_x(i), LINE_Y), r, Color(0.051, 0.043, 0.039, 0.85), true, -1.0, true)
			draw_arc(Vector2(slot_x(i), LINE_Y), r, 0.0, TAU, 40, Color(Gilt.GOLD, 0.22), 1.0, true)
			if boss:
				var ic := Gilt.icon(String(CampaignMapScreen.KIND_ICON["boss"]))
				if ic != null:
					var s := BOSS * CampaignMapScreen.BOSS_ICON_K
					draw_texture_rect(ic, Rect2(Vector2(slot_x(i), LINE_Y) - Vector2(s, s) / 2.0, Vector2(s, s)), false,
						Color(CampaignMapScreen.KIND_COL["boss"], 0.3))
		if lost and done > 0:
			var c := Vector2(slot_x(boss_slot(done - 1)), LINE_Y) + Vector2(NODE / 2.0 - 3.0, -NODE / 2.0 + 3.0)
			draw_circle(c, 7.0, Color("0d0b0a"), true, -1.0, true)
			draw_arc(c, 7.0, 0.0, TAU, 24, HistoryParts.LOSS, 1.0, true)
			var ic := Gilt.icon("x")
			if ic != null:
				draw_texture_rect(ic, Rect2(c - Vector2(5, 5), Vector2(10, 10)), false, HistoryParts.LOSS)
		var f := Gilt.body_font()
		for i in done:
			if String(kinds[i]) == "boss":
				continue
			var x := slot_x(i)
			draw_string(f, Vector2(x - 15.0, 62.0), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 30.0, 12, Gilt.DIM)


## Owner, 14 Dec 2026 (#30): "when you hover over a room on the path taken section it should show a tooltip of the card
## that was on the map for that room". A hover area over one room's badge: the badge swells a little while hovered, and
## its tooltip is that room's map card: a fight's card face (the game's CardWidget, as the final deck's) or a ? or rest
## room's own card back (CampaignMapScreen.BACK_ART). No tooltip when the room had neither.
class RoomTip:
	extends Control

	## The tooltip card's size (the final deck's cards, half as large again).
	const CARD := Vector2(180, 252)
	const GROW := 1.14
	var badge: Control
	var kind := ""
	var art := -1
	var _tw: Tween

	func _init(p_badge: Control, p_kind: String, p_art: int) -> void:
		badge = p_badge
		kind = p_kind
		art = p_art
		position = p_badge.position
		size = p_badge.size
		mouse_filter = Control.MOUSE_FILTER_STOP if has_card() else Control.MOUSE_FILTER_IGNORE
		tooltip_text = " " if has_card() else ""   # any text: the tooltip itself is the card (_make_custom_tooltip)
		mouse_entered.connect(_hover.bind(true))
		mouse_exited.connect(_hover.bind(false))

	## True when the room showed a card on the map: a fight's card, or a ? or rest room's back.
	func has_card() -> bool:
		return art > 0 or CampaignMapScreen.BACK_ART.has(kind)

	func _hover(on: bool) -> void:
		if on:
			Sfx.hover_card()
		if _tw != null:
			_tw.kill()
		var to := Vector2.ONE * (GROW if on else 1.0)
		if UIStyle.reduce_motion or not is_inside_tree():
			badge.scale = to
			return
		_tw = create_tween()
		_tw.tween_property(badge, "scale", to, UIStyle.motion("hover" if on else "hover_out")).set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_OUT)

	func _make_custom_tooltip(_for_text: String) -> Object:
		return card()

	## The room's map card at CARD size (null when it had none).
	func card() -> Control:
		if art > 0:
			var w := CardWidget.new().setup(GameRewardPanels.card_view(Series.card_summary(art), []), "hand")
			w.name = "RoomCard"
			GameUi.resize_card(w, CARD)
			w.mouse_filter = Control.MOUSE_FILTER_IGNORE
			return w
		if CampaignMapScreen.BACK_ART.has(kind):
			var t := TextureRect.new()
			t.name = "RoomBack"
			t.texture = load(String(CampaignMapScreen.BACK_ART[kind]))
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.custom_minimum_size = CARD
			t.size = CARD
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			return t
		return null


## One game of a duel series (design "Series Games"): GAME n and its result, both sides' HP left and the turns, your
## MVP card (its round art and name) and the rewards taken after it.
class GameCard:
	extends Control

	var game: Dictionary
	var content: VBoxContainer

	func _init(g: Dictionary, n: int) -> void:
		game = g
		name = "Game%d" % n
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var v := VBoxContainer.new()
		v.name = "Content"
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 16
		v.offset_top = 14
		v.offset_right = -14
		v.offset_bottom = -14
		v.add_theme_constant_override("separation", 10)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		content = v
		v.minimum_size_changed.connect(update_minimum_size)
		var head := HBoxContainer.new()
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(head)
		var t := Gilt.heading("Game %d" % n, 16, Gilt.IVORY, 4.0)
		t.name = "Title"
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(t)
		var won := bool(g["won"])
		head.add_child(ResultBadge.new("victory" if won else "defeat", 11, 24.0))
		var hp := HBoxContainer.new()
		hp.name = "HpLine"
		hp.add_theme_constant_override("separation", 6)
		hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(hp)
		var sides := [["You", int(g["hp"][0])], ["Them", int(g["hp"][1])]]
		for s in sides:
			var heart := Gilt.icon_rect("heart", 13.0, HistoryParts.LOSS)
			heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hp.add_child(heart)
			var l := Gilt.body("%s %d" % [s[0], s[1]], 14, Gilt.PARCH)
			l.name = "Hp" + String(s[0])
			hp.add_child(l)
			hp.add_child(_dot())
		var turns := Gilt.body("Turn %d" % int(g["turns"]), 14, Gilt.MUTED)
		turns.name = "Turns"
		hp.add_child(turns)
		var mvp := int(g["mvp"])
		if mvp > 0 and CardDB.has(mvp):
			var row := HBoxContainer.new()
			row.name = "Mvp"
			row.add_theme_constant_override("separation", 8)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(row)
			var av := GiltAvatar.new(HistoryParts.card_art(mvp), 28.0)
			av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(av)
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", -4)
			col.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(col)
			col.add_child(Gilt.eyebrow("MVP", 11, Gilt.GOLD, 3.0))
			var nm := Gilt.body(String(CardDB.get_def(mvp)["name"]), 15, Gilt.IVORY)
			nm.name = "MvpName"
			nm.clip_text = true
			nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			col.add_child(nm)
		var chips := HFlowContainer.new()
		chips.name = "Events"
		chips.add_theme_constant_override("h_separation", 6)
		chips.add_theme_constant_override("v_separation", 6)
		chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for kc in HistoryParts.event_counts(g["events"]):
			var c: Array = HistoryParts.EVENT_CHIPS.get(String(kc[0]), ["circle-dot"])
			var tag := GiltTag.new(HistoryParts.event_text(String(kc[0]), int(kc[1])), String(c[0]))
			tag.set_size_px(13, 26.0)
			chips.add_child(tag)
		if bool(g["forfeit"]):
			var ft := GiltTag.new("Forfeited", "flag", HistoryParts.ASH)
			ft.set_size_px(13, 26.0)
			chips.add_child(ft)
		if chips.get_child_count() > 0:
			v.add_child(chips)

	## Its content and the padding (the content's size is only known once the fonts apply, in the tree).
	func _get_minimum_size() -> Vector2:
		return Vector2(0, ceilf(content.get_combined_minimum_size().y + 28.0)) if content != null else Vector2.ZERO

	func _dot() -> Label:
		return Gilt.body("·", 14, Gilt.DIM)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var col := HistoryParts.WIN if bool(game["won"]) else HistoryParts.LOSS
		GiltDraw.box(self, r, Color(0.051, 0.043, 0.039, 0.8), Color.TRANSPARENT, 3.0)
		var top := Color(col, 0.08)
		var pts := PackedVector2Array([Vector2.ZERO, Vector2(r.size.x, 0), r.size, Vector2(0, r.size.y)])
		draw_polygon(pts, PackedColorArray([top, top, Color(col, 0.0), Color(col, 0.0)]))
		GiltDraw.box(self, r, Color.TRANSPARENT, Color(col, 0.35), 3.0)


## The final deck's last tile (design "More Cards"): "+22" on a dashed frame (no "more" under it: the count says it);
## it opens the full deck.
class MoreTile:
	extends BaseButton

	var count := 0
	var _hot := false

	func _init(n: int, sz: Vector2) -> void:
		count = n
		name = "More"
		custom_minimum_size = sz
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func():
			_hot = true
			Sfx.hover_item()
			queue_redraw())
		mouse_exited.connect(func():
			_hot = false
			queue_redraw())

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.box(self, r, Color(0.051, 0.043, 0.039, 0.8 if not _hot else 0.95), Color.TRANSPARENT, 6.0)
		var col := Color(Gilt.GOLD, 0.4 if not _hot else 0.8)
		var pts := [Vector2(0.5, 0.5), Vector2(size.x - 0.5, 0.5), Vector2(size.x - 0.5, size.y - 0.5), Vector2(0.5, size.y - 0.5)]
		for i in 4:
			draw_dashed_line(pts[i], pts[(i + 1) % 4], col, 1.0, 4.0, true, true)
		var hf := Gilt.heading_font(1.0, 600)
		GiltDraw.text_centered(self, hf, r, "+%d" % count, 30, Gilt.GOLD_L.lerp(Color.WHITE, 0.3 if _hot else 0.0))
