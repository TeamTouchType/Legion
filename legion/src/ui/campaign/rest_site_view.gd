class_name RestSiteView
extends Control
## The campaign rest site (owner, 10 Dec 2026 b, #10; design rest.png / rest.html "Gilt Rest · Hearth Sockets"):
## "instead of just healing you and moving on they should let you do what's on the designs". The rest room's rewards
## page (GameRewardPanels draws it in place of the rewards' three columns): the campfire forest under the campaign's
## top bar, "REST SITE" between the gold rules, and three round medallions, Heal, Duplicate and Upgrade, each with its
## gold price; Finish at the foot goes back to the map.
##
## Rules (Series, campaign "once_each"; costs and the heal in data/mode_config.json "campaign" "rest_costs" /
## "rest_heal"): each medallion can be taken once per visit when its gold is there; Heal at once (never past the max
## HP), Duplicate and Upgrade open the rewards page's own deck pickers (GameRewardPanels._deck_pane, the upgrade roll)
## over the dimmed camp, with Back to the medallions until the gold is spent.
##
## States per medallion (RestOption.state): "ready", "locked" (not enough gold: the lock badge, the price in red),
## "spent" (taken this visit: the tick badge), "none" (nothing to apply it to: full HP, no card that can be upgraded).
## The page's own state: "sites" (the medallions), "pick" (a deck picker open), "roll" (the upgrade's seals pending).
##
## The view is rebuilt on every view of the Series (as the rest of the series pages); what must outlive a rebuild (the
## entrance played once, the gold and HP last shown, the rewards already seen taken) lives in GameRewardPanels.rest_memo.

## Design geometry (a 1600 x 1000 stage; the page centres it in a larger frame).
const DESIGN := Vector2(1600, 1000)
const TITLE_BAND := Rect2(300, 104, 1000, 190)
const TITLE_PX := 68
const TITLE_TRACK := 20.0
const OPTIONS_Y := 340.0
const OPTION_W := 240.0
const OPTION_GAP := 64.0
const SOCKET := 160.0
const FINISH_Y := 892.0
const FINISH_W := 320.0
## The picker column (Duplicate / Upgrade): its width and its top.
const PICK_W := 1180.0
const PICK_TOP := 112.0
## Art.
const BG := "res://assets/art/campaign/rest_bg.webp"
const BAND := "res://assets/art/campaign/rest_title_band.webp"
const SOCKET_ART := "res://assets/art/campaign/rest_socket.webp"
## The fire in the backdrop (stage px): the warmth's glow and where the sparks rise from.
const FIRE := Vector2(900, 760)
## The options in order: [key, title, Lucide icon, colour].
const OPTIONS := [
	["heal", "Heal", "heart-plus", Color("e8564a")],
	["duplicate", "Duplicate", "copy-plus", Color("8eb6f0")],
	["upgrade", "Upgrade", "hammer", Color("f0c06a")],
]
## The entrance (seconds): the title, then the medallions one by one, then Finish.
const IN_TITLE := 0.05
const IN_OPTIONS := 0.28
const IN_STEP := 0.1
const IN_FINISH := 0.62
## The sound of each choice once taken.
const TAKEN_SFX := {"heal": "heal", "duplicate": "deck_add", "upgrade": "buff"}
## Red of a price that cannot be paid (design: outline #8E2A26, figure #C8766A).
const LOCK_LINE := Color("8e2a26")
const LOCK_TEXT := Color("c8766a")

var panels: GameRewardPanels
var r: Dictionary
var deck: Array
var frame := DESIGN
## "sites", "pick" or "roll" (see the class doc).
var state := "sites"
## The 1600 x 1000 block, centred in the frame below the top bar.
var block: Control
var options: Dictionary = {}
var finish: GiltButton
var picker: Control
var veil: ColorRect
var warmth: Warmth
var hp_stat: Control
var gold_stat: Control
var _clock := 0.0


## The view of rest rewards `p_r` (the series view's "rewards") for deck `p_deck`, drawn by `p_panels` in `p_frame`.
func _init(p_panels: GameRewardPanels, p_r: Dictionary, p_deck: Array, p_frame: Vector2) -> void:
	panels = p_panels
	r = p_r
	deck = p_deck
	frame = p_frame
	name = "RestSite"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = frame


