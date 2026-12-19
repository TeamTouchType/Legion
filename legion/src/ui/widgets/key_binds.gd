class_name KeyBinds
extends RefCounted
## Owner, 18 Dec 2026 (#9): "we have escape and enter as cancel and accept keybinds, can we add the option to rebind
## these in the settings menu ... let them assign up to two keys to each, by default have just escape for cancel, and
## have space and enter as the default accept/next phase keybinds". The one place that knows which keys cancel and which
## accept (accept is also the match's next phase). Every screen asks here:
##
##     if KeyBinds.is_cancel(event): close()
##     if KeyBinds.is_accept(event): confirm()
##
## - Godot's ui_cancel / ui_accept follow the bindings (sync_actions), so a focused button, a popup list and the
##   screens that read those actions agree. Their gamepad buttons are never touched, and is_cancel / is_accept answer
##   for the gamepad too.
## - The keypad's Enter is Enter (canonical).
## - Typing stays typing: while a text field has the keyboard, a key that types or edits text is neither cancel nor
##   accept (live_keys). When that leaves no way to cancel, Escape still leaves the field.
## - Keys only: no mouse button can be bound (left and right are reserved), nor a key the game uses (RESERVED).
##
## Saved in the UI settings file (section SECTION) as CursorSkin's setting is; a test file in automated runs.

const CANCEL := &"cancel"
const ACCEPT := &"accept"
const ACTIONS: Array[StringName] = [CANCEL, ACCEPT]
## Keys an action can have at most (it always has at least one).
const SLOTS := 2
const DEFAULTS := {CANCEL: [KEY_ESCAPE], ACCEPT: [KEY_SPACE, KEY_ENTER]}
## Godot's own action kept in step with each binding.
const UI_ACTIONS := {CANCEL: &"ui_cancel", ACCEPT: &"ui_accept"}
## Keys that can not be bound: the ones the game uses (Tab and the arrows walk the cards, Page Up / Page Down scroll, I
## inspects, + and - edit a deck and zoom, the backtick opens the dev window) and the modifiers and locks.
const RESERVED: Array[int] = [KEY_TAB, KEY_BACKTAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_PAGEUP, KEY_PAGEDOWN,
	KEY_I, KEY_PLUS, KEY_EQUAL, KEY_MINUS, KEY_KP_ADD, KEY_KP_SUBTRACT, KEY_QUOTELEFT, KEY_ASCIITILDE,
	KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_HYPER, KEY_MENU, KEY_CAPSLOCK, KEY_NUMLOCK, KEY_SCROLLLOCK,
	KEY_PRINT, KEY_SYSREQ, KEY_NONE, KEY_UNKNOWN]
## Keys beyond the printable ones that edit text in a field.
const EDIT_KEYS: Array[int] = [KEY_ENTER, KEY_BACKSPACE, KEY_DELETE, KEY_INSERT, KEY_HOME, KEY_END]

const SECTION := "keys"
const TEST_SETTINGS_PATH := "user://test_ui_keys.cfg"

## What `check` says of a key: it can be bound; the slot has it already; the game uses it; it is the other action's only
## key (an action never ends with none).
const OK := &"ok"
const SAME := &"same"
const REFUSED := &"reserved"
const LAST := &"last"

## Tests: a settings file to use instead of settings_path()'s choice ("" = none).
static var settings_path_override: String = ""

static var _keys: Dictionary = {}
static var _loaded: bool = false
static var _watched: Viewport = null


# ---------------------------------------------------------------- asking

## True when `e` is a fresh press of a Cancel key or the gamepad's cancel (`echo`: a held key's repeats count too).
static func is_cancel(e: InputEvent, echo: bool = false) -> bool:
	return _pressed(e, CANCEL, echo)


## True when `e` is a fresh press of an Accept key or the gamepad's accept (`echo`: a held key's repeats count too).
static func is_accept(e: InputEvent, echo: bool = false) -> bool:
	return _pressed(e, ACCEPT, echo)


static func _pressed(e: InputEvent, action: StringName, echo: bool) -> bool:
	load_settings()
	var k := e as InputEventKey
	if k == null:
		return e != null and e.is_action_pressed(UI_ACTIONS[action], echo)
	if not k.pressed or (k.echo and not echo) or k.alt_pressed or k.ctrl_pressed or k.meta_pressed:
		return false
	return canonical(k.keycode) in live_keys(action)


## The keys of `action` (CANCEL or ACCEPT), one or two, in slot order.
static func keys(action: StringName) -> Array:
	load_settings()
	return (_keys[action] as Array).duplicate()


## The keys of `action` that count now: all of them, but while a text field has the keyboard none that types or edits
## text. Cancel always keeps a way out of the field: Escape, unless it accepts.
static func live_keys(action: StringName) -> Array:
	var own := keys(action)
	if not typing():
		return own
	own = own.filter(func(k): return not is_text_key(k))
	if own.is_empty() and action == CANCEL and not (KEY_ESCAPE in _keys[ACCEPT]):
		own = [KEY_ESCAPE]
	return own


## The keypad's Enter is Enter.
static func canonical(k: int) -> int:
	return KEY_ENTER if k == KEY_KP_ENTER else k


## True for a key that types or edits text in a focused field.
static func is_text_key(k: int) -> bool:
	return (k & KEY_SPECIAL) == 0 or k in EDIT_KEYS or (k >= KEY_KP_MULTIPLY and k <= KEY_KP_9)


