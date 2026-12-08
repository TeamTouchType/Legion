class_name SideTabs
extends RefCounted
## F7 (owner, 7 Dec 2026): the game log and the card details are two tabs of one framed Gilt panel in the
## sidebar (they were two panels stacked, each with half the height). The panel's header is a Gilt tab
## strip (SideTab: Cinzel capitals, pale gold when active, muted at rest, parchment on hover) over a fading
## gold rule with a diamond under the active tab that slides to the other tab on a switch (220 ms, cubic
## out); the pages cross-fade (160 ms). Reduce motion: both changes are instant.
##
## B15 (owner, 7 Dec 2026, second list): Card details is the left tab and the one shown by default; B20: the
## Game log tab carries no news dot (the F7 gold dot for new lines while the details showed is gone).
##
## Which tab shows:
## - the viewer's own choice (`chosen`, a tab click; saved in the UI settings file, Card details by default);
## - Card details comes forward on its own whenever the panel gets something to show there: a card is
##   selected (hovered: see D14), a pile list or the draft list opens, or a card is opened from the log;
##   when that subject goes (and stays gone for RETURN_GRACE s, so sweeping across cards never flickers)
##   the panel returns to the chosen tab. A tab click always wins over the current subject.
## - D14 (owner, 7 Dec 2026, third list): a card that is only hovered (nothing selected) does not bring Card
##   details forward over the Game log; reading the log, the pointer can cross the board without the panel
##   switching. A click (selection), a pile, the draft or a card opened from the log still does.

## Tab ids.
const LOG := "log"
const DETAILS := "details"
## D14: prefix of a hovered card's subject ("hover:<uid>", GameDetails.subject()).
const HOVER := "hover:"
## Tab labels (CLAUDE.md: short labels).
const LABELS := {LOG: "Game log", DETAILS: "Card details"}
## B15: the tabs from left to right, and the tab shown when the viewer never chose one.
const ORDER := [DETAILS, LOG]
const DEFAULT := DETAILS
## Seconds a gone subject waits before the panel returns to the chosen tab.
const RETURN_GRACE := 0.25
## Motion (s): the diamond's slide and the pages' cross-fade.
const SLIDE_S := 0.22
const FADE_S := 0.16
## Settings section and key of the chosen tab (the file GameLog uses for its other layout choices).
const PREF_SECTION := "layout"
const PREF_KEY := "side_tab"

## The host screen this component works on.
var gs: GameScreen
## The framed panel holding the strip and both pages.
var panel: Container
## The tab strip (header) and its two tabs by id.
var strip: TabStrip
var tabs: Dictionary = {}
## The page of each tab by id (full-size children of one stack).
var pages: Dictionary = {}
## The tab on screen now, and the viewer's own choice.
var current: String = DEFAULT
var chosen: String = DEFAULT
var _subject: String = ""
var _return_gen: int = 0
var _fades: Dictionary = {}

static var _chosen_cache: String = ""


func _init(screen: GameScreen) -> void:
	gs = screen


## Builds the panel into the sidebar column and returns it (the pages are filled by the log and the details).
func build(col: VBoxContainer) -> Container:
	panel = GameUi.gilt_panel()
	panel.name = "SideTabs"
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	strip = TabStrip.new()
	strip.name = "TabStrip"
	v.add_child(strip)
	for id in ORDER:
		var t := SideTab.new(String(LABELS[id]))
		t.name = "Tab_" + id
		t.pressed.connect(choose.bind(id))
		strip.row.add_child(t)
		tabs[id] = t
	var stack := Control.new()
	stack.name = "Pages"
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stack)
	for id in ORDER:
		var pg := VBoxContainer.new()
		pg.name = "Page_" + id
		pg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(pg)
		pages[id] = pg
	chosen = SideTabs.load_chosen()
	current = chosen
	_apply(false)
	return panel


## The page of tab `id` (the log and the details build their content into it).
func page(id: String) -> VBoxContainer:
	return pages[id]