## True when series view `view` is a campaign rest room's rewards (this page replaces the rewards' columns).
static func is_rest(view: Dictionary) -> bool:
	if String(view.get("stage", "")) != Series.STAGE_REWARDS or not view.has("rewards"):
		return false
	var rr: Dictionary = view["rewards"]
	return rr.has("kinds") and String(rr.get("room", (view.get("campaign", {}) as Dictionary).get("room", ""))) == "rest"


## The state of option `key` in rest rewards `rr` for deck `dk`: "spent", "none", "locked" or "ready".
static func option_state(key: String, rr: Dictionary, dk: Array) -> String:
	if key in (rr.get("used", []) as Array):
		return "spent"
	if not GameRewardPanels.applicable(key, rr, dk):
		return "none"
	if GameRewardPanels.cost_of(key, rr) > int(rr.get("left", 0)):
		return "locked"
	return "ready"


## The HP Heal would restore now (never past the max).
static func heal_amount(rr: Dictionary) -> int:
	var top := int(rr.get("max_hp", 60))
	return clampi(int(rr.get("heal", 20)), 0, maxi(0, top - int(rr.get("hp", 0))))


## The line under option `key` (design: "Restore 20 HP", "Copy a card in your deck", "Upgrade a card in your deck"),
## or what stands in its way when it has nothing to apply to.
static func effect_text(key: String, rr: Dictionary, st: String) -> String:
	match key:
		"heal":
			if st == "none":
				return "Full health"
			if st == "spent":
				# What it restored (the Series' "Healed n").
				for tk in rr.get("taken", []):
					if String(tk).begins_with("Healed "):
						return "Restore %d HP" % int(String(tk).get_slice(" ", 1))
			return "Restore %d HP" % (heal_amount(rr) if heal_amount(rr) > 0 else int(rr.get("heal", 20)))
		"duplicate":
			return "Copy a card in your deck"
		"upgrade":
			return "No card to upgrade" if st == "none" else "Upgrade a card in your deck"
	return ""


## The page state for the panels' open pick `pick` ("", "duplicate", "upgrade") and rewards `rr`.
static func page_state(pick: String, rr: Dictionary) -> String:
	if GameRewardPanels.pending_kind(rr) == "upgrade":
		return "roll"
	if pick != "" and not (pick in (rr.get("used", []) as Array)):
		return "pick"
	return "sites"


func _ready() -> void:
	state = page_state(panels.rest_pick, r)
	if state == "sites":
		panels.rest_pick = ""
	var memo: Dictionary = panels.rest_memo
	var fresh := not bool(memo.get("shown", false))
	var bg := TextureRect.new()
	bg.name = "Backdrop"
	bg.texture = load(BG)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.size = frame
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var grade := Grade.new()
	grade.name = "SceneGrade"
	grade.size = frame
	add_child(grade)
	block = Control.new()
	block.name = "Block"
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.size = DESIGN
	block.position = Vector2(floorf((frame.x - DESIGN.x) / 2.0), floorf(maxf(0.0, frame.y - DESIGN.y) / 2.0))
	add_child(block)
	warmth = Warmth.new()
	warmth.name = "FireWarmth"
	warmth.size = DESIGN
	block.add_child(warmth)
	var sparks := Sparks.new()
	sparks.name = "Sparks"
	sparks.size = DESIGN
	sparks.visible = not UIStyle.reduce_motion
	block.add_child(sparks)
	veil = ColorRect.new()
	veil.name = "PickVeil"
	veil.color = Color(0.027, 0.024, 0.02, 0.82)
	veil.size = frame
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.visible = state != "sites"
	add_child(veil)
	_stats()
	if state == "sites":
		_sites(fresh)
	else:
		_picker()
	memo["shown"] = true
	_after_take()


func _process(delta: float) -> void:
	_clock += delta
	if warmth != null and not UIStyle.reduce_motion:
		warmth.flicker = 0.88 + 0.08 * sin(_clock * 7.3) + 0.05 * sin(_clock * 12.9 + 1.3) + 0.04 * sin(_clock * 3.1)
		warmth.queue_redraw()
	var sp := block.get_node_or_null("Sparks") if block != null else null
	if sp != null and sp.visible:
		(sp as Sparks).t = _clock + float(panels.rest_memo.get("clock", 0.0))
		sp.queue_redraw()
	for k in options:
		(options[k] as RestOption).tick(_clock)


