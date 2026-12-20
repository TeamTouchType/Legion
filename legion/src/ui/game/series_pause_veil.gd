class_name SeriesPauseVeil
extends RefCounted
## The veil over the match while a network series is paused: who is gone, how long the wait has been (counting up), the
## host's Claim button and the way out. Nothing turns or counts when nobody can come back. It is built when what it
## offers changes; a new message or a claim counting down changes its words in place, so a button under the pointer
## keeps its hover.

const W := 460.0
## The panel's side padding (px).
const PAD := 32.0
## The Claim button's width, whatever it says (px).
const CLAIM_W := 300.0

## The host screen this component works on.
var gs: GameScreen
## Full-window dim, shown while the match is paused.
var dim: ColorRect
## The panel with the pause message, and its content.
var panel: GiltPanel
var box: VBoxContainer
## When the current pause began (ms): the "Waiting m:ss" count.
var _paused_at: int = 0
## What the built panel offers (0: nothing built).
var _built: int = 0
var _message: Label
var _claim: GiltButton


func _init(screen: GameScreen) -> void:
	gs = screen


## Builds the hidden veil.
func build() -> void:
	dim = ColorRect.new()
	dim.name = "PauseDim"
	dim.color = Gilt.DIM_SCRIM
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.visible = false
	# Above the series screens; below the in-game menu so Menu still works while paused.
	dim.z_index = UiLayers.PAUSE
	EnterKey.scope(dim)   # Enter claims the game once the host may
	gs.add_child(dim)
	panel = GiltPanel.new(Vector4(PAD, 28, PAD, 28))
	GiltPanel.modal_style(panel)
	panel.name = "PausePanel"
	panel.custom_minimum_size = Vector2(W, 0)
	dim.add_child(panel)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	# Refitted whenever its content settles, not once: a height measured before the text wrapped must never stay.
	panel.minimum_size_changed.connect(layout)


## True while the veil covers the match.
func is_open() -> bool:
	return dim.visible


## Fills the window, the panel centred at its content's height.
func layout() -> void:
	dim.position = Vector2.ZERO
	dim.size = gs.size
	panel.size = Vector2(W, panel.get_combined_minimum_size().y)
	panel.position = ((dim.size - panel.size) / 2.0).round()


## Shows the veil for the current view, or hides it (a series that is over cannot be paused).
func render() -> void:
	var net: Dictionary = gs.view.get("net", {})
	var paused: bool = net.get("paused", false) and String(gs.view.get("stage", "")) != Series.STAGE_OVER
	var opening := paused and not dim.visible
	dim.visible = paused
	if not paused:
		_built = 0
		GameUi.clear(box)
		return
	if opening:
		_paused_at = Time.get_ticks_msec()
		if not UIStyle.reduce_motion:
			panel.modulate.a = 0.0
			panel.create_tween().tween_property(panel, "modulate:a", 1.0, UIStyle.dur(0.18))
	# Nobody can come back: the host is gone, or the series was saved and closed.
	var over := bool(net.get("host_gone", false)) or bool(net.get("suspended", false))
	var saved := bool(net.get("opponent_saved", false))
	var can_save := saved and bool(gs.view.get("at_checkpoint", false))
	var claim_in := int(net.get("claim_in", -1)) if net.get("is_host", false) and gs.view.get("stage", "") == Series.STAGE_GAME else -1
	var offers := hash([over, saved, can_save, claim_in >= 0])
	if offers != _built:
		_built = offers
		GameUi.clear(box)
		_build_panel(over, saved, can_save, claim_in >= 0)
	_message.text = net["message"] if net.get("message", "") != "" else "Waiting for the connection to be restored."
	if _claim != null:
		_claim.text = "Claim this game" if claim_in == 0 else "Claim in %d s" % claim_in
		_claim.custom_minimum_size.x = CLAIM_W   # after the text, which sizes the button to itself
		_claim.disabled = claim_in > 0
	layout()


