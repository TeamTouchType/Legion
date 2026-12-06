class_name GiltLessonList
extends VBoxContainer
## Play > Tutorial in the Gilt style: one row per lesson in play order. A row is a dark well with a
## thin gold line: the lesson's number in a gold-ringed medallion, its name in Cinzel and its first
## "what you learn" line in italic. A finished lesson wears the gold check badge; the recommended one
## (the first not finished) is lit like a chosen segment with a play mark. Clicking a row starts it.

const ROW_H := 62.0
const MEDAL := 34.0

## The rows in lesson order.
var rows: Array[Row] = []


## `on_pick(index)` starts lesson `index`.
func _init(on_pick: Callable) -> void:
	name = "Lessons"
	add_theme_constant_override("separation", 8)
	var ls := TutorialLessons.all()
	var next := TutorialProgress.recommended(ls)
	for i in ls.size():
		var l: Dictionary = ls[i]
		var row := Row.new(i, l, TutorialProgress.is_done(String(l.get("id", ""))), i == next)
		row.pressed.connect(on_pick.bind(i))
		add_child(row)
		rows.append(row)


## One lesson row (a BaseButton; keyboard and gamepad can reach it).
class Row extends BaseButton:
	var index := 0
	var done := false
	var recommended := false
	var title := ""
	var sub := ""
	var _hover := 0.0
	var _tw: Tween

	func _init(i: int, lesson: Dictionary, is_done: bool, is_next: bool) -> void:
		index = i
		done = is_done
		recommended = is_next
		name = "Lesson%d" % (i + 1)
		title = TutorialMenu.lesson_name(String(lesson.get("title", "")))
		sub = TutorialMenu.subtitle(lesson)
		custom_minimum_size = Vector2(0, ROW_H)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta(Sfx.FAMILY_META, "secondary")
		mouse_entered.connect(func(): _anim(1.0))
		mouse_exited.connect(func(): _anim(0.0))
		focus_entered.connect(func(): _anim(1.0))
		focus_exited.connect(func(): _anim(0.0))

	func _anim(to: float) -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		_tw = create_tween()
		_tw.tween_method(func(k): _hover = k; queue_redraw(), _hover, to, UIStyle.dur(0.14))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if recommended:
			GiltDraw.shadow(self, r, Color(0.831, 0.686, 0.416, 0.22), 12.0, 0.0, 3.0)
			GiltDraw.box(self, r, Color("1c150d"), Color.TRANSPARENT, 3.0)
			var c0 := Color(0.831, 0.686, 0.416, 0.16)
			var c1 := Color(0.831, 0.686, 0.416, 0.04)
			draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]),
				PackedColorArray([c0, c1, c1, c0]))
			GiltDraw.box(self, r, Color.TRANSPARENT, Color(Gilt.GOLD_HI, 0.9), 3.0)
		else:
			GiltDraw.box(self, r, Gilt.INK_SOFT, Color.TRANSPARENT, 3.0)
			if _hover > 0.0:
				var c0 := Color(0.831, 0.686, 0.416, 0.1 * _hover)
				draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]),
					PackedColorArray([c0, Color(c0, 0.0), Color(c0, 0.0), c0]))
			GiltDraw.box(self, r, Color.TRANSPARENT, Gilt.LINE_SOFT.lerp(Color(Gilt.GOLD_HI, 0.8), _hover), 3.0)
		# Medallion with the lesson number.
		var c := Vector2(16.0 + MEDAL / 2.0, size.y / 2.0)
		draw_circle(c, MEDAL / 2.0, Color("0d0b0a"))
		var ring := Gilt.GOLD if (done or recommended) else Gilt.GOLD_D
		draw_arc(c, MEDAL / 2.0 - 0.75, 0.0, TAU, 48, ring, 1.5, true)
		draw_arc(c, MEDAL / 2.0 - 5.0, 0.0, TAU, 48, Color(Gilt.GOLD, 0.16), 1.0, true)
		var nf := Gilt.heading_font(0.0, 700)
		GiltDraw.text_centered(self, nf, Rect2(c - Vector2(MEDAL, MEDAL) / 2.0 + Vector2(0, 1), Vector2(MEDAL, MEDAL)), str(index + 1), 15,
			Gilt.GOLD_L if (done or recommended) else Gilt.MUTED, 0.0)
		# Name and the first thing it teaches.
		var x := 16.0 + MEDAL + 16.0
		var right_w := 56.0
		var hf := Gilt.heading_font(1.0)
		var lf := Gilt.label_font(0.5)
		var th := hf.get_height(16)
		var y := (size.y - th - 2.0 - lf.get_height(13)) / 2.0
		var col := Gilt.GOLD_L if recommended else Gilt.IVORY.lerp(Gilt.GOLD_L, _hover)
		GiltDraw.text(self, hf, Vector2(x, y + hf.get_ascent(16)), title, 16, col, 0.6, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - right_w)
		draw_string(lf, Vector2(x, y + th + 2.0 + lf.get_ascent(13)), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - right_w, 13, Gilt.MUTED)
		# State: finished = the check badge; recommended = a play mark.
		var sc := Vector2(size.x - 30.0, size.y / 2.0)
		if done:
			CustomisationPanel.draw_check_badge(self, sc, 24.0)
		elif recommended:
			var ic := Gilt.icon("play")
			if ic != null:
				draw_texture_rect(ic, Rect2(sc - Vector2(9, 9), Vector2(18, 18)), false, Gilt.GOLD_L)
		if has_focus():
			GiltDraw.box(self, r.grow(2.0), Color.TRANSPARENT, Color(Gilt.GOLD_L, 0.7), 4.0)
