class_name SettingsForm
extends HBoxContainer
## The one settings form of the game (settings.png, Gilt redesign 5 Dec 2026): the main menu's Options >
## Settings panel and the in-game settings are both built here, so they match. Two columns 44 px apart:
##   Display    display mode and anti-aliasing (GiltSelect, 210 x 40)
##   Sound      music and sound effects: a GiltSlider, the value in Cinzel and a speaker icon that
##              mutes (struck speaker while muted); then "Mute when the game is in the background"
##   Interface  reduced motion, fast animations, the custom cursor
##   Keys       Cancel and Accept, two key caps each (owner, 18 Dec 2026, #9; KeyBinds, KeyCap)
##   Gameplay   sharing the anonymous statistics with its info icon (the privacy note in the icon's tooltip)
## Owner ruling (5 Dec): only settings that exist are shown (no resolution, turn timer, card text size).
## Values are read from and written through UIStyle, Music, Sfx, CursorSkin, KeyBinds and Telemetry; nothing else
## is kept. `reset_defaults()` puts every option back to its default (DEFAULTS, from each system's
## own constants), except the statistics-sharing consent, which only the player changes.
##
##     var form := SettingsForm.new(func(on): screen.fx.finish_all())   # in game
##     panel.body.add_child(form)

## Column gap, row pitch and gaps (settings.png).
const COL_GAP := 44
const ROW_H := 40.0
const ROW_GAP := 14
const SECTION_GAP := 8
const SELECT := Vector2(210, 40)
const SLIDER_W := 170.0
const SPEAKER_PX := 16.0
const FONT := 16
## Gap between an action's two key caps.
const CAP_GAP := 10
## Volume steps that play a tick while dragging (10%).
const TICK_STEP := 0.1
## The default of every option the form resets (Defaults button). "share" is deliberately absent: a reset never turns statistics sharing back on.
const DEFAULTS := {
	"window_mode": UIStyle.DEFAULT_WINDOW_MODE, "aa": UIStyle.DEFAULT_AA,
	"music": Music.DEFAULT_VOLUME, "music_mute": false, "sfx": Sfx.DEFAULT_VOLUME, "sfx_mute": false,
	"mute_unfocused": false, "reduce_motion": false, "fast_anim": false, "custom_cursor": true,
}

## The controls by key (window_mode, aa, music, music_mute, sfx, sfx_mute, mute_unfocused,
## reduce_motion, fast_anim, custom_cursor, key_cancel_0, key_cancel_1, key_accept_0, key_accept_1, share, share_info), for drivers and tests.
var controls: Dictionary = {}
## The two columns.
var left: VBoxContainer
var right: VBoxContainer

var _on_reduce_motion: Callable
var _values: Dictionary = {}


## `on_reduce_motion(on)` runs after the reduced-motion option is saved (the game screen settles its
## effects).
func _init(on_reduce_motion: Callable = Callable()) -> void:
	name = "SettingsForm"
	_on_reduce_motion = on_reduce_motion
	UIStyle.load_settings()
	Sfx.load_settings()
	add_theme_constant_override("separation", COL_GAP)
	left = _column("Left")
	right = _column("Right")
	# Display
	_section(left, "Display")
	var wm := _select(UIStyle.WINDOW_MODES, func(e): return e[0] == UIStyle.window_mode)
	wm.item_selected.connect(func(i): UIStyle.set_window_mode(UIStyle.WINDOW_MODES[i][0]))
	_row(left, "Display mode", wm, "window_mode")
	var aa := _select(UIStyle.AA_LEVELS.map(func(e): return [e[0], aa_name(int(e[0]))]), func(e): return int(e[0]) == UIStyle.aa_level)
	aa.item_selected.connect(func(i): UIStyle.set_aa_level(int(UIStyle.AA_LEVELS[i][0])))
	_row(left, "Anti-aliasing", aa, "aa")
	_gap(left)
	# Sound
	_section(left, "Sound")
	_volume_row("Music", "music", Music.get_volume(), Music.is_muted(), Music.set_volume, Music.set_muted)
	_volume_row("Sound effects", "sfx", Sfx.get_volume(), Sfx.is_muted(), Sfx.set_volume, Sfx.set_muted)
	_toggle(left, "mute_unfocused", "Mute when the game is in the background", Sfx.mute_when_unfocused(),
		func(on): Sfx.set_mute_when_unfocused(on))
	# Interface
	_section(right, "Interface")
	# Short labels (owner, 9 Dec 2026, batch 4, design review m9: show, don't tell).
	_toggle(right, "reduce_motion", "Reduced motion", UIStyle.reduce_motion, func(on):
		UIStyle.set_reduce_motion(on)
		if _on_reduce_motion.is_valid():
			_on_reduce_motion.call(on))
	_toggle(right, "fast_anim", "Fast animations", UIStyle.fast_anim, func(on): UIStyle.set_fast_anim(on))
	_toggle(right, "custom_cursor", "Custom cursor", CursorSkin.is_enabled(),
		func(on): CursorSkin.set_enabled(on))   # L22
	_gap(right)
	# Keys (owner, 18 Dec 2026, #9)
	_section(right, "Keys")
	_key_row("Cancel", KeyBinds.CANCEL)
	_key_row("Accept", KeyBinds.ACCEPT)
	_gap(right)
	# Gameplay
	_section(right, "Gameplay")
	var share_row := HBoxContainer.new()
	share_row.name = "Row_share"
	share_row.add_theme_constant_override("separation", 10)
	right.add_child(share_row)
	var share := _toggle(share_row, "share", "Share anonymous gameplay statistics", Telemetry.share_enabled(),
		func(on): Telemetry.set_share_enabled(on))
	share.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var info := InfoDot.new(Telemetry.PRIVACY_NOTE)
	info.name = "ShareInfo"
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	share_row.add_child(info)
	controls["share_info"] = info


