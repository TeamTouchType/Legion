class_name MenuSeriesPanel
extends BaseButton
## The main menu's Current Series panel (main-menu.png, 560 x 150 at 850, 740): the newest saved
## series between games. "CURRENT SERIES · BEST OF THREE" and the next game's number, both sides'
## names with their win pips (one per win needed) and decks, and the score between them. More than
## one save stacks faint panel edges behind it. Clicking it lists every saved series (resume / delete).

const SIZE := Vector2(560, 150)
const PAD := Vector2(32, 24)
const NUMBERS := ["ZERO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "ELEVEN"]

## The save shown (a SeriesStore.list() entry) and its deck names [yours, theirs].
var save: Dictionary = {}
var deck_names: Array = ["", ""]
## How many saves exist (edges stack behind the panel when more than one).
var stack := 1
var _hover := 0.0
var _tw: Tween


func _init(p_save: Dictionary = {}, p_stack: int = 1) -> void:
	save = p_save
	stack = p_stack
	deck_names = MenuSeriesPanel.deck_names_of(String(p_save.get("id", "")))
	custom_minimum_size = SIZE
	size = SIZE
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	name = "SeriesPanel"
	mouse_entered.connect(func(): _anim(1.0))
	mouse_exited.connect(func(): _anim(0.0))


func _anim(to: float) -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_method(func(k): _hover = k; queue_redraw(), _hover, to, UIStyle.dur(0.14))


## The saved deck names [seat 0, seat 1] of save `id` ("" where unknown).
static func deck_names_of(id: String) -> Array:
	var d := MenuSeriesPanel.read_save(id)
	var names: Array = d.get("deck_names", ["", ""]) if d.get("deck_names") is Array else ["", ""]
	while names.size() < 2:
		names.append("")
	return [String(names[0]), String(names[1])]


## The raw JSON of save `id` (empty when unreadable).
static func read_save(id: String) -> Dictionary:
	if id == "":
		return {}
	var p := "%s/%s.json" % [SeriesStore.DIR, id]
	if not FileAccess.file_exists(p):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}


## "BEST OF THREE" / "SINGLE GAME" for a series length.
static func length_words(best_of: int) -> String:
	if best_of <= 1:
		return "SINGLE GAME"
	return "BEST OF " + (NUMBERS[best_of] if best_of < NUMBERS.size() else str(best_of))


## [text, size] that fits `s` into `w` px: the size steps down to 14 px, then the text is cut with an
## ellipsis (long Steam names).
static func fit_text(f: Font, s: String, px: int, w: float) -> Array:
	var size := px
	while size > 14 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
		size -= 1
	var t := s
	while t.length() > 1 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
		t = t.substr(0, t.length() - 2) + "…"
	return [t, size]


## Wins needed to take a series of `best_of` games.
static func wins_needed(best_of: int) -> int:
	return int(best_of / 2) + 1


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# Further saves: faint panel edges stacked above the top edge.
	for i in range(mini(stack - 1, 2), 0, -1):
		var e := Rect2(r.position + Vector2(14.0 * i, -6.0 * i), Vector2(r.size.x - 28.0 * i, 12))
		GiltDraw.box(self, e, Color(0.067, 0.055, 0.047, 0.85), Color(0.788, 0.631, 0.369, 0.22 - 0.06 * i), 4.0)
	if _hover > 0.0:
		GiltDraw.shadow(self, r, Color(0.831, 0.686, 0.416, 0.18 * _hover), 16.0, 0.0, 4.0)
	GiltDraw.panel(self, r, Gilt.PANEL_FILL, 0.14, Gilt.LINE.lerp(Color(Gilt.GOLD_HI, 0.8), _hover), 4.0)
	GiltDraw.ornaments(self, r, 10.0)
	var best_of := int(save.get("best_of", 3))
	var scores: Array = save.get("scores", [0, 0])
	var names: Array = save.get("names", ["", ""])
	var lf := Gilt.label_font(4.0)
	var lf1 := Gilt.label_font(1.0)
	var y := PAD.y + lf.get_ascent(14)
	draw_string(lf, Vector2(PAD.x, y), "CURRENT SERIES  ·  " + length_words(best_of), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Gilt.GOLD)
	var game := "Game %d" % (int(save.get("game_no", 0)) + 1)
	draw_string(lf1, Vector2(PAD.x, PAD.y + lf1.get_ascent(15)), game, HORIZONTAL_ALIGNMENT_RIGHT, size.x - PAD.x * 2.0, 15, Gilt.MUTED)
	# Score row.
	var hf := Gilt.heading_font(1.5)
	var row_y := PAD.y + 20.0 + 14.0
	var need := wins_needed(best_of)
	var side_w := (size.x - PAD.x * 2.0) / 2.0 - 70.0
	for s in 2:
		var right := s == 1
		var align := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
		var x := size.x - PAD.x - side_w if right else PAD.x
		var ny := row_y + hf.get_ascent(20)
		var fit := MenuSeriesPanel.fit_text(hf, String(names[s]) if s < names.size() else "", 20, side_w)
		GiltDraw.text(self, hf, Vector2(x, ny), fit[0], fit[1], Gilt.IVORY, 0.85, align, side_w)
		var py := row_y + hf.get_height(20) + 6.0 + 6.0
		var pw := need * 12.0 + (need - 1) * 6.0
		var px0 := (size.x - PAD.x - pw) if right else PAD.x
		var won := int(scores[s]) if s < scores.size() else 0
		for i in need:
			var c := Vector2(px0 + 6.0 + i * 18.0, py)
			if i < won:
				GiltDraw.diamond(self, c, 12.0)
			else:
				var dark := Color("2a221a")
				GiltDraw.diamond(self, c, 12.0, 12.0, 1.0, [dark, dark, dark], Gilt.GOLD_D)
		var deck := String(deck_names[s])
		if deck != "":
			var dy := py + 6.0 + 6.0 + lf1.get_ascent(13)
			draw_string(lf1, Vector2(x, dy), "Deck  ·  " + deck, align, side_w, 13, Gilt.DIM)
	var sf := Gilt.heading_font(2.0, 700)
	var score := "%d — %d" % [int(scores[0]) if scores.size() > 0 else 0, int(scores[1]) if scores.size() > 1 else 0]
	var sy := row_y + 8.0 + sf.get_ascent(36) - 6.0
	GiltDraw.text(self, sf, Vector2(0, sy), score, 36, Gilt.GOLD_L, 0.85, HORIZONTAL_ALIGNMENT_CENTER, size.x)