func _exit_tree() -> void:
	if panels != null:
		panels.rest_memo["clock"] = float(panels.rest_memo.get("clock", 0.0)) + _clock


# ---------------------------------------------------------------- the top bar's HP and gold

## The run's HP and gold in the page's top bar, left of its tools (as on the map), unless the bar has them already.
func _stats() -> void:
	var ov := panels.gs.overlays
	var bar: Control = ov.overlay.top_bar
	hp_stat = bar.find_child("StatHP", true, false)
	gold_stat = bar.find_child("StatGold", true, false)
	var memo: Dictionary = panels.rest_memo
	var hp_was := int(memo.get("hp", int(r.get("hp", 0))))
	var gold_was := int(memo.get("gold", int(r.get("left", 0))))
	if gold_stat == null:
		gold_stat = CampaignMapScreen.BarStat.new("coins", GemBank.text(gold_was), "Gold", Gilt.GOLD_L, "Gold")
		ov.overlay.tools.add_child(gold_stat)
		ov.overlay.tools.move_child(gold_stat, 0)
	if hp_stat == null:
		hp_stat = CampaignMapScreen.BarStat.new("heart", str(hp_was), "HP", Color("e0605a"), "Health")
		ov.overlay.tools.add_child(hp_stat)
		ov.overlay.tools.move_child(hp_stat, 0)
	_count(hp_stat, hp_was, int(r.get("hp", 0)), false)
	_count(gold_stat, gold_was, int(r.get("left", 0)), true)
	if int(r.get("left", 0)) < gold_was:
		_spent_from.call_deferred(gold_stat, gold_was - int(r.get("left", 0)))
	memo["hp"] = int(r.get("hp", 0))
	memo["gold"] = int(r.get("left", 0))


