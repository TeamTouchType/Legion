class_name MasteryNotice
extends Control
## The card-mastery notice (owner, 10 Dec 2026, evening, design/card-collection.md): when a game is over and one of the
## player's cards reached a new mastery tier during it (MasteryWatch), a small plate slides in at the top right of the
## end screen (the series pages, the campaign's rewards, the post-game gem screen): the card's art in a frame of the
## reward's metal, "MASTERY · TIER 3", the card's name and "Silver border unlocked" (the Summon animation, a placeholder
## that grants nothing yet, reads "Summon animation · coming soon"), with the "mastery_tier" flourish and a burst of
## sparks. Several tier-ups queue and show one after another (each about HOLD_S); a click sends the shown one on its way
## at once. It never takes the game's input: the plate alone takes the click, the layer lets everything else through.
## The notice does not open the Customise screen: the end screens are mid-flow (gems to claim, the next game, the run).
## The layer lives under the window's root (above the screens, under the black fade), so a queue keeps playing when
## the player moves on (the post-game screen frees itself, the series closes) instead of being lost.
##
##   MasteryNotice.show_pending(self)   # any node in the tree; no-op when nothing was reached

## Seconds a notice stays (after its slide in), the slide in and out, and the gap before the next.
const HOLD_S := 3.4
const IN_S := 0.45
const OUT_S := 0.3
const GAP_S := 0.15
## The plate: size, distance from the window's right edge and top (under the top bars).
const PLATE := Vector2(400, 92)
const MARGIN := Vector2(40, 96)
## The slide-in distance.
const SLIDE_PX := 70.0
## Above the post-game gem screen (UiLayers.POST_GAME) and the series pages.
const Z := UiLayers.POST_GAME + 1

## The open layer (one at a time; new notices join its queue).
static var _active: MasteryNotice = null
## show_pending() announces only when on: off in automated test runs (CardCollection on its TEST_PATH), where unrelated
## suites play games that raise tiers; the notice's own tests turn it on.
static var auto_show: bool = CardCollection.PATH != CardCollection.TEST_PATH

## Notices still to show: [{"id", "tier", "reward", "label"}]; the one showing.
var queue: Array = []
var showing: Dictionary = {}
## Every notice shown so far (tests, drivers).
var shown: Array = []
var plate: Plate
## Seconds before the first notice (the end screen's own entrance first).
var start_delay := 0.0
var _tw: Tween


## Shows the tier-ups MasteryWatch has not announced yet (queued after any notices already showing); `from` is any
## node in the scene tree (the end screen asking). Returns the layer, or null when there was nothing to show.
static func show_pending(from: Node, delay: float = 0.0) -> MasteryNotice:
	if from == null or not from.is_inside_tree() or not auto_show:
		return null
	return show_notices(from.get_tree().root, MasteryWatch.take(), delay)


## Shows `notices` (MasteryWatch.take() entries) on a layer under `host` (the root); joins the open layer when there is one.
static func show_notices(host: Node, notices: Array, delay: float = 0.0) -> MasteryNotice:
	if notices.is_empty() or host == null:
		return null
	if _active != null and is_instance_valid(_active) and _active.is_inside_tree() and not _active.is_queued_for_deletion():
		_active.queue.append_array(notices)
		return _active
	var n := MasteryNotice.new()
	n.queue = notices.duplicate()
	n.start_delay = delay
	host.add_child(n)
	_active = n
	return n


## The open layer, or null.
static func active() -> MasteryNotice:
	return _active if _active != null and is_instance_valid(_active) else null


## "Silver border unlocked" / "Player icon unlocked" / "Summon animation · coming soon" for notice `n`.
static func reward_line(n: Dictionary) -> String:
	if String(n.get("reward", "")) == MasteryTrack.PLACEHOLDER:
		return "%s · coming soon" % String(n.get("label", ""))
	return "%s unlocked" % String(n.get("label", ""))


func _init() -> void:
	name = "MasteryNotice"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = Z
	z_as_relative = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if start_delay > 0.0:
		_tw = create_tween()
		_tw.tween_interval(UIStyle.dur(start_delay))
		_tw.tween_callback(_next)
	else:
		_next()


func _exit_tree() -> void:
	if _active == self:
		_active = null


## Shows the next queued notice (frees the layer when none is left).
func _next() -> void:
	if plate != null and is_instance_valid(plate):
		plate.queue_free()
		plate = null
	if queue.is_empty():
		showing = {}
		queue_free()
		return
	showing = queue.pop_front()
	shown.append(showing)
	plate = Plate.new(showing)
	plate.dismissed.connect(_dismiss)
	add_child(plate)
	var rest := Vector2(size.x - MARGIN.x - PLATE.x, MARGIN.y)
	plate.position = rest
	Sfx.play("mastery_tier")
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween().set_parallel(true)
	plate.modulate.a = 0.0
	if UIStyle.reduce_motion:
		_tw.tween_property(plate, "modulate:a", 1.0, UIStyle.motion("reduced"))
	else:
		plate.position.x = rest.x + SLIDE_PX
		_tw.tween_property(plate, "position:x", rest.x, UIStyle.dur(IN_S)).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_tw.tween_property(plate, "modulate:a", 1.0, UIStyle.dur(IN_S * 0.6))
		_tw.tween_callback(plate.celebrate).set_delay(UIStyle.dur(IN_S * 0.5))
	_tw.chain().tween_interval(UIStyle.dur(HOLD_S))
	_tw.chain().tween_callback(_dismiss)


