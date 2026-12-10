class_name PlayerPlate
extends PanelContainer
## Player HP panel of the Gilt field (owner 5 Dec 2026; field.png "HP Panel", fieldlib `hpBar`): a dark
## Gilt panel (fill #100D0Be6 with the leather grain, a thin gold line) holding the name row (a gold
## diamond, the name in Cinzel capitals, the seat tag "Bot" at the right on a bot's plate; D10, owner 7 Dec 2026:
## no "You" on the player's own plate, and an empty tag takes no room so the name has the row), the HP bar (HpVial: the
## 3D Vial of Life with the current health alone, F10 owner 7 Dec 2026) and the AP gems (ApGemRow: gold gems,
## the owner's empty gem for a spent AP, F4). F3 (owner, 7 Dec 2026): the opponent's hand is no longer in
## their plate (the board shows the tips of its face-down cards at the top of the field).
##
## The diamond marks whose turn it is: lit gold on the active player's plate, an empty pip otherwise. The
## active plate's line warms to gold with a soft glow that breathes on the `breathe` loop (2.4 s); the glow
## lives on a layer behind the panel and breathes by its opacity, so nothing is repainted per frame. While
## the HP is low the line turns ember (HpVial.LOW_PLATE_BORDER). Reduce motion: lit, still.
##
## AP sound (D6): an AP change announced by an effect ("ap" log fx) is voiced by FxPlayer (ap_gain /
## ap_loss); any other change the gems show (a card's cost paid, the turn's AP reset) is voiced once
## by the gems themselves. GameScreen tells the plate which changes the effects announce
## (claim_ap_sound) before it renders, so one AP change never plays two AP sounds.

## HP bar scale floor: the vial is never scaled to less than this maximum.
const DEFAULT_MAX_HP := 60
## Plate width (field.png: 270).
const PLATE_W := FieldGeo.PLATE_W
## Padding: left / right and top / bottom (fieldlib: padding [14, 16]), and the gap between rows.
const PAD_X := 16.0
const PAD_Y := 14.0
const ROW_GAP := 10.0
## The name (Cinzel capitals): its size and letter spacing at full size, and the smallest size a long name shrinks
## to (owner, 9 Dec 2026: shrink to fit, no ellipsis); the spacing shrinks with the size.
const NAME_PX := 15
const NAME_TRACK := 3.0
const NAME_MIN_PX := 8
## Line of an idle plate (the Gilt line) and of the active one, the active glow at its peak.
const RIM_IDLE := Gilt.LINE
const RIM_ACTIVE := Color(0.902, 0.784, 0.525, 0.9)
const ACTIVE_GLOW := Color(0.91, 0.706, 0.353, 0.3)
const ACTIVE_GLOW_PX := 12.0
## Panel fill (#100D0Be6) and leather grain.
const FILL := Color(0.063, 0.051, 0.043, 0.9)
const GRAIN := 0.14
## Breathing loop of the active glow (motion token `breathe`).
const BREATHE_PERIOD := 2.4
const SWEEP_PERIOD := 6.0
const SWEEP_DURATION := 0.9
## Gap (px) between the plate's right edge and its persistent-effect icons.
const EFFECTS_GAP := 8.0
## Volume (dB) of the gem's own AP cue (a change no effect announced; quieter than the effect cues).
const GEM_SFX_DB := -6.0


## The plate's line state: `rim` (line colour), `glow` (halo colour, alpha 0 = none), `glow_px` and
## `sweep` (kept for callers; the Gilt plate has no sweep, always -1).
class PlateLook extends RefCounted:
	var rim: Color = Gilt.LINE
	var glow: Color = Color(0, 0, 0, 0)
	var glow_px: float = 12.0
	var sweep: float = -1.0