## The shown name of anti-aliasing level `n` (UIStyle.AA_LEVELS: MSAA samples, 0 = off).
static func aa_name(n: int) -> String:
	return "Off" if n <= 0 else "%d× MSAA" % n


## Width of the two-column form (the modal's content width).
static func form_width() -> float:
	return 848.0


func _column(n: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = n
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", ROW_GAP)
	add_child(v)
	return v


func _section(col: VBoxContainer, text: String) -> void:
	var s := GiltSection.new(text)
	s.name = "Section_" + text
	col.add_child(s)


func _gap(col: VBoxContainer) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(4, SECTION_GAP)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(g)


## A labelled row: the EB Garamond label at the left, the control at the right, 40 px tall.
func _row(col: VBoxContainer, text: String, ctl: Control, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Row_" + key
	row.custom_minimum_size = Vector2(0, ROW_H)
	row.add_theme_constant_override("separation", 12)
	var l := Gilt.body(text, FONT, Gilt.PARCH)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	ctl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ctl)
	controls[key] = ctl
	col.add_child(row)
	return row


func _select(items: Array, is_current: Callable) -> GiltSelect:
	var s := GiltSelect.new(SELECT.x, SELECT.y)
	for i in items.size():
		s.add_item(String(items[i][1]), i)
	for i in items.size():
		if is_current.call(items[i]):
			s.select(i)
	return s


func _volume_row(text: String, key: String, value: float, muted: bool, set_volume: Callable, set_muted: Callable) -> void:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", 12)
	var sl := GiltSlider.new(SLIDER_W)
	sl.name = "Slider"
	sl.step = 0.01
	sl.value = value
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.add_child(sl)
	var val := Gilt.heading(str(roundi(value * 100.0)), 14, Gilt.GOLD_L, 2.0, false)
	val.name = "Value"
	val.custom_minimum_size = Vector2(30, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.add_child(val)
	var last_tick := [int(floor(value / TICK_STEP + 0.001))]
	sl.value_changed.connect(func(v: float):
		set_volume.call(v)
		val.text = str(roundi(v * 100.0))
		var t := int(floor(v / TICK_STEP + 0.001))
		if t != last_tick[0]:
			last_tick[0] = t
			Sfx.slider_tick())   # L1: a bead click per step
	if key == "sfx":
		sl.drag_ended.connect(func(): Sfx.play("select"))
	var sp := SpeakerToggle.new(muted)
	sp.name = "Speaker"
	sp.tooltip_text = "Mute %s" % text.to_lower()
	sp.toggled.connect(func(on: bool):
		set_muted.call(on)
		Sfx.play("toggle_on" if on else "toggle_off"))
	sp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.add_child(sp)
	_row(left, text, cell, key)
	controls[key] = sl
	controls[key + "_value"] = val
	controls[key + "_mute"] = sp


## The row of `action`'s two key caps. A change redraws every cap (a key can move from one action to the other).
func _key_row(text: String, action: StringName) -> void:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", CAP_GAP)
	for i in KeyBinds.SLOTS:
		var cap := KeyCap.new(action, i)
		cap.changed.connect(_redraw_caps)
		cap.clashed.connect(func(k: int):
			for c in _caps():
				if c.key() == k:
					c.flash())
		cell.add_child(cap)
		controls["key_%s_%d" % [action, i]] = cap
	_row(right, text, cell, "key_" + action)


func _caps() -> Array:
	return controls.values().filter(func(c): return c is KeyCap)


func _redraw_caps() -> void:
	for c in _caps():
		(c as KeyCap).queue_redraw()


func _toggle(parent: Container, key: String, text: String, on: bool, toggled: Callable) -> GiltCheck:
	var cb := GiltCheck.new(text, on)
	cb.name = "Toggle_" + key
	cb.custom_minimum_size.y = 21.0   # settings.png: 35 px from toggle to toggle
	SettingsForm.toggle_sound(cb)
	cb.toggled.connect(toggled)
	parent.add_child(cb)
	controls[key] = cb
	return cb


## Gives a GiltCheck the toggle_on / toggle_off latch of the old check boxes (Sfx's button hook reads
## the BUTTON_META set here as the box changes).
static func toggle_sound(cb: BaseButton) -> void:
	cb.set_meta(Sfx.BUTTON_META, "toggle_on" if cb.button_pressed else "toggle_off")
	cb.toggled.connect(func(on: bool): cb.set_meta(Sfx.BUTTON_META, "toggle_on" if on else "toggle_off"))


## Puts every option back to its default (DEFAULTS), through the
## same setters the controls use. The statistics-sharing consent is left as it is.
func reset_defaults() -> void:
	var wm_i := UIStyle.WINDOW_MODES.map(func(e): return e[0]).find(DEFAULTS["window_mode"])
	if wm_i >= 0 and (controls["window_mode"] as GiltSelect).selected != wm_i:
		(controls["window_mode"] as GiltSelect).select(wm_i)
		UIStyle.set_window_mode(DEFAULTS["window_mode"])
	var aa_i := UIStyle.AA_LEVELS.map(func(e): return int(e[0])).find(int(DEFAULTS["aa"]))
	if aa_i >= 0 and (controls["aa"] as GiltSelect).selected != aa_i:
		(controls["aa"] as GiltSelect).select(aa_i)
		UIStyle.set_aa_level(int(DEFAULTS["aa"]))
	for k in ["music", "sfx"]:
		(controls[k] as Range).value = float(DEFAULTS[k])
		(controls[k + "_mute"] as BaseButton).button_pressed = bool(DEFAULTS[k + "_mute"])
	for k in ["mute_unfocused", "reduce_motion", "fast_anim", "custom_cursor"]:
		(controls[k] as BaseButton).button_pressed = bool(DEFAULTS[k])
	KeyBinds.reset()
	_redraw_caps()


## The house dropdown look for an OptionButton (kept for the card browser's filters).
static func style_dropdown(ob: OptionButton) -> void:
	var n := UIStyle.flat(UIStyle.PANEL_INK, Color(UIStyle.BRONZE, 0.9), 1, 6)
	var h := UIStyle.flat(UIStyle.PANEL_INK.lightened(0.04), Color(UIStyle.GOLD, 0.95), 1, 6)
	var p := UIStyle.flat(UIStyle.PANEL_INK.darkened(0.2), UIStyle.GOLD_HI, 1, 6)
	for sb in [n, h, p]:
		sb.content_margin_left = UIStyle.sp("md")
		sb.content_margin_right = UIStyle.sp("md")
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		sb.border_width_top = 1
	UIStyle.lift(n, UIStyle.DEPTH_RAISED)
	UIStyle.lift_style(h, Color(UIStyle.GOLD, 0.25), 6, 0)
	for st in ["normal", "focus"]:
		ob.add_theme_stylebox_override(st, n)
	ob.add_theme_stylebox_override("hover", h)
	ob.add_theme_stylebox_override("pressed", p)
	ob.add_theme_stylebox_override("hover_pressed", p)
	ob.add_theme_font_size_override("font_size", 15)
	ob.add_theme_color_override("font_color", UIStyle.TEXT)
	ob.add_theme_color_override("font_hover_color", UIStyle.GOLD_HI)
	ob.add_theme_color_override("font_pressed_color", UIStyle.GOLD_HI)
	ob.add_theme_color_override("font_focus_color", UIStyle.TEXT)


## The house dropdown look (style_dropdown) for any button that opens a list (the card browser's
## MultiFilter MenuButton).
static func style_dropdown_button(b: Button) -> void:
	var n := UIStyle.flat(UIStyle.PANEL_INK, Color(UIStyle.BRONZE, 0.9), 1, 6)
	var h := UIStyle.flat(UIStyle.PANEL_INK.lightened(0.04), Color(UIStyle.GOLD, 0.95), 1, 6)
	var p := UIStyle.flat(UIStyle.PANEL_INK.darkened(0.2), UIStyle.GOLD_HI, 1, 6)
	for sb in [n, h, p]:
		sb.content_margin_left = UIStyle.sp("md")
		sb.content_margin_right = UIStyle.sp("md")
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		sb.border_width_top = 1
	UIStyle.lift(n, UIStyle.DEPTH_RAISED)
	UIStyle.lift_style(h, Color(UIStyle.GOLD, 0.25), 6, 0)
	for st in ["normal", "focus"]:
		b.add_theme_stylebox_override(st, n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("hover_pressed", p)
	b.add_theme_font_size_override("font_size", 15)
	for k in ["font_color", "font_focus_color"]:
		b.add_theme_color_override(k, UIStyle.TEXT)
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, UIStyle.GOLD_HI)


## Info icon (the Lucide "info", 15 px): its tooltip carries an explanation (the statistics-sharing
## privacy note), wrapped at TIP_MAX_W. Dim at rest, pale gold on hover.
class InfoDot extends Control:
	const PX := 15.0
	## P batch (owner, 18 Nov): the tooltip wraps at this width (px) instead of one long line.
	const TIP_MAX_W := 360.0
	const TIP_PX := 15

	func _init(tip: String = "") -> void:
		tooltip_text = tip
		custom_minimum_size = Vector2(PX + 4.0, PX + 4.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_HELP
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	## The tooltip's text, wrapped at TIP_MAX_W (narrower when the text is short).
	func _make_custom_tooltip(for_text: String) -> Object:
		var l := Gilt.body(for_text, TIP_PX, Gilt.PARCH, true)
		l.name = "InfoTip"
		l.custom_minimum_size.x = tip_width(for_text)
		return l

	## Width of the tooltip for `text`: its one-line width, at most TIP_MAX_W.
	static func tip_width(text: String) -> float:
		return minf(TIP_MAX_W, Gilt.body_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TIP_PX).x + 2.0)

	func _draw() -> void:
		var hov := get_global_rect().has_point(get_global_mouse_position())
		var ic := Gilt.icon("info")
		if ic != null:
			draw_texture_rect(ic, Rect2((size - Vector2(PX, PX)) / 2.0, Vector2(PX, PX)), false, Gilt.GOLD_L if hov else Gilt.MUTED)


## Mute toggle: the Lucide speaker (16 px, gold), struck through ("volume-x", dim) while muted.
class SpeakerToggle extends Button:
	func _init(muted: bool = false) -> void:
		toggle_mode = true
		button_pressed = muted
		focus_mode = Control.FOCUS_NONE
		flat = true
		custom_minimum_size = Vector2(SPEAKER_PX + 10.0, SPEAKER_PX + 10.0)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta(Sfx.BUTTON_META, "none")   # the toggled handler plays the latch
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		toggled.connect(func(_on): queue_redraw())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var hov := is_hovered()
		var ic := Gilt.icon("volume-x" if button_pressed else "volume-2")
		if ic == null:
			return
		var col := Gilt.GOLD_L if hov else (Gilt.DIM if button_pressed else Gilt.GOLD)
		var r := Rect2((size - Vector2(SPEAKER_PX, SPEAKER_PX)) / 2.0, Vector2(SPEAKER_PX, SPEAKER_PX))
		if hov:
			draw_circle(size / 2.0, SPEAKER_PX * 0.75, Color(Gilt.GOLD, 0.08))
		draw_texture_rect(ic, r, false, col)