## Sends the shown notice away (its time is up, or a click) and brings the next.
func _dismiss() -> void:
	if plate == null or not is_instance_valid(plate) or plate.leaving:
		return
	plate.leaving = true
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween().set_parallel(true)
	if not UIStyle.reduce_motion:
		_tw.tween_property(plate, "position:x", plate.position.x + SLIDE_PX * 0.6, UIStyle.dur(OUT_S)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tw.tween_property(plate, "modulate:a", 0.0, UIStyle.dur(OUT_S))
	_tw.chain().tween_interval(UIStyle.dur(GAP_S))
	_tw.chain().tween_callback(_next)


## Skips the timing: the shown notice leaves and the next comes (tests, drivers).
func advance() -> void:
	_dismiss()


## One notice: a dark Gilt plate with a gold line, the card's art framed in the reward's metal on the left, and the
## eyebrow, the card's name and the reward line on the right; a light sweeps across it as it arrives, with sparks.
class Plate extends Control:
	signal dismissed

	var notice: Dictionary
	var art: Texture2D
	var tint := Gilt.GOLD_L
	var leaving := false
	var _sweep := -1.0
	var _sparks: CustomiseParts.Sparkles
	var _hover := false

	func _init(n: Dictionary) -> void:
		notice = n
		name = "Plate"
		size = MasteryNotice.PLATE
		custom_minimum_size = size
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var id := int(n.get("id", -1))
		art = CardArt.texture_for({"id": id})
		var reward := String(n.get("reward", ""))
		if reward == "border_elemental":
			tint = CustomiseParts.elemental_color(id)
		elif reward.begins_with("border_") and CustomiseParts.METAL.has(reward.substr(7)):
			tint = CustomiseParts.METAL[reward.substr(7)][1]
		else:
			tint = CustomiseParts.REWARD_TINT.get(reward, Gilt.GOLD_L)
		var col := VBoxContainer.new()
		col.name = "Text"
		col.add_theme_constant_override("separation", 1)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.position = Vector2(84, 0)
		col.size = Vector2(size.x - 84 - 16, size.y)
		add_child(col)
		var e := Gilt.eyebrow("MASTERY  ·  TIER %d" % int(n.get("tier", 0)), 12, Gilt.GOLD, 3.0)
		e.name = "Eyebrow"
		col.add_child(e)
		var nm := Gilt.heading(String(CardDB.get_def(id).get("name", "")) if CardDB.has(id) else "", 17, Gilt.IVORY, 1.0)
		nm.name = "CardName"
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.custom_minimum_size.x = col.size.x
		col.add_child(nm)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(row)
		var ic := Gilt.icon_rect(String(MasteryTrack.ICONS.get(reward, "award")), 14.0, tint)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
		var rl := Gilt.body(MasteryNotice.reward_line(n), 15, Gilt.GOLD_L)
		rl.name = "Reward"
		row.add_child(rl)
		_sparks = CustomiseParts.Sparkles.new()
		_sparks.size = size
		add_child(_sparks)
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	## The arrival beat: a light sweeps across the plate and sparks burst from the card.
	func celebrate() -> void:
		_sparks.burst(Vector2(42, size.y / 2.0), 12, 54.0, tint)
		var tw := create_tween()
		tw.tween_method(func(k: float): _sweep = k; queue_redraw(), 0.0, 1.0, UIStyle.dur(0.7)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func(): _sweep = -1.0; queue_redraw())

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			dismissed.emit()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		GiltDraw.shadow(self, r, Color(0, 0, 0, 0.75), 24.0, 10.0, 4.0)
		GiltDraw.shadow(self, r, Color(tint, 0.22 if not _hover else 0.34), 16.0, 0.0, 4.0)
		GiltDraw.panel(self, r, Color(0.063, 0.051, 0.043, 0.96), 0.14, Gilt.GOLD if not _hover else Gilt.GOLD_L, 4.0)
		# A warm wash from the left.
		var c0 := Color(tint, 0.12)
		var c1 := Color(tint, 0.0)
		draw_polygon(PackedVector2Array([Vector2(1, 1), Vector2(size.x * 0.6, 1), Vector2(size.x * 0.6, size.y - 1), Vector2(1, size.y - 1)]),
			PackedColorArray([c0, c1, c1, c0]))
		GiltDraw.ornaments(self, r, 8.0, true, false)
		# The card's art in a frame of the reward's colour.
		var ar := Rect2(16, (size.y - 66.0) / 2.0, 50, 66)
		if art != null:
			GiltDraw.tex_cover(self, art, ar.grow(-2.0), Color.WHITE, Vector2(0.5, 0.3))
		GiltDraw.box(self, ar, Color.TRANSPARENT, tint, 3.0, 2.0)
		GiltDraw.box(self, ar.grow(-3.0), Color.TRANSPARENT, Color(0, 0, 0, 0.5), 2.0, 1.0)
		if _sweep >= 0.0:
			# A soft band of light crossing the plate.
			var x := lerpf(-80.0, size.x + 80.0, _sweep)
			var w := 70.0
			var a := 0.16 * sin(_sweep * PI)
			draw_polygon(PackedVector2Array([Vector2(x - w, 1), Vector2(x, 1), Vector2(x - 24, size.y - 1), Vector2(x - w - 24, size.y - 1)]),
				PackedColorArray([Color(1, 0.95, 0.8, 0.0), Color(1, 0.95, 0.8, a), Color(1, 0.95, 0.8, a), Color(1, 0.95, 0.8, 0.0)]))