## The turn marker: the name row's gold diamond, lit on the active player's plate (an empty pip otherwise).
class TurnGem extends Control:
	var on: bool = false:
		set(v):
			on = v
			queue_redraw()
	var glow: float = 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(8, 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		if on:
			draw_circle(c, 6.0, Color(Gilt.GOLD_HI, 0.18), true, -1.0, true)
			GiltDraw.diamond(self, c, 8.0)
		else:
			var dark := Color("2a221a")
			GiltDraw.diamond(self, c, 8.0, 8.0, 1.0, [dark, dark, dark], Gilt.GOLD_D)


## The halo behind the panel: the active soft glow (breathes by `modulate.a`). A Node2D, so the plate's
## container layout leaves it alone.
class Halo extends Node2D:
	var col: Color = Color(0, 0, 0, 0)
	var size: Vector2 = Vector2.ZERO
	var px: float = 12.0

	func _init() -> void:
		show_behind_parent = true

	func _draw() -> void:
		if col.a > 0.0 and size.x > 0.0:
			GiltDraw.shadow(self, Rect2(Vector2.ZERO, size), col, px, 0.0, 4.0)


## The active line drawn over the panel's own line (breathes with the halo).
class Edge extends Node2D:
	var line: Color = Color(0, 0, 0, 0)
	var size: Vector2 = Vector2.ZERO

	func _draw() -> void:
		if line.a > 0.0 and size.x > 0.0:
			GiltDraw.box(self, Rect2(Vector2.ZERO, size), Color.TRANSPARENT, line, 4.0)


var name_label: Label
## The seat tag at the right of the name row ("Bot"; empty, and hidden, on any other plate).
var next_label: Label
## The HP bar (HpVial; named hp_bar for the effects that address it).
var hp_bar: HpVial
## The AP gems (ApGemRow).
var ap_gems: ApGemRow
var turn_mark: TurnGem
## The plate's line state (rim, glow; read by tests).
var frame: PlateLook = PlateLook.new()
## Owner, 10 Dec 2026: the persistent-effect icons just right of the plate (placed in _on_resized). They hang from a
## Node2D, so the panel's layout (which fits its internal children too) leaves them alone. Their `opened` signal is the
## board's to answer.
var effects: PlayerEffects
var _effects_anchor: Node2D
var _halo: Halo
var _edge: Edge
var _head: HBoxContainer
var _max_hp: int = DEFAULT_MAX_HP
var _active: bool = false
var _low: bool = false
var _tween: Tween
## Player shown on this plate at the last update; a different one (seat switch) snaps instead of animating.
var _who: String = ""
## Game (series id + game number) this plate last showed; a new one resets the HP reference.
var _game_key: String = ""
## The next AP change is voiced by an effect (FxPlayer); the gems stay silent for it.
var _ap_claimed: bool = false
## The gems already voiced the current AP change (one cue per change, however many gems move).
var _ap_voiced: bool = false
var _hold_gen: int = 0
## Plays a sound (name, dB); tests inject a recorder.
var play_sfx: Callable = func(n: String, db: float) -> void: Sfx.play(n, db)
## Clock time the active loop started.
var _active_t0: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(PLATE_W, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = PAD_X
	sb.content_margin_right = PAD_X
	sb.content_margin_top = PAD_Y
	sb.content_margin_bottom = PAD_Y
	add_theme_stylebox_override("panel", sb)
	_halo = Halo.new()
	add_child(_halo, false, Node.INTERNAL_MODE_FRONT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(ROW_GAP))
	add_child(v)
	_head = HBoxContainer.new()
	_head.add_theme_constant_override("separation", 8)
	v.add_child(_head)
	turn_mark = TurnGem.new()
	turn_mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_head.add_child(turn_mark)
	name_label = Gilt.heading("", NAME_PX, Gilt.IVORY, NAME_TRACK, false)
	# Owner, 9 Dec 2026: a long name shrinks to fit the box (fit_name), never an ellipsis. clip_text keeps the
	# label from widening the plate; past NAME_MIN_PX the end is clipped.
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.custom_minimum_size.y = ceilf(Gilt.heading_font(NAME_TRACK).get_height(NAME_PX))   # the row keeps its height
	name_label.resized.connect(fit_name)
	_head.add_child(name_label)
	next_label = Gilt.eyebrow("", 13, Gilt.MUTED, 1.0)
	next_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	next_label.visible = false
	_head.add_child(next_label)
	hp_bar = HpVial.new()
	hp_bar.shake_target = self
	hp_bar.low_hp_changed.connect(_on_low_hp)
	v.add_child(hp_bar)
	ap_gems = ApGemRow.new()
	ap_gems.gem_gained.connect(_on_gem.bind(true))
	ap_gems.gem_spent.connect(_on_gem.bind(false))
	v.add_child(ap_gems)
	_edge = Edge.new()
	add_child(_edge, false, Node.INTERNAL_MODE_BACK)
	_effects_anchor = Node2D.new()
	_effects_anchor.name = "EffectsAnchor"
	add_child(_effects_anchor, false, Node.INTERNAL_MODE_BACK)
	effects = PlayerEffects.new()
	_effects_anchor.add_child(effects)
	resized.connect(_on_resized)
	set_process(false)


func _on_resized() -> void:
	var g := ACTIVE_GLOW_PX
	_halo.size = size
	_halo.px = g
	_halo.queue_redraw()
	_edge.size = size
	_edge.queue_redraw()
	_effects_anchor.position = Vector2(size.x + EFFECTS_GAP, 0.0)
	effects.rows = int(floorf((size.y + PlayerEffects.GAP) / (PlayerEffects.ICON + PlayerEffects.GAP)))


## The largest font size (NAME_PX down to NAME_MIN_PX) at which `text` fits `width` px in the name's face, with the
## letter spacing scaled with the size (name_track). NAME_MIN_PX when even that is too wide.
static func name_fit_px(text: String, width: float) -> int:
	for px in range(NAME_PX, NAME_MIN_PX - 1, -1):
		if name_width(text, px) <= width:
			return px
	return NAME_MIN_PX


## The name's letter spacing at `px`: NAME_TRACK at full size, less as the name shrinks (half-pixel steps).
static func name_track(px: int) -> float:
	return roundf(NAME_TRACK * float(px) / float(NAME_PX) * 2.0) / 2.0


## Width (px) of `text` in the name's face at `px`.
static func name_width(text: String, px: int) -> float:
	return Gilt.heading_font(name_track(px)).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## Sizes the name to fit its label's width (name_fit_px): on a new name and whenever the label resizes.
func fit_name() -> void:
	if name_label == null or name_label.size.x < 1.0:
		return
	var px := name_fit_px(name_label.text, name_label.size.x)
	if name_label.get_theme_font_size("font_size") != px:
		name_label.add_theme_font_size_override("font_size", px)
		name_label.add_theme_font_override("font", Gilt.heading_font(name_track(px)))


## The seat tag at the right of the name row ("Bot", or "" for none). D10: an empty tag is hidden, so the
## row's gap goes with it and the name has the whole row.
func set_tag(t: String) -> void:
	if next_label.text != t:
		next_label.text = t
	next_label.visible = t != ""


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	GiltDraw.panel(self, r, FILL, GRAIN, Color.TRANSPARENT, 4.0)
	var base := HpVial.LOW_PLATE_BORDER if _low else RIM_IDLE
	GiltDraw.box(self, r, Color.TRANSPARENT, Color(base, 0.9) if _low else base, 4.0)


## Refreshes the plate from a player view. `mine` is the local player (pile inspection, the low-HP
## heartbeat); `active` is whose turn it is.
func update_from(pv: Dictionary, active: bool, mine: bool, label_suffix: String, next_text: String) -> void:
	var nm := (String(pv["name"]) + label_suffix).to_upper()
	if nm != name_label.text:
		name_label.text = nm
		fit_name()
	turn_mark.on = active
	# HP and AP animate from the previous values (HpVial.set_hp / ApGemRow.set_values); a different
	# player on this plate (hot-seat seat switch, new match) snaps instead.
	var who := String(pv["name"])
	var snap := who != _who
	_who = who
	hp_bar.is_local = mine
	hp_bar.my_turn = mine and active
	# #12 (owner, 10 Dec 2026 b): the seat's own maximum when the view carries it (a campaign elite's 80); HP never
	# goes above it. Older views: the highest HP seen.
	_max_hp = int(pv["max_hp"]) if pv.has("max_hp") else maxi(_max_hp, maxi(int(pv["hp"]), DEFAULT_MAX_HP))
	if has_meta(HP_HOLD_META):
		set_meta(HP_HOLD_META, int(pv["hp"]))   # an effect holds the vial: keep the newest real value
		hp_bar.max_hp = _max_hp
	else:
		hp_bar.set_value(int(pv["hp"]), _max_hp, snap)
	var ap := int(pv["ap"])
	_ap_voiced = false
	ap_gems.set_values(ap, int(pv.get("ap_start", ap)), int(pv.get("ap_peak", ap)), snap)
	ap_gems.set_bonus(next_ap(pv))
	_ap_claimed = false
	if next_text != "":
		set_tag(next_text)
	effects.set_effects(pv.get("effects", []))
	if active != _active:
		_active = active
		_active_t0 = _now()
		pulse()
	_refresh_frame()


## N batch (16 Nov): the net AP promised for this player's next turn (the view's "ap_next" entries,
## only ever filled in for the viewer's own seat), shown as extra pending gem sockets.
static func next_ap(pv: Dictionary) -> int:
	var n := 0
	for m in pv.get("ap_next", []):
		n += int(m.get("n", 0))
	return n


## The AP change of the coming update is announced by an effect, which plays its sound (D6): the gems
## stay silent for it. GameScreen calls it before rendering a view whose effects include an "ap" event
## for this plate's player.
func claim_ap_sound() -> void:
	_ap_claimed = true


func _on_gem(_index: int, gained: bool) -> void:
	var voice := not _ap_claimed and not _ap_voiced
	_ap_voiced = true   # the rest of this change's gems (staggered) stay silent either way
	if voice:
		play_sfx.call("ap_gain" if gained else "ap_loss", GEM_SFX_DB)


## F03-14: call before update_from with a key unique to the game being shown (series id + game
## number). A different key means a fresh game: the HP reference capacity returns to 60 and the
## next update snaps (no drain animation from last game's healed value). Same key = no change.
func begin_game(key: String) -> void:
	if key == _game_key:
		return
	_game_key = key
	reset_hp_max()
	_who = ""


## Current HP reference capacity (the bar's full scale).
func hp_capacity() -> int:
	return _max_hp


## Resets the HP bar scale to the default (new match).
func reset_hp_max() -> void:
	_max_hp = DEFAULT_MAX_HP


# ---------------------------------------------------------------- HP hold (effects)

## Meta holding the real HP while an effect keeps the vial at an earlier value (B5, the lethal blow).
const HP_HOLD_META := "fx_hp_real"


## Longest an effect may hold the vial (s): a backstop so a lost release never freezes the HP.
const HP_HOLD_MAX := 12.0


## Holds the vial at `shown` HP (the value before a blow the board already shows) until
## release_hp(); the real value is kept and later updates only refresh it. No-op while already held.
## After HP_HOLD_MAX seconds the hold snaps to the real value on its own.
func hold_hp(shown: int) -> void:
	if has_meta(HP_HOLD_META):
		return
	set_meta(HP_HOLD_META, hp_bar.hp)
	hp_bar.set_hp(shown, true)
	_hold_gen += 1
	var gen := _hold_gen
	if is_inside_tree():
		get_tree().create_timer(HP_HOLD_MAX).timeout.connect(func() -> void:
			if is_instance_valid(self) and gen == _hold_gen:
				release_hp(true))


## True while an effect holds the vial.
func hp_held() -> bool:
	return has_meta(HP_HOLD_META)


## Releases a hold: the vial animates to the real HP (the damage trail), or `snap`s to it (a click
## skipped the effect). `shatter` breaks the glass instead when the real HP is 0 (the killing blow).
func release_hp(snap: bool = false, shatter: bool = false) -> void:
	if not has_meta(HP_HOLD_META):
		return
	var real := int(get_meta(HP_HOLD_META))
	remove_meta(HP_HOLD_META)
	_hold_gen += 1
	if shatter and real <= 0 and not snap:
		hp_bar.shatter()
	else:
		hp_bar.set_hp(real, snap)


# ---------------------------------------------------------------- frame

func _on_low_hp(low: bool) -> void:
	_low = low
	_refresh_frame()


## Line and glow of the plate now; keeps the breathing loop running only while it shows.
func _refresh_frame() -> void:
	var live := _active and not UIStyle.reduce_motion and is_inside_tree()
	set_process(live)
	_apply_frame(_now())
	queue_redraw()


func _apply_frame(t: float) -> void:
	frame.sweep = -1.0
	if not _active:
		frame.rim = HpVial.LOW_PLATE_BORDER if _low else RIM_IDLE
		frame.glow = Color(0, 0, 0, 0)
		turn_mark.glow = 0.0
		_set_halo(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0.0)
		return
	# breathe() is 1 +/- amp (exactly 1 under reduce motion): k runs 0..1 on the 2.4 s loop.
	var k := clampf(UIStyle.breathe(t - _active_t0, 1.0, UIStyle.dur(BREATHE_PERIOD)) / 2.0, 0.0, 1.0)
	if UIStyle.reduce_motion:
		k = 1.0
	var line := Color(HpVial.LOW_PLATE_BORDER.lightened(0.35), 1.0) if _low else RIM_ACTIVE
	var glow := Color(HpVial.LOW_PLATE_BORDER, 0.5) if _low else ACTIVE_GLOW
	frame.rim = line
	frame.glow = Color(glow, glow.a * (0.55 + 0.45 * k))
	frame.glow_px = ACTIVE_GLOW_PX
	turn_mark.glow = k
	_set_halo(glow, line, 0.55 + 0.45 * k)


## Shows the active halo and line in colours `glow` / `line` at opacity `a` (redrawn only on a colour change).
func _set_halo(glow: Color, line: Color, a: float) -> void:
	if _halo.col != glow:
		_halo.col = glow
		_halo.queue_redraw()
	if _edge.line != line:
		_edge.line = line
		_edge.queue_redraw()
	_halo.modulate.a = a
	_edge.modulate.a = 0.6 + 0.4 * a


func _process(_d: float) -> void:
	_apply_frame(_now())


func _now() -> float:
	return float(Time.get_ticks_usec()) / 1000000.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:
		_refresh_frame.call_deferred()


## Brief highlight (turn change / damage).
func pulse() -> void:
	if UIStyle.reduce_motion:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(hp_bar, "flash", 0.6, UIStyle.dur(0.08))
	_tween.tween_property(hp_bar, "flash", 0.0, UIStyle.dur(0.3))


## Global point for HP change popups: over the right end of the HP vial, never over the player
## name at the top-left of the plate.
func hp_anchor() -> Vector2:
	var r := hp_bar.get_global_rect()
	return Vector2(r.end.x - 56.0, r.get_center().y)


## Global point for AP change popups ("+1 AP"): the free space right of the gems' "AP x/y" label, so
## the floater never covers the label it changes.
func ap_anchor() -> Vector2:
	var r := ap_gems.get_global_rect()
	return Vector2(r.position.x + ap_gems.row_end_x() + float(UIStyle.sp("xl")) + 20.0, r.get_center().y)