## Counts stat `stat`'s figure from `from` to `to` (UIStyle "count"), with a pulse of its icon; at once under reduce
## motion or when nothing changed.
func _count(stat: Control, from: int, to: int, gold: bool) -> void:
	var v := stat.find_child("Value", true, false) as Label
	if v == null:
		return
	var fmt := func(n: int) -> String: return GemBank.text(n) if gold else str(n)
	if from == to or UIStyle.reduce_motion:
		v.text = fmt.call(to)
		return
	v.text = fmt.call(from)
	var tw := stat.create_tween()
	tw.tween_interval(0.12)
	var show := func(k: float) -> void:
		if is_instance_valid(v):
			v.text = fmt.call(int(round(lerpf(from, to, k))))
	tw.tween_method(show, 0.0, 1.0, UIStyle.motion("count") * 1.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var ic := stat.get_child(0) as Control
	if ic != null:
		ic.pivot_offset = ic.size / 2.0
		var p := stat.create_tween()
		p.tween_interval(0.08)
		p.tween_property(ic, "scale", Vector2(1.35, 1.35), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		p.tween_property(ic, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The gold spent drops from the top bar's gold and fades (with the figure's count down).
func _spent_from(stat: Control, n: int) -> void:
	if UIStyle.reduce_motion or not is_inside_tree() or not is_instance_valid(stat):
		return
	var f := Floater.new("-%s" % GemBank.text(n))
	f.name = "GoldSpent"
	add_child(f)
	var sr := stat.get_global_rect()
	var at := get_global_transform().affine_inverse() * Vector2(sr.get_center().x, sr.end.y)
	f.position = Vector2(at.x - f.size.x / 2.0, at.y + 8.0)
	f.rise(26.0)


# ---------------------------------------------------------------- the medallions

func _sites(fresh: bool) -> void:
	var band := TextureRect.new()
	band.name = "TitleBand"
	band.texture = load(BAND)
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.position = TITLE_BAND.position
	band.size = TITLE_BAND.size
	band.modulate.a = 0.95
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(band)
	var title := SeriesTitle.new("Rest site", TITLE_PX, TITLE_TRACK)
	title.name = "Title"
	block.add_child(title)
	# Centred between the band's two rules (its rect is the band's width, its own height).
	var th := title.custom_minimum_size.y
	title.size = Vector2(TITLE_BAND.size.x, th)
	title.position = Vector2(TITLE_BAND.position.x, TITLE_BAND.get_center().y - th / 2.0 + 4.0)
	var x0 := DESIGN.x / 2.0 - (OPTION_W * 3.0 + OPTION_GAP * 2.0) / 2.0
	var order := []
	for i in OPTIONS.size():
		var o: Array = OPTIONS[i]
		var key := String(o[0])
		if not (key in (r.get("kinds", []) as Array)):
			continue
		var st := option_state(key, r, deck)
		var opt := RestOption.new(key, String(o[1]), String(o[2]), o[3], effect_text(key, r, st),
			GameRewardPanels.cost_of(key, r), st, load(SOCKET_ART))
		opt.position = Vector2(x0 + float(i) * (OPTION_W + OPTION_GAP), OPTIONS_Y)
		opt.size = opt.get_combined_minimum_size()
		opt.chosen.connect(_choose)
		block.add_child(opt)
		options[key] = opt
		order.append(opt)
	finish = GiltButton.new("Finish", "primary")
	finish.name = "FinishRest"
	EnterKey.flag(finish)   # owner, 14 Dec 2026 (#21): Enter finishes the rest
	finish.focus_mode = Control.FOCUS_ALL
	finish.custom_minimum_size.x = FINISH_W
	finish.pressed.connect(func(): panels.gs.send({"t": "reward_finish"}))
	block.add_child(finish)
	finish.size = finish.get_combined_minimum_size()
	finish.position = Vector2((DESIGN.x - finish.size.x) / 2.0, FINISH_Y)
	if fresh:
		_entrance(band, title, order)
	if not Input.get_connected_joypads().is_empty():
		var first: Control = finish
		for o in order:
			if (o as RestOption).state == "ready":
				first = o
				break
		first.grab_focus.call_deferred()


## The opening (once per visit): the title band and its title settle in, the medallions rise one by one (fade, scale
## up with a little overshoot), Finish fades in; the reward chime. Under reduce motion everything fades in together.
func _entrance(band: Control, title: Control, order: Array) -> void:
	Sfx.play("reward_reveal")
	var items: Array = [band, title] + order + [finish]
	var tw := create_tween().set_parallel(true)
	for i in items.size():
		var c: Control = items[i]
		var keep := c.modulate.a
		c.modulate.a = 0.0
		if UIStyle.reduce_motion:
			tw.tween_property(c, "modulate:a", keep, UIStyle.motion("reduced"))
			continue
		var at := IN_TITLE
		if c is RestOption:
			at = IN_OPTIONS + IN_STEP * float(order.find(c))
		elif c == finish:
			at = IN_FINISH
		c.pivot_offset = c.size / 2.0 if c != band else Vector2(c.size.x / 2.0, c.size.y / 2.0)
		var from := 0.82 if c is RestOption else 0.96
		tw.tween_property(c, "modulate:a", keep, UIStyle.dur(0.3)).set_delay(UIStyle.dur(at))
		tw.tween_property(c, "scale", Vector2.ONE, UIStyle.dur(0.42)).from(Vector2(from, from)).set_delay(UIStyle.dur(at)) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Option `key` was clicked (only a "ready" one calls this): Heal is taken at once; Duplicate and Upgrade open their
## picker.
func _choose(key: String) -> void:
	if key == "heal":
		panels.take_rest({"t": "reward_heal"})
		return
	Sfx.play("panel_open")
	panels.open_rest_pick(key)


## The medallion just taken (a reward new in the view's `used`): its burst, the tick badge, the gold spent rising from
## its price, and its sound.
func _after_take() -> void:
	# A purchase made while a picker is open (the upgrade's gold goes on its roll) shows once the medallions are back.
	if state != "sites":
		return
	var memo: Dictionary = panels.rest_memo
	var seen: Array = memo.get("used", [])
	var now: Array = r.get("used", [])
	for k in now:
		if k in seen:
			continue
		Sfx.play(String(TAKEN_SFX.get(k, "reward_pick")))
		if options.has(k):
			(options[k] as RestOption).taken_fx()
	memo["used"] = now.duplicate()


# ---------------------------------------------------------------- the pickers

## Duplicate or Upgrade: the rewards page's own picker (the deck grid; the upgrade's roll once paid) in a column over
## the dimmed camp, its title over it, and under it Back and the reward's action.
func _picker() -> void:
	var key := "upgrade" if state == "roll" else panels.rest_pick
	panels.mode = key
	var col := VBoxContainer.new()
	col.name = "RestPicker"
	col.add_theme_constant_override("separation", 14)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w := minf(PICK_W, frame.x - 96.0)
	col.position = Vector2(floorf((frame.x - w) / 2.0), PICK_TOP)
	col.size = Vector2(w, frame.y - PICK_TOP - 40.0)
	add_child(col)
	picker = col
	var title := "Choose an upgrade" if state == "roll" else GameRewardPanels.title_of(key)
	col.add_child(panels.gs.overlays.page_header("", title, 38, false))
	var pane := Control.new()
	pane.name = "RewardPane"
	pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(pane)
	var content: Control = panels.rest_pane(key, state == "roll", r, deck)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pane.add_child(content)
	if state == "roll":
		return   # the roll is centred in the column; it has no footer (one of its seals must be taken)
	var foot := HBoxContainer.new()
	foot.name = "RestPickFooter"
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 14)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := GiltButton.new("Back", "secondary", "arrow-left")
	back.name = "RestPickBack"
	back.custom_minimum_size = Vector2(GameRewardPanels.FOOTER_BUTTON_W, GameRewardPanels.FOOTER_BUTTON_H)
	back.pressed.connect(panels.close_rest_pick)
	foot.add_child(back)
	var ok := panels.confirm_button()
	if ok != null:
		if ok.get_parent() != null:
			ok.get_parent().remove_child(ok)
		foot.add_child(ok)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 8)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(foot)
	col.add_child(m)
	if not UIStyle.reduce_motion and bool(panels.rest_memo.get("pick_fresh", false)):
		col.modulate.a = 0.0
		veil.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(col, "modulate:a", 1.0, UIStyle.dur(0.22))
		tw.tween_property(veil, "modulate:a", 1.0, UIStyle.dur(0.22))
		var cws := content.find_children("*", "CardWidget", true, false)
		CardReveal.play(content, cws, Vector2.INF, true)
	panels.rest_memo["pick_fresh"] = false


