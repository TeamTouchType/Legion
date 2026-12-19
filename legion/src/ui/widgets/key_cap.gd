class_name KeyCap
extends BaseButton
## One key slot of the settings' Cancel and Accept rows (owner, 18 Dec 2026, #9), drawn as a Gilt key cap: the key's name
## on a raised cap, or a plus on a flat outline while the slot is empty. Says everything without words:
##
## - A click starts listening: the cap lights gold and its three dots breathe. The next key is bound (Escape too, so it
##   can be bound); any mouse press stops listening and binds nothing.
## - A key that can not be bound flashes the cap red and keeps listening; the other action's only key flashes its own cap
##   as well.
## - While its action has two keys, a hovered cap shows a small x at its corner that empties the slot.
##
##     var cap := KeyCap.new(KeyBinds.ACCEPT, 1)
##     cap.changed.connect(...)   # a binding changed: redraw the other caps

## A binding changed here.
signal changed
## Key `k` was refused because it is the other action's only key.
signal clashed(k: int)

const CAP := Vector2(98, 36)
const FONT := 15
const ICON := 14.0
## The lip under a cap's face (px) and the x badge's circle.
const LIP := 4.0
const BADGE := 18.0
const FLASH_S := 0.45
## One breath of the listening dots (s).
const BREATH_S := 1.2

## The cap that is listening for a key (null: none).
static var listening: KeyCap = null

var action: StringName
var slot := 0
var _hover := false
var _flash := 0.0
var _t := 0.0
## The pointer's last place over the cap (from its own events, so a click on the x is the click's place).
var _at := Vector2(-1, -1)


func _init(p_action: StringName = KeyBinds.ACCEPT, p_slot: int = 0) -> void:
	action = p_action
	slot = p_slot
	name = "KeyCap%d" % p_slot
	custom_minimum_size = CAP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_meta(Sfx.BUTTON_META, "none")   # listen, bind and remove have their own sounds
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())
	pressed.connect(_on_pressed)


func _ready() -> void:
	set_process_input(false)
	set_process(false)


## The key in this slot (KEY_NONE: empty).
func key() -> int:
	var own := KeyBinds.keys(action)
	return int(own[slot]) if slot < own.size() else KEY_NONE


func is_listening() -> bool:
	return listening == self


## Listens for the key to bind (another cap that was listening stops).
func listen() -> void:
	if listening != null and is_instance_valid(listening):
		listening.stop()
	listening = self
	_t = 0.0
	set_process_input(true)
	set_process(true)
	queue_redraw()


## Stops listening, binding nothing.
func stop() -> void:
	if listening == self:
		listening = null
	set_process_input(false)
	queue_redraw()


## Flashes the cap red (a refused key).
func flash() -> void:
	_flash = 1.0
	set_process(true)
	queue_redraw()


## True while the x badge shows.
func removable() -> bool:
	return _hover and not is_listening() and key() != KEY_NONE and KeyBinds.keys(action).size() > 1


## The x badge's circle, at the cap's top right corner.
func badge_rect() -> Rect2:
	return Rect2(Vector2(size.x - BADGE - 3.0, 3.0), Vector2(BADGE, BADGE))


func _on_pressed() -> void:
	if removable() and badge_rect().grow(2.0).has_point(_at):
		remove()
		return
	Sfx.play("select")
	listen()


## Empties the slot (never an action's only key).
func remove() -> void:
	if KeyBinds.unbind(action, slot):
		Sfx.play("toggle_off")
		changed.emit()


## Before every screen (a deeper node hears _input first): while listening, no key or click does anything else.
func _input(e: InputEvent) -> void:
	if not is_listening():
		return
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed:
		var on_cap := false
		for c in get_tree().get_nodes_in_group(&"key_caps"):
			if c != self and (c as KeyCap).is_visible_in_tree() \
					and Rect2(Vector2.ZERO, (c as KeyCap).size).has_point((c as KeyCap).make_input_local(mb).position):
				on_cap = true
		stop()
		if not on_cap:   # a click on another cap goes on to it: it listens instead
			get_viewport().set_input_as_handled()
		return
	var k := e as InputEventKey
	if k == null or k.alt_pressed or k.ctrl_pressed or k.meta_pressed:
		return   # the window's and the system's shortcuts
	get_viewport().set_input_as_handled()
	if k.pressed and not k.echo and not (k.keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]):
		take(k.keycode)


