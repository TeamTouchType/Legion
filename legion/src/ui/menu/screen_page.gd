class_name ScreenPage
extends Control
## The base of a full-window page with a way back (card list, history, gem shop): the backdrop, the top bar, Back and Esc,
## and the tweens it started. Esc closes what is open inside the page first (`popup_open`, then `step_back`), else it is
## Back: the back sound, then `closed`, once.
##
##     class_name HistoryScreen extends ScreenPage
##     func _ready() -> void:
##         add_backdrop("menu_page")
##         add_top_bar("Main menu", "Game history")

## The page was left (Back or Esc). Its owner takes it away.
signal closed

## The page's top bar (add_top_bar; else null).
var header: GiltTopBar
var _leaving := false
var _tweens: Array[Tween] = []


## The Gilt backdrop `mode` (GiltBackdrop), under everything added later.
func add_backdrop(mode: String = "page") -> GiltBackdrop:
	var b := GiltBackdrop.new(mode)
	add_child(b)
	return b


## The top bar with its Back crumb `back_text`, the title and, with `gems`, the gem count and the menu button.
func add_top_bar(back_text: String, title: String = "", gems: bool = true) -> GiltTopBar:
	header = GiltTopBar.new(back_text, title, gems)
	header.back_pressed.connect(back)
	add_child(header)
	return header


## Back: the back sound and `leave`. A second call does nothing.
func back() -> void:
	if _leaving:
		return
	Sfx.play("back")
	leave()


## Leaves the page without the sound: its tweens stop and `closed` is sent, once.
func leave() -> void:
	if _leaving:
		return
	_leaving = true
	kill_tweens()
	closed.emit()


## True once the page is being left: it takes no more input.
func is_leaving() -> bool:
	return _leaving


## True while something over the page has the keys: the menu, one of its sections (Settings), a modal or dialog on the
## page, a dropdown or the card inspector. The page itself then ignores every key.
func popup_open() -> bool:
	if CardInspector.open_count() > 0:
		return true
	if header != null and header.cog != null and (header.cog.menu_open() or header.cog.section_open()):
		return true
	for c in get_children():
		if c is GiltDropdown and (c as GiltDropdown).is_open():
			return true
	for s in EnterKey.scopes(get_tree()) if is_inside_tree() else []:
		if s != self and is_ancestor_of(s) and not _in_counted_popup(s):
			return true
	return false


## True for a modal inside the card inspector or a section of the menu: popup_open asks those two themselves, and they count
## as closed while the modal in them still fades out.
func _in_counted_popup(n: Node) -> bool:
	while n != self:
		if n is CardInspector or n is MenuCog.SectionHost:
			return true
		n = n.get_parent()
	return false


## Override: takes one step back inside the page (closes an editor, hides a panel) and returns true; false when there is
## nothing to close and Esc means Back.
func step_back() -> bool:
	return false


## A tween that ends with the page: `kill_tweens` and leaving stop it.
func own_tween() -> Tween:
	_tweens = _tweens.filter(func(t: Tween) -> bool: return t.is_valid())
	var tw := create_tween()
	_tweens.append(tw)
	return tw


## Stops every tween of own_tween where it is. A page that can be skipped then sets its own final values.
func kill_tweens() -> void:
	for t in _tweens:
		if t.is_valid():
			t.kill()
	_tweens.clear()


func _input(event: InputEvent) -> void:
	if _leaving or not is_visible_in_tree() or not KeyBinds.is_cancel(event) or popup_open():
		return   # a popup closes itself on this key
	get_viewport().set_input_as_handled()
	if not step_back():
		back()
