class_name MenuItem
extends GiltPress
## One entry of the main menu's lists (main-menu.png): a Cinzel title with an optional italic sub line under it, only
## where it carries real data ("Best of 3 · Custom decks", "148 / 235 cards"). Hovered or `active`, a gold wash and a
## 2 px gold bar on the left edge light it and the title turns pale gold; the hover wash grows from the left edge to full
## width over WASH_GROW and shrinks back when the pointer leaves. Sfx's button hook reads `label_text` to pick the click
## (a muted Back plays the back sound).

const DEFAULT_SIZE := 22
## The hover wash's ease (s), in and out.
const WASH_GROW := 0.45
## The growing wash's soft leading edge (px).
const WASH_FEATHER := 56.0
const TITLE_TRACK := 3.0
const SUB_PX := 15
const PAD_LEFT := 24.0
const PAD_Y := 10.0
const WASH := Color(0.831, 0.686, 0.416)

## The item's label as given (Sfx reads it to pick the click; drivers find items by it).
var label_text := ""
var title := ""
var sub := ""
## Marked as the shown page's item.
var active := false:
	set(v):
		active = v
		queue_redraw()
## Drawn dimmed until hovered (a quiet item, e.g. a Back).
var muted := false
var title_px := DEFAULT_SIZE
## The hover wash's width 0..1 (eased).
var _wash_k := 0.0
var _wash_tw: Tween


func _init(t: String = "", size_px: int = DEFAULT_SIZE, is_muted: bool = false, p_sub: String = "") -> void:
	super()
	hover_in = 0.14
	hover_out = 0.14
	label_text = t
	title = t.to_upper()
	sub = p_sub
	title_px = size_px
	muted = is_muted
	name = "Item_" + t.replace(" ", "")
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Sfx.install_button_sounds()
	_refit()


func set_sub(t: String) -> void:
	sub = t
	_refit()


func light(on: bool) -> void:
	super(on)
	var to := 1.0 if on else 0.0
	if UIStyle.reduce_motion or not is_inside_tree():
		_set_wash(to)
		return
	# The full sweep takes WASH_GROW; a reversal midway takes its share of it.
	_wash_tw = UIStyle.ease_to(self, _wash_tw, _set_wash, _wash_k, to,
		UIStyle.dur(maxf(WASH_GROW * absf(to - _wash_k), 0.01)), Tween.TRANS_CUBIC, Tween.EASE_OUT)


func _set_wash(k: float) -> void:
	_wash_k = k
	queue_redraw()


## The wash's drawn width as a share of the item (1 while active).
func wash_width_k() -> float:
	return 1.0 if active else _wash_k


func _refit() -> void:
	var h := PAD_Y * 2.0 + Gilt.heading_font(TITLE_TRACK).get_height(title_px)
	if sub != "":
		h += 2.0 + Gilt.label_font(1.0).get_height(SUB_PX)
	custom_minimum_size = Vector2(240, ceilf(h))
	update_minimum_size()
	queue_redraw()


func _draw() -> void:
	var hf := Gilt.heading_font(TITLE_TRACK)
	var y := PAD_Y + hf.get_ascent(title_px)
	if muted:
		GiltDraw.text(self, hf, Vector2(PAD_LEFT, y), title, title_px, Gilt.MUTED.lerp(Gilt.GOLD_L, hover_k), 0.5)
		return
	_draw_wash(size.x * wash_width_k(), 1.0 if active else 0.7)
	var k := maxf(hover_k * 0.7, 1.0 if active else 0.0)
	if k > 0.0:
		GiltDraw.vline(self, Vector2(1, 0), Vector2(1, size.y), Color(WASH, 0.67 * k), Color(WASH, 0.67 * k), 2.0)
	var col := Gilt.IVORY.lerp(Gilt.GOLD_L, maxf(hover_k, 1.0 if active else 0.0))
	if disabled:
		col = Gilt.DIM
	GiltDraw.text(self, hf, Vector2(PAD_LEFT, y), title, title_px, col, 0.5)
	if sub != "":
		var lf := Gilt.label_font(1.0)
		var sy := y + hf.get_descent(title_px) + 2.0 + lf.get_ascent(SUB_PX)
		draw_string(lf, Vector2(PAD_LEFT, sy), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_PX, Gilt.MUTED if not disabled else Gilt.DIM)


## The gold wash at `strength`, fading to the right and shown from the left edge up to `w`, its leading edge feathered.
func _draw_wash(w: float, strength: float) -> void:
	if w <= 0.5:
		return
	var c0 := Color(WASH, 0.15 * strength)
	var c1 := Color(WASH, 0.0)
	if w >= size.x - 0.5:
		GiltDraw.wash(self, Rect2(0, 0, w, size.y), c0, c1)
		return
	var fx := maxf(0.0, w - WASH_FEATHER)
	var cf := Color(c0, c0.a * (1.0 - fx / size.x))
	if fx > 0.0:
		GiltDraw.wash(self, Rect2(0, 0, fx, size.y), c0, cf)
	GiltDraw.wash(self, Rect2(fx, 0, w - fx, size.y), cf, c1)