# ---------------------------------------------------------------- the parts

## One medallion: the gold-ringed socket with its icon (a glow in its colour behind), the title, the effect line and
## the gold price pill; the whole column is the button. Hover (and keyboard focus) lights the glow and lifts the ring,
## a press dips it; a locked one shows the lock badge and its price in red; a spent one the tick.
class RestOption extends Control:
	signal chosen(key: String)
	var key := ""
	var state := "ready"
	var col: Color
	var socket_art: Texture2D
	var icon: Texture2D
	var hot := 0.0
	var press := 0.0
	var burst := -1.0
	var _breathe := 0.0
	var _hover := false
	var _tw: Tween
	var _title: Label
	var _line: Label
	var _pill: Control
	var _badge: TextureRect

	func _init(p_key: String, title: String, p_icon: String, c: Color, effect: String, cost: int, st: String,
			art: Texture2D) -> void:
		key = p_key
		state = st
		col = c
		socket_art = art
		icon = Gilt.icon(p_icon)
		name = "Rest_" + key
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL if st == "ready" else Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if st == "ready" else Control.CURSOR_ARROW
		custom_minimum_size = Vector2(RestSiteView.OPTION_W, 0)
		var v := VBoxContainer.new()
		v.name = "Column"
		v.add_theme_constant_override("separation", 12)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.position = Vector2.ZERO
		v.custom_minimum_size.x = RestSiteView.OPTION_W
		add_child(v)
		var socket := Control.new()
		socket.name = "Socket"
		socket.custom_minimum_size = Vector2(RestSiteView.SOCKET, RestSiteView.SOCKET)
		socket.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		socket.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(socket)
		var dim := st in ["locked", "none"]
		_title = Gilt.heading(title.to_upper(), 22, Gilt.MUTED if dim else Gilt.IVORY, 4.0)
		_title.name = "Title"
		_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(_title)
		_line = Gilt.body(effect, 16, Gilt.MUTED if dim else Gilt.PARCH)
		_line.name = "Effect"
		_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(_line)
		_pill = Pill.new(cost, st)
		_pill.name = "Price"
		_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(_pill)
		if st in ["locked", "spent"]:
			_badge = TextureRect.new()
			_badge.name = "LockBadge" if st == "locked" else "SpentBadge"
			_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(_badge)
		if dim:
			modulate.a = 0.55
		elif st == "spent":
			modulate.a = 0.8
		mouse_entered.connect(func(): _set_hover(true))
		mouse_exited.connect(func(): _set_hover(false))
		focus_entered.connect(func(): _set_hover(true))
		focus_exited.connect(func(): _set_hover(false))
		resized.connect(queue_redraw)

	func _get_minimum_size() -> Vector2:
		var v := get_node_or_null("Column") as Control
		return v.get_combined_minimum_size() if v != null else Vector2(RestSiteView.OPTION_W, 260)

	## The socket's rect in this control.
	func socket_rect() -> Rect2:
		return Rect2(Vector2((size.x - RestSiteView.SOCKET) / 2.0, 0), Vector2(RestSiteView.SOCKET, RestSiteView.SOCKET))

	## The idle breathing of a ready medallion's glow (from the page's clock).
	func tick(clock: float) -> void:
		if state != "ready" or UIStyle.reduce_motion:
			return
		_breathe = 0.5 + 0.5 * sin(clock * TAU / UIStyle.MOTION["breathe"][0] + float(get_index()))
		queue_redraw()

	func _set_hover(on: bool) -> void:
		if on == _hover:
			return
		_hover = on
		if on and state == "ready":
			Sfx.hover_item()
		_ease("hot", 1.0 if on and state == "ready" else 0.0, "hover" if on else "hover_out")

	func _ease(prop: String, to: float, token: String) -> void:
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if UIStyle.reduce_motion or not is_inside_tree():
			_put(prop, to)
			return
		_tw = create_tween()
		_tw.tween_method(func(k: float) -> void: _put(prop, k), float(get(prop)), to, UIStyle.motion(token)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	func _put(prop: String, v: float) -> void:
		set(prop, v)
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
		if click and event.pressed:
			accept_event()
			_press()
		elif has_focus() and event.is_action_pressed("ui_accept"):
			accept_event()
			_press()

	func _press() -> void:
		if state != "ready":
			Sfx.play("deny")
			_shake()
			return
		if not UIStyle.reduce_motion:
			var tw := create_tween()
			tw.tween_method(func(k: float) -> void: _put("press", k), 0.0, 1.0, UIStyle.motion("press"))
			tw.tween_method(func(k: float) -> void: _put("press", k), 1.0, 0.0, UIStyle.motion("press_back"))
		chosen.emit(key)

	func _shake() -> void:
		if UIStyle.reduce_motion:
			return
		var x := position.x
		var tw := create_tween()
		for d in [-6.0, 5.0, -3.0, 0.0]:
			tw.tween_property(self, "position:x", x + d, 0.05)

	## Taken just now: a gold ring bursts from the socket and the tick badge pops in.
	func taken_fx() -> void:
		if UIStyle.reduce_motion or not is_inside_tree():
			return
		var tw := create_tween()
		tw.tween_method(func(k: float) -> void: _put("burst", k), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func() -> void: _put("burst", -1.0))
		if _badge != null:
			_badge.pivot_offset = _badge.size / 2.0
			create_tween().tween_property(_badge, "scale", Vector2.ONE, 0.36).from(Vector2(0.2, 0.2)) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or what == NOTIFICATION_READY:
			var v := get_node_or_null("Column") as Control
			if v != null:
				v.size = Vector2(size.x, v.get_combined_minimum_size().y)
			if _badge != null:
				var sr := socket_rect()
				_badge.size = Vector2(36, 36)
				_badge.position = sr.position + Vector2(116, 4)

	func _draw() -> void:
		var sr := socket_rect()
		var c := sr.get_center()
		var ready := state == "ready"
		var lift := 1.0 + 0.04 * hot - 0.035 * press
		var rad := RestSiteView.SOCKET / 2.0 * lift
		# The glow in the option's colour (the design's Socket Glow), breathing faintly at rest, full on hover.
		var g := (0.22 + 0.12 * _breathe + 0.55 * hot) if ready else (0.1 if state == "spent" else 0.0)
		if g > 0.0:
			for i in 7:
				var k := float(i) / 6.0
				draw_circle(c, rad * (1.5 - 0.42 * k), Color(col.r, col.g, col.b, g * 0.055 * (0.4 + k)))
		# The socket's shadow (blur 5, down 8).
		for i in 4:
			draw_circle(c + Vector2(0, 8), rad + 3.0 - float(i) * 1.5, Color(0, 0, 0, 0.16))
		var ring := Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0)
		if socket_art != null:
			draw_texture_rect(socket_art, ring, false, Color(1, 1, 1, 1) if ready else Color(0.8, 0.8, 0.8, 1))
		else:
			draw_circle(c, rad, Color("15110e"))
			draw_arc(c, rad - 1.0, 0, TAU, 96, Gilt.GOLD, 2.0, true)
		# The tint inside the ring (132 px).
		for i in 5:
			var k2 := float(i) / 4.0
			draw_circle(c, rad * 0.82 * (1.0 - 0.6 * k2), Color(col.r, col.g, col.b, (0.05 if ready else 0.02) * (0.5 + k2)))
		# The lit ring: the hover's bright gold line (the design's 2 px #F3DDA4 outline on the lit socket).
		if ready and hot > 0.0:
			draw_arc(c, rad - 1.0, 0, TAU, 128, Color(Gilt.GOLD_L, 0.9 * hot), 2.0, true)
			draw_arc(c, rad + 3.0, 0, TAU, 128, Color(Gilt.GOLD_L, 0.18 * hot), 4.0, true)
		# The icon, glowing in its colour.
		if icon != null:
			var ip := 64.0 * lift
			var icol: Color = col if ready or state == "spent" else Color("8a7a70")
			if ready:
				for gi in 3:
					var gp := ip * (1.08 + 0.06 * float(gi))
					draw_texture_rect(icon, Rect2(c - Vector2(gp, gp) / 2.0, Vector2(gp, gp)), false,
						Color(icol.r, icol.g, icol.b, (0.14 + 0.1 * hot) / float(gi + 1)))
			draw_texture_rect(icon, Rect2(c - Vector2(ip, ip) / 2.0, Vector2(ip, ip)), false, icol.lightened(0.12 * hot))
		# The burst of a medallion just taken.
		if burst >= 0.0:
			var br := rad * (1.0 + 0.55 * burst)
			draw_arc(c, br, 0, TAU, 128, Color(Gilt.GOLD_L, 0.85 * (1.0 - burst)), 3.0 * (1.0 - burst) + 1.0, true)
			draw_circle(c, rad * 0.9, Color(col.r, col.g, col.b, 0.35 * (1.0 - burst)))
		# The badge (lock or tick) at the ring's top right.
		if _badge != null:
			var bc := _badge.position + _badge.size / 2.0
			var bs := _badge.scale.x
			var locked := state == "locked"
			draw_circle(bc, 18.0 * bs, Color("1a0e0c") if locked else Color("0d0b0a"))
			draw_arc(bc, 17.5 * bs, 0, TAU, 48, LOCK_LINE if locked else Gilt.GOLD, 1.0, true)
			var t := Gilt.icon("lock" if locked else "check")
			var px := (15.0 if locked else 17.0) * bs
			if t != null:
				draw_texture_rect(t, Rect2(bc - Vector2(px, px) / 2.0, Vector2(px, px)), false, LOCK_TEXT if locked else Gilt.GOLD_L)