## Binds key `k` here if it may be (KeyBinds.bind), else refuses it and keeps listening.
func take(k: int) -> void:
	match KeyBinds.bind(action, slot, k):
		KeyBinds.OK:
			stop()
			Sfx.play("toggle_on")
			changed.emit()
		KeyBinds.SAME:
			stop()
		KeyBinds.LAST:
			Sfx.play("deny")
			flash()
			clashed.emit(KeyBinds.canonical(k))
		_:
			Sfx.play("deny")
			flash()


func _enter_tree() -> void:
	add_to_group(&"key_caps")


func _exit_tree() -> void:
	stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_listening() and not is_visible_in_tree():
		stop()


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta / FLASH_S)
	if not is_listening() and _flash <= 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var k := key()
	var on := is_listening()
	var hot := on or _hover
	var edge := Gilt.LINE.lerp(Color(Gilt.GOLD_HI, 0.9), 1.0 if hot else 0.0).lerp(Gilt.BAD, _flash)
	if on:
		GiltDraw.shadow(self, r, Color(Gilt.GOLD, 0.35).lerp(Color(Gilt.BAD, 0.45), _flash), 12.0)
	if k == KEY_NONE and not on:
		GiltDraw.box(self, r, Color(Gilt.INK, 0.35), Color(edge, edge.a * (1.0 if hot else 0.6)), 5.0)
		_icon("plus", r.get_center(), Gilt.GOLD_L if hot else Gilt.DIM)
		return
	# The cap: its body, then the face raised over the lip.
	GiltDraw.box(self, r, Color("0a0807"), edge, 5.0)
	var face := Rect2(r.position + Vector2(1, 1), r.size - Vector2(2, 1.0 + LIP))
	GiltDraw.box(self, face, Color("2b241c") if hot else Color("211b15"), Color(Gilt.GOLD, 0.22), 4.0)
	if on:
		for i in 3:
			var a := 1.0 if UIStyle.reduce_motion else 0.35 + 0.65 * (0.5 + 0.5 * sin(TAU * (_t / BREATH_S - i * 0.16)))
			draw_circle(face.get_center() + Vector2((i - 1) * 10.0, 0), 2.4, Color(Gilt.GOLD_L, a), true, -1.0, true)
		return
	var f := Gilt.body_font()
	var text := KeyBinds.key_name(k)
	var fs := FONT
	while fs > 10 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > face.size.x - 14.0:
		fs -= 1
	var y := face.get_center().y + (f.get_ascent(fs) - f.get_descent(fs)) / 2.0
	draw_string(f, Vector2(face.position.x, y), text, HORIZONTAL_ALIGNMENT_CENTER, face.size.x, fs,
		Gilt.IVORY if hot else Gilt.PARCH)
	if removable():
		var b := badge_rect()
		var lit := b.grow(2.0).has_point(_at)
		GiltDraw.box(self, b, Color("0d0b0a"), Color(Gilt.GOLD_HI, 0.9) if lit else Gilt.LINE, BADGE / 2.0)
		_icon("x", b.get_center(), Gilt.GOLD_L if lit else Gilt.PARCH, 10.0)


## The badge lights as the pointer moves onto it.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		_at = (e as InputEventMouse).position
		queue_redraw()


func _icon(n: String, c: Vector2, col: Color, px: float = ICON) -> void:
	var ic := Gilt.icon(n)
	if ic != null:
		draw_texture_rect(ic, Rect2(c - Vector2(px, px) / 2.0, Vector2(px, px)), false, col)