## True while a text field (LineEdit, TextEdit) has the keyboard.
static func typing() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	var f := tree.root.gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


## The name of key `k` for a key cap ("Escape", "Space", "F5", ";").
static func key_name(k: int) -> String:
	if k > KEY_SPACE and k < 127:
		return char(k)
	return OS.get_keycode_string(k).replace("Kp ", "Num ")


# ---------------------------------------------------------------- binding

## What would come of putting key `k` in slot `slot` (0 or 1) of `action`: OK, SAME, REFUSED or LAST.
static func check(action: StringName, slot: int, k: int) -> StringName:
	k = canonical(k)
	if k in RESERVED or OS.get_keycode_string(k) == "":
		return REFUSED
	var at := keys(action).find(k)
	if at != -1:
		return SAME if at == slot or slot >= keys(action).size() else OK
	var other := other_of(action)
	if k in keys(other) and keys(other).size() == 1:
		return LAST
	return OK


## Puts key `k` in slot `slot` of `action` and saves. A key of the other action moves here, a key of this action's other
## slot swaps places. Returns check()'s answer; only OK changes anything.
static func bind(action: StringName, slot: int, k: int) -> StringName:
	var said := check(action, slot, k)
	if said != OK:
		return said
	k = canonical(k)
	var own := keys(action)
	var at := own.find(k)
	if at != -1:
		own[at] = own[slot]
		own[slot] = k
	elif slot < own.size():
		own[slot] = k
	else:
		own.append(k)
	var other := other_of(action)
	(_keys[other] as Array).erase(k)
	_keys[action] = own
	_save()
	return OK


## Empties slot `slot` of `action` (the other key moves up). False when it is the action's only key.
static func unbind(action: StringName, slot: int) -> bool:
	var own := keys(action)
	if own.size() < 2 or slot < 0 or slot >= own.size():
		return false
	own.remove_at(slot)
	_keys[action] = own
	_save()
	return true


## Back to DEFAULTS.
static func reset() -> void:
	load_settings()
	_keys = DEFAULTS.duplicate(true)
	_save()


static func other_of(action: StringName) -> StringName:
	return ACCEPT if action == CANCEL else CANCEL


# ---------------------------------------------------------------- the setting

## Where the bindings are saved: the UI settings file, or a test file in automated runs.
static func settings_path() -> String:
	if settings_path_override != "":
		return settings_path_override
	return TEST_SETTINGS_PATH if DeckStore.PATH == DeckStore.TEST_PATH else UIStyle.SETTINGS_PATH


## Reads the bindings once (later calls are no-ops) and puts them in Godot's actions.
static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	_keys = DEFAULTS.duplicate(true)
	var cf := ConfigFile.new()
	if cf.load(settings_path()) == Error.OK:
		_keys = cleaned({CANCEL: cf.get_value(SECTION, String(CANCEL), []), ACCEPT: cf.get_value(SECTION, String(ACCEPT), [])})
	sync_actions()


## Saved bindings `raw` made usable: no reserved, unknown or repeated key, at most SLOTS each. An action left with no key
## puts both back to DEFAULTS (one action's defaults could clash with the other's keys).
static func cleaned(raw: Dictionary) -> Dictionary:
	var out := {}
	var seen := []
	for a in ACTIONS:
		var own := []
		var saved = raw.get(a, [])
		if saved is Array:
			for v in saved:
				if not (v is int or v is float):
					continue
				var k := canonical(int(v))
				if own.size() < SLOTS and not (k in seen) and not (k in RESERVED) and OS.get_keycode_string(k) != "":
					own.append(k)
					seen.append(k)
		if own.is_empty():
			return DEFAULTS.duplicate(true)
		out[a] = own
	return out


static func _save() -> void:
	var cf := ConfigFile.new()
	cf.load(settings_path())   # keep the other settings
	for a in ACTIONS:
		cf.set_value(SECTION, String(a), _keys[a])
	cf.save(settings_path())
	sync_actions()


## Forgets what was read, so the next question reads the file again (tests).
static func reset_cache() -> void:
	_loaded = false
	_keys = {}


# ---------------------------------------------------------------- Godot's own actions

## Loads the bindings and keeps ui_cancel right as text fields gain and lose the keyboard (idempotent).
static func install() -> void:
	load_settings()
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null or _watched == tree.root:
		return
	_watched = tree.root
	tree.root.gui_focus_changed.connect(_on_focus)


## Writes the bindings into ui_cancel and ui_accept (their gamepad buttons stay). Godot's text fields stop editing on
## ui_cancel, so while one has the keyboard that action holds only the keys that do not type.
static func sync_actions() -> void:
	load_settings()
	for a in ACTIONS:
		var name: StringName = UI_ACTIONS[a]
		if not InputMap.has_action(name):
			continue
		for e in InputMap.action_get_events(name):
			if e is InputEventKey:
				InputMap.action_erase_event(name, e)
		for k in (live_keys(a) if a == CANCEL else keys(a)):
			for code in ([KEY_ENTER, KEY_KP_ENTER] if k == KEY_ENTER else [k]):
				var ev := InputEventKey.new()
				ev.keycode = code
				InputMap.action_add_event(name, ev)


static func _on_focus(c: Control) -> void:
	if c is LineEdit or c is TextEdit:
		for s: Signal in [c.focus_exited, c.tree_exited]:
			if not s.is_connected(sync_actions):
				s.connect(sync_actions)
	sync_actions()