## The gold price under a medallion (design "Coin Cost"): a dark pill with the coins and the figure; red when it cannot
## be paid; a tick once taken.
class Pill extends Container:
	var state := "ready"

	func _init(cost: int, st: String) -> void:
		state = st
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var c: Color = RestSiteView.LOCK_TEXT if st == "locked" else (Gilt.MUTED if st == "spent" else Gilt.GOLD_L)
		var ic := Gilt.icon_rect("coins", 14.0, c)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(ic)
		var l := Gilt.heading(GemBank.text(cost), 16, c, 1.0, false)
		l.name = "Figure"
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(l)

	func _get_minimum_size() -> Vector2:
		var w := 0.0
		for c in get_children():
			w += (c as Control).get_combined_minimum_size().x
		return Vector2(w + 7.0 * maxf(0.0, get_child_count() - 1) + 28.0, 30.0)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SORT_CHILDREN:
			# Children laid out with the 14 px side padding (the container's own sort, then shifted in).
			var x := 14.0
			for c in get_children():
				var cc := c as Control
				var s := cc.get_combined_minimum_size()
				fit_child_in_rect(cc, Rect2(x, (size.y - s.y) / 2.0, s.x, s.y))
				x += s.x + 7.0

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var line: Color = RestSiteView.LOCK_LINE if state == "locked" else (Gilt.LINE if state == "spent" else Gilt.GOLD)
		GiltDraw.box(self, r, Color(0.051, 0.043, 0.039, 0.9), line, size.y / 2.0)