## A tab click: the viewer's choice, saved, and shown now (over whatever subject the details have).
func choose(id: String) -> void:
	if not tabs.has(id) or not (tabs[id] as Control).visible:
		return
	chosen = id
	SideTabs.store_chosen(id)
	_return_gen += 1
	show_tab(id)


## Shows tab `id` (animated unless `snap`, reduce motion or out of the tree).
func show_tab(id: String, snap: bool = false) -> void:
	if not pages.has(id) or id == current:
		return
	current = id
	_apply(not snap)


## Shows or hides a tab (the log needs a match; the details need a game or a draft); the panel shows the
## other one while a tab is hidden.
func set_available(id: String, on: bool) -> void:
	var t: SideTab = tabs.get(id)
	if t == null or t.visible == on:
		return
	t.visible = on
	if not on and current == id:
		var other := DETAILS if id == LOG else LOG
		current = other
		_apply(false)
	elif on and id == chosen and current != id and not brings_forward(_subject):
		current = id
		_apply(false)
	strip.slide_to(visible_index(current), false)
	strip.queue_redraw()


## Called after the details render: `subject` is what the details show ("" for nothing). A new subject brings
## Card details forward (not a hovered card's, D14); a subject gone returns the panel to the chosen tab after
## RETURN_GRACE.
func sync(subject: String) -> void:
	if subject == _subject:
		return
	_subject = subject
	_return_gen += 1
	if brings_forward(subject):
		if (tabs[DETAILS] as Control).visible:
			show_tab(DETAILS)
		return
	if current == chosen:
		return
	var gen := _return_gen
	if panel == null or not panel.is_inside_tree() or RETURN_GRACE <= 0.0:
		show_tab(chosen)
		return
	panel.get_tree().create_timer(RETURN_GRACE).timeout.connect(func() -> void:
		if gen == _return_gen and not brings_forward(_subject) and is_instance_valid(panel):
			show_tab(chosen))


## The details' current subject ("" for none).
func subject() -> String:
	return _subject


## D14: whether details subject `s` brings Card details forward: any subject but none and a hovered card.
static func brings_forward(s: String) -> bool:
	return s != "" and not s.begins_with(HOVER)


## Position (0 = left) of tab `id` among the tabs on screen.
func visible_index(id: String) -> int:
	var i := 0
	for t in ORDER:
		if t == id:
			return i
		if tabs.has(t) and (tabs[t] as Control).visible:
			i += 1
	return 0


