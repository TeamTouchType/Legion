class_name MasteryTrack
extends Control
## The CARD MASTERY tier track of the Customise Card screen (design card-customisation.png "Tier Track"; owner,
## 10 Dec 2026 evening, design/card-collection.md): six nodes evenly spaced along a thin track. A reached tier is a
## gold ring holding its reward's icon with a green tick badge; the next tier to reach is larger, ringed in pale gold
## with a soft glow; the tiers after it are dim with a lock badge. The gold fill runs from the first node to the next
## tier's (to the last when every tier is reached). Under each node: "TIER n" and the reward's name. Tier 5's reward
## (the Summon animation) is a placeholder that grants nothing yet: its caption reads "TIER 5 · SOON" (owner: "leave it
## placeholder in the game but the reward gives you nothing").
##
## play_fill() grows the fill from the first node as the screen opens, each reached node popping as the fill passes it.
## Display only: it reads CardCollection.mastery() / tiers() and changes nothing.

## The track's height in the panel (design 130), the node sizes and the label block.
const H := 130.0
const NODE := 58.0
const NODE_CURRENT := 70.0
const LINE_Y := 35.0
const LABEL_TOP := 80.0
const LABEL_W := 130.0
## The reward icons (Lucide), by reward key.
const ICONS := {"border_bronze": "square", "icon": "user", "border_silver": "square", "border_gold": "square",
	"summon_anim": "sparkles", "border_elemental": "flame"}
## The reward that is a placeholder for now (shown, reached, grants nothing).
const PLACEHOLDER := "summon_anim"

var card_id := -1
## Tier definitions (CardCollection.tiers()) and the card's reached tier.
var defs: Array = []
var tier := 0
## Fill 0..1 of the whole track (animated by play_fill), and its target.
var fill_k := 0.0:
	set(v):
		fill_k = v
		_update_lit()
		queue_redraw()
var target_k := 0.0
## Per node: 0..1 pop progress (1 = just lit).
var _pop: Array = []
var _lit: Array = []
var _labels: Array = []
var _t := 0.0
var _tw: Tween


func _init() -> void:
	name = "MasteryTrack"
	custom_minimum_size = Vector2(0, H)
	mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(_place_labels)


## Shows card `id`'s mastery (CardCollection). The fill shows at once at its target (play_fill animates it).
func setup(id: int) -> void:
	card_id = id
	defs = CardCollection.tiers()
	tier = CardCollection.tier(id)
	target_k = _target()
	_pop.clear()
	_lit.clear()
	for c in _labels:
		(c as Node).queue_free()
	_labels.clear()
	for i in defs.size():
		_pop.append(0.0)
		_lit.append(false)
		var box := VBoxContainer.new()
		box.name = "Tier%dLabel" % (i + 1)
		box.add_theme_constant_override("separation", 2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var reward := String(defs[i]["reward"])
		var cap := "TIER %d" % (i + 1)
		if reward == PLACEHOLDER:
			cap += "  ·  SOON"
		var e := Gilt.eyebrow(cap, 11, Gilt.GOLD_L if i == tier else Gilt.GOLD, 2.5)
		e.name = "Caption"
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(e)
		var n := Gilt.heading(String(defs[i]["label"]), 14, Gilt.IVORY if i <= tier else Gilt.MUTED, 0.5, false, 700)
		n.name = "Reward"
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.custom_minimum_size.x = LABEL_W
		box.add_child(n)
		add_child(box)
		_labels.append(box)
	fill_k = target_k
	for i in _pop.size():
		_pop[i] = 0.0   # shown at rest: no node pops until play_fill()
	_place_labels()
	set_process(true)


## The fill's resting point: the next tier's node (the last node once every tier is reached).
func _target() -> float:
	var n := defs.size()
	if n <= 1:
		return 1.0
	return float(mini(tier, n - 1)) / float(n - 1)


## Index of the tier to reach next (== defs.size() when all are reached).
func current_index() -> int:
	return tier


## The state of node `i`: "done", "current" or "locked".
func node_state(i: int) -> String:
	if i < tier:
		return "done"
	if i == tier:
		return "current"
	return "locked"


## Grows the fill from the first node to its target after `delay` s (each reached node pops as it lights). Instant
## under Reduce motion.
func play_fill(delay: float = 0.0) -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	if UIStyle.reduce_motion or target_k <= 0.0:
		fill_k = target_k
		return
	for i in _lit.size():
		_lit[i] = false
	fill_k = 0.0
	_tw = create_tween()
	if delay > 0.0:
		_tw.tween_interval(delay)
	_tw.tween_property(self, "fill_k", target_k, UIStyle.dur(0.35 + 0.12 * tier)).set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_IN_OUT)


## Centre of node `i` (local px).
func node_center(i: int) -> Vector2:
	var n := maxi(1, defs.size())
	var step := size.x / float(n)
	return Vector2(step * (float(i) + 0.5), LINE_Y)


func _update_lit() -> void:
	var n := defs.size()
	for i in n:
		var at := float(i) / float(maxi(1, n - 1))
		var on := i < tier and fill_k + 0.0001 >= at
		if on and not _lit[i]:
			_pop[i] = 1.0
		_lit[i] = on


func _place_labels() -> void:
	for i in _labels.size():
		var b: Control = _labels[i]
		var c := node_center(i)
		b.size = Vector2(LABEL_W, 0)
		b.position = Vector2(c.x - LABEL_W / 2.0, LABEL_TOP)
	queue_redraw()


func _process(dt: float) -> void:
	_t += dt
	var any := false
	for i in _pop.size():
		if _pop[i] > 0.0:
			_pop[i] = maxf(0.0, _pop[i] - dt / UIStyle.dur(0.35))
			any = true
	if any or not UIStyle.reduce_motion:
		queue_redraw()