func _build_panel(over: bool, saved: bool, can_save: bool, claimable: bool) -> void:
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 16)
	box.add_child(head_row)
	if not over:
		var runes := PauseRunes.new()
		runes.name = "PauseRunes"
		head_row.add_child(runes)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(head)
	head.add_child(Gilt.eyebrow("NETWORK", 13, Gilt.GOLD, 4.0))
	head.add_child(Gilt.heading("Host left" if over else "Opponent left" if saved else "Match paused", 26, Gilt.IVORY, 3.0))
	box.add_child(GiltRule.new(true, true))
	_message = Gilt.body("", 16, Gilt.PARCH, true)
	# Wrapped at the panel's width from the start: measured with no width the text stands one word to a line and the
	# panel grows past the window, its button out of reach.
	_message.custom_minimum_size.x = W - PAD * 2.0
	_message.size.x = _message.custom_minimum_size.x
	box.add_child(_message)
	_claim = null
	if claimable:
		_claim = GiltButton.new("", "primary")
		_claim.name = "ClaimGame"
		EnterKey.flag(_claim)
		_claim.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_claim.pressed.connect(func(): gs.send({"t": "claim_game"}))
		box.add_child(_claim)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 16)
	box.add_child(foot)
	if over:
		foot.alignment = BoxContainer.ALIGNMENT_CENTER
	else:
		var since := Elapsed.new(_paused_at)
		since.name = "PauseElapsed"
		since.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		since.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(since)
	var leave := GiltButton.new("Main menu" if over else "Save and leave" if can_save else "Leave match",
		"primary" if over or can_save else "secondary", "log-out")
	leave.name = "LeaveMatch"
	if over:
		leave.pressed.connect(gs.leave.leave_now)   # nothing left to save or forfeit on this side
	elif can_save:
		leave.pressed.connect(gs.leave.save_and_leave)
	else:
		leave.pressed.connect(func(): gs.leave.ask(false))
	foot.add_child(leave)


## "Waiting m:ss" since the pause began, counting up once a second.
class Elapsed extends Label:
	var start_ms := 0

	func _init(from_ms: int) -> void:
		start_ms = from_ms
		add_theme_font_override("font", Gilt.label_font(1.0))
		add_theme_font_size_override("font_size", 15)
		add_theme_color_override("font_color", Gilt.MUTED)
		_tick()

	func _process(_d: float) -> void:
		_tick()

	func _tick() -> void:
		var s := maxi(0, int((Time.get_ticks_msec() - start_ms) / 1000.0))
		var t := "Waiting %d:%02d" % [int(s / 60.0), s % 60]
		if t != text:
			text = t


## A small gold ring of marks turning once every PERIOD seconds beside the pause title; still
## under reduce motion.
class PauseRunes extends Control:
	const PERIOD := 3.0
	const MARKS := 12

	func _init() -> void:
		custom_minimum_size = Vector2(44, 44)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		if not UIStyle.reduce_motion and is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 2.0
		var turn := 0.0 if UIStyle.reduce_motion else fposmod(float(Time.get_ticks_msec()) / 1000.0 / PERIOD, 1.0) * TAU
		draw_circle(c, r, Color(0.043, 0.035, 0.031, 0.9), true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 48, Color(Gilt.GOLD, 0.8), 1.5, true)
		draw_arc(c, r - 7.0, 0.0, TAU, 48, Color(Gilt.GOLD, 0.2), 1.0, true)
		for i in MARKS:
			var a := turn + TAU * float(i) / MARKS
			var d := Vector2(cos(a), sin(a))
			var lit := 0.25 + 0.75 * (float(i) / MARKS)
			draw_line(c + d * (r - 5.5), c + d * (r - 2.0), Color(Gilt.GOLD_L, lit), 1.6, true)
		GiltDraw.diamond(self, c, 9.0)