## The gold spent, drifting down from the top bar's gold and fading.
class Floater extends HBoxContainer:
	func _init(text: String) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", 6)
		var ic := Gilt.icon_rect("coins", 16.0, Gilt.GOLD_L)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(ic)
		var l := Gilt.heading(text, 20, Gilt.GOLD_L, 1.0, true)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(l)
		size = get_combined_minimum_size()

	func rise(drop: float) -> void:
		var y := position.y
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "position:y", y + drop, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "modulate:a", 0.0, 0.5).set_delay(0.45)
		tw.chain().tween_callback(queue_free)


## The design's Scene Grade: the edges and the top darkened toward the bar, the camp's middle left open.
class Grade extends Control:
	var _radial: GradientTexture2D
	var _vertical: GradientTexture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_radial = GradientTexture2D.new()
		_radial.fill = GradientTexture2D.FILL_RADIAL
		_radial.fill_from = Vector2(0.5, 0.55)
		_radial.fill_to = Vector2(0.5 + 0.6, 0.55)
		_radial.width = 256
		_radial.height = 256
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(0.043, 0.035, 0.031, 0), Color(0.043, 0.035, 0.031, 0), Color(0.043, 0.035, 0.031, 0.85)])
		_radial.gradient = g
		_vertical = GradientTexture2D.new()
		_vertical.fill_from = Vector2(0, 0)
		_vertical.fill_to = Vector2(0, 1)
		_vertical.width = 4
		_vertical.height = 256
		var g2 := Gradient.new()
		g2.offsets = PackedFloat32Array([0.0, 0.45, 0.7, 1.0])
		g2.colors = PackedColorArray([Color(0.043, 0.035, 0.031, 0.85), Color(0.043, 0.035, 0.031, 0.4),
			Color(0.043, 0.035, 0.031, 0.2), Color(0.043, 0.035, 0.031, 0.8)])
		_vertical.gradient = g2

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_texture_rect(_radial, r, false)
		draw_texture_rect(_vertical, r, false)


