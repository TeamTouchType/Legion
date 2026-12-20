class_name RunBar
extends RefCounted
## The figures of a campaign run in a page's top bar: its HP and gold (Stat) and the floors passed (FloorTrack). The map, the
## rest site and the run's draft and rewards pages show them.

## The boss's mark at the track's end.
const BOSS_ICON := 20.0


## An icon and its number, no pill and no unit: the heart and the coin say it. `unit` names it (StatHP, StatGold); `tip` is
## its tooltip.
class Stat extends HBoxContainer:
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


## A diamond per floor, the current one larger, the floors passed gold, the rest dim; the boss's skull and crossbones at the
## end.
class FloorTrack extends Control:
	var floors := 12
	var at := 0

	## The track for `n` floors standing on floor `current` (0: before the first), sized to hold its pill, with its tooltip.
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
		return Vector2(ceilf(w + 17.0 * 2.0 + RunBar.BOSS_ICON), 28.0)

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
		var mark := RunBar.BOSS_ICON
		GiltDraw.box(self, Rect2(Vector2(x - 17.0, y - 13.0), Vector2(w + 17.0 + mark - 2.0, 26.0)), Color("100d0bdd"),
			Color("c9a15e66"), 13.0)
		for i in floors:
			var f := i + 1
			var big := f == at
			var px := 11.0 if big else 7.0
			GiltDraw.diamond(self, Vector2(x + step * i + 4.0, y), px, -1.0, 1.0 if f <= at else 0.35)
		var ic := Gilt.icon(String(RoomBadge.KIND_ICON["boss"]))
		if ic != null:
			draw_texture_rect(ic, Rect2(Vector2(x + step * floors + 1.0, y - mark / 2.0), Vector2(mark, mark)), false,
				RoomBadge.KIND_COL["boss"])