func _get_tooltip(at: Vector2) -> String:
	for i in defs.size():
		if at.distance_to(node_center(i)) <= NODE_CURRENT / 2.0 + 4.0:
			var d: Dictionary = defs[i]
			var head := "Tier %d · %s" % [i + 1, String(d["label"])]
			if String(d["reward"]) == PLACEHOLDER:
				head += " (coming soon)"
			var needs := CustomiseParts.tier_needs_text(d)
			return head + ("\n" + needs if needs != "" else "")
	return ""


func _draw() -> void:
	var n := defs.size()
	if n == 0:
		return
	var a := node_center(0)
	var b := node_center(n - 1)
	# The track and its fill.
	GiltDraw.box(self, Rect2(a.x, LINE_Y - 1.5, b.x - a.x, 3.0), Color("2a221a"), Color.TRANSPARENT, 1.5)
	var fx := lerpf(a.x, b.x, fill_k)
	if fx > a.x + 0.5:
		var fr := Rect2(a.x, LINE_Y - 1.5, fx - a.x, 3.0)
		GiltDraw.shadow(self, fr, Color(0.941, 0.753, 0.416, 0.55), 6.0, 0.0, 1.5)
		draw_polygon(PackedVector2Array([fr.position, Vector2(fr.end.x, fr.position.y), fr.end, Vector2(fr.position.x, fr.end.y)]),
			PackedColorArray([Gilt.GOLD_GRAD[0], Gilt.GOLD_GRAD[0], Gilt.GOLD_GRAD[2], Gilt.GOLD_GRAD[2]]))
	for i in n:
		_draw_node(i)


func _draw_node(i: int) -> void:
	var c := node_center(i)
	var st := node_state(i)
	var reward := String(defs[i]["reward"])
	var tint: Color = CustomiseParts.elemental_color(card_id) if reward == "border_elemental" \
		else CustomiseParts.REWARD_TINT.get(reward, Gilt.GOLD_L)
	var lit: bool = _lit[i] if i < _lit.size() else false
	var pop: float = _pop[i] if i < _pop.size() else 0.0
	if st == "current":
		var br := 0.5 + 0.5 * sin(_t * 2.2) if not UIStyle.reduce_motion else 1.0
		var r := NODE_CURRENT / 2.0
		var glow := Color(0.941, 0.753, 0.416, 0.18 + 0.12 * br)
		for k in 4:
			draw_circle(c, r + 6.0 + k * 5.0, Color(glow, glow.a * (1.0 - k * 0.24)))
		draw_circle(c, r, Color("17110c"))
		draw_arc(c, r - 1.0, 0.0, TAU, 64, Gilt.GOLD_L, 2.0, true)
		_icon(ICONS.get(reward, "square"), c, 26.0, tint)
		return
	var r2 := NODE / 2.0 * (1.0 + 0.14 * sin(pop * PI))
	if st == "done" and lit:
		draw_circle(c, r2, Color("15100c"))
		_ring(c, r2 - 1.0, 1.6, 1.0)
		_icon(ICONS.get(reward, "square"), c, 22.0, tint)
		_badge(c, true)
		if pop > 0.0:
			draw_arc(c, r2 + 4.0 + 10.0 * (1.0 - pop), 0.0, TAU, 48, Color(Gilt.GOLD_L, pop * 0.8), 2.0, true)
	else:
		# Locked (or a reached node the opening fill has not passed yet).
		var a := 0.55
		draw_circle(c, r2, Color(0.082, 0.063, 0.047, a + 0.3))
		draw_arc(c, r2 - 1.0, 0.0, TAU, 48, Color(Gilt.LINE, 0.7), 1.2, true)
		_icon(ICONS.get(reward, "square"), c, 20.0, Color(tint.lerp(Gilt.MUTED, 0.55), a))
		if st == "locked":
			_badge(c, false, a)


func _ring(c: Vector2, r: float, w: float, a: float) -> void:
	# A gold ring lit from the top (light gold above, darker below).
	var seg := 48
	for k in seg:
		var a0 := TAU * float(k) / float(seg)
		var a1 := TAU * float(k + 1) / float(seg)
		var t := (sin(a0 + PI / 2.0) + 1.0) / 2.0   # 0 at the top, 1 at the bottom
		var col := (Gilt.GOLD_GRAD[0] as Color).lerp(Gilt.GOLD_GRAD[2], t)
		col.a = a
		draw_arc(c, r, a0, a1 + 0.01, 2, col, w, true)


func _icon(nm: String, c: Vector2, px: float, col: Color) -> void:
	var ic := Gilt.icon(nm)
	if ic != null:
		draw_texture_rect(ic, Rect2(c - Vector2(px, px) / 2.0, Vector2(px, px)), false, col)


## The small badge at the node's lower right: a green tick (reached) or a lock (locked).
func _badge(c: Vector2, done: bool, a: float = 1.0) -> void:
	var p := c + Vector2(NODE / 2.0 - 10.0 + 8.0, NODE / 2.0 - 10.0 + 8.0) * 0.82
	if done:
		draw_circle(p, 10.0, Color("2f5a2a"))
		draw_arc(p, 9.5, 0.0, TAU, 32, Color("7dc860"), 1.0, true)
		_icon("check", p, 12.0, Color("eaffdf"))
	else:
		draw_circle(p, 10.0, Color(Color("1a140e"), 0.95))
		draw_arc(p, 9.5, 0.0, TAU, 32, Color(Gilt.LINE, a + 0.2), 1.0, true)
		_icon("lock", p, 11.0, Color(Gilt.MUTED, a + 0.2))