## The campfire's warmth (the design's Fire Warmth glow) flickering a little.
class Warmth extends Control:
	var flicker := 1.0
	var _tex: GradientTexture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tex = GradientTexture2D.new()
		_tex.fill = GradientTexture2D.FILL_RADIAL
		_tex.fill_from = Vector2(0.5, 0.5)
		_tex.fill_to = Vector2(1.0, 0.5)
		_tex.width = 256
		_tex.height = 256
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0.94, 0.54, 0.23, 0.2), Color(0.94, 0.54, 0.23, 0)])
		_tex.gradient = g

	func _draw() -> void:
		var r := Rect2(RestSiteView.FIRE - Vector2(300, 260), Vector2(600, 480))
		draw_texture_rect(_tex, r, false, Color(1, 1, 1, flicker))
		draw_texture_rect(_tex, r.grow(-140), false, Color(1, 0.8, 0.5, 0.35 * flicker))


## Sparks rising from the fire (drawn from the clock `t`).
class Sparks extends Control:
	const N := 22
	var t := 0.0
	var _p: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 1210
		for i in N:
			_p.append([rng.randf_range(-46, 46), rng.randf_range(38, 90), rng.randf_range(0, 1), rng.randf_range(0.8, 1.9),
				rng.randf_range(0, TAU), rng.randf_range(8, 30)])

	func _draw() -> void:
		for p in _p:
			var life := fmod(float(p[2]) + t * float(p[1]) / 320.0, 1.0)
			var y := RestSiteView.FIRE.y - 30.0 - life * 320.0
			var x := RestSiteView.FIRE.x + float(p[0]) * (1.0 + life) + sin(t * 1.3 + float(p[4])) * float(p[5]) * life
			var a := (1.0 - life) * (0.6 + 0.4 * sin(t * 9.0 + float(p[4])))
			draw_circle(Vector2(x, y), float(p[3]) * 2.4, Color(1.0, 0.6, 0.25, 0.1 * a))
			draw_circle(Vector2(x, y), float(p[3]), Color(1.0, 0.78, 0.45, 0.85 * a))