func _apply(animate: bool) -> void:
	for id in tabs:
		(tabs[id] as SideTab).active = id == current
	strip.slide_to(visible_index(current), animate and _can_animate())
	for id in pages:
		var pg: Control = pages[id]
		var on: bool = id == current
		if _fades.has(id) and (_fades[id] as Tween).is_valid():
			(_fades[id] as Tween).kill()
		_fades.erase(id)
		if not (animate and _can_animate()):
			pg.visible = on
			pg.modulate.a = 1.0
			continue
		if on:
			pg.visible = true
			pg.modulate.a = 0.0
			var tw := pg.create_tween()
			tw.tween_property(pg, "modulate:a", 1.0, UIStyle.dur(FADE_S)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_fades[id] = tw
		elif pg.visible:
			var tw2 := pg.create_tween()
			tw2.tween_property(pg, "modulate:a", 0.0, UIStyle.dur(FADE_S * 0.75)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			tw2.tween_callback(func() -> void:
				pg.visible = false
				pg.modulate.a = 1.0)
			_fades[id] = tw2


func _can_animate() -> bool:
	return not UIStyle.reduce_motion and panel != null and panel.is_inside_tree()


# ---------------------------------------------------------------- the saved choice

## Where the choice is saved: the UI settings file, or the test file in automated runs (GameLog's).
static func settings_path() -> String:
	return GameLog.settings_path()


## The viewer's saved tab (DEFAULT, Card details, when never chosen).
static func load_chosen() -> String:
	if _chosen_cache != "":
		return _chosen_cache
	var v: String = DEFAULT
	var cf := ConfigFile.new()
	if cf.load(settings_path()) == OK:
		var s := String(cf.get_value(PREF_SECTION, PREF_KEY, DEFAULT))
		if s in [LOG, DETAILS]:
			v = s
	_chosen_cache = v
	return v


## Saves the viewer's tab, keeping the file's other sections and keys.
static func store_chosen(id: String) -> void:
	_chosen_cache = id
	var cf := ConfigFile.new()
	cf.load(settings_path())
	cf.set_value(PREF_SECTION, PREF_KEY, id)
	cf.save(settings_path())


## Test hook: forgets the cached choice (the next load rereads the file).
static func reset_cache() -> void:
	_chosen_cache = ""


# ---------------------------------------------------------------- the strip

## The panel header: the tabs in a row over a gold rule fading at both ends, with a diamond on the rule under
## the active tab (it slides between the tabs).
class TabStrip extends Control:
	const H := 34.0
	const GAP := 26
	var row: HBoxContainer
	## 0 = under the first tab, 1 = under the second (eased by slide_to).
	var k: float = 0.0:
		set(v):
			k = v
			queue_redraw()
	var _tw: Tween

	func _init() -> void:
		custom_minimum_size = Vector2(0, H)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		row = HBoxContainer.new()
		row.add_theme_constant_override("separation", GAP)
		row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		row.offset_bottom = H - 6.0
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		row.resized.connect(queue_redraw)

	## Moves the diamond under tab `i` (eased, or at once).
	func slide_to(i: int, animate: bool) -> void:
		var to := float(i)
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if not animate or not is_inside_tree():
			k = to
			return
		_tw = create_tween()
		_tw.tween_property(self, "k", to, UIStyle.dur(SLIDE_S)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	## Centre x (local) under the visible tab number `i` (0 or 1).
	func tab_centre(i: int) -> float:
		var vis: Array = []
		for c in row.get_children():
			if (c as Control).visible:
				vis.append(c)
		if vis.is_empty():
			return size.x / 2.0
		var t: Control = vis[clampi(i, 0, vis.size() - 1)]
		return row.position.x + t.position.x + t.size.x / 2.0

	func _draw() -> void:
		var y := size.y - 3.0
		var mid := Color(Gilt.GOLD, 0.45)
		var clear := Color(Gilt.GOLD, 0.0)
		GiltDraw.hline(self, Vector2(0, y), Vector2(size.x * 0.5, y), Color(Gilt.GOLD, 0.3), mid)
		GiltDraw.hline(self, Vector2(size.x * 0.5, y), Vector2(size.x, y), mid, clear)
		var n := 0
		for c in row.get_children():
			if (c as Control).visible:
				n += 1
		var x := lerpf(tab_centre(0), tab_centre(1), k) if n > 1 else tab_centre(0)
		draw_circle(Vector2(x, y), 6.0, Color(Gilt.GOLD_HI, 0.14), true, -1.0, true)
		GiltDraw.diamond(self, Vector2(x, y), 7.0)


## One tab of the strip: a GiltTab (the top bar's tab: Cinzel capitals, pale gold when active with a soft
## shadow, muted at rest, parchment on hover, the pointer cursor) at the panel's size, its diamond drawn by
## the strip. B20: no news dot.
class SideTab extends GiltTab:
	const PX := 13
	const TRACK := 3.0

	func _init(p_text: String = "") -> void:
		super(p_text, false)
		var f := Gilt.heading_font(TRACK)
		custom_minimum_size = Vector2(ceilf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x) + 10.0, 28)

	func _draw() -> void:
		var f := Gilt.heading_font(TRACK)
		var col := Gilt.GOLD_L if active else Gilt.MUTED.lerp(Gilt.PARCH, 1.0 if _hover else 0.0)
		var asc := f.get_ascent(PX)
		var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x
		var x := (size.x - tw) / 2.0 - 4.0
		var y := (size.y - (asc + f.get_descent(PX))) / 2.0 + asc
		GiltDraw.text(self, f, Vector2(x, y), text, PX, col, 0.6 if active else 0.0)
