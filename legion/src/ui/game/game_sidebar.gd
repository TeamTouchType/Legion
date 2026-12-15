class_name GameSidebar
extends RefCounted
## Right-hand column of the match screen (Gilt field, owner 5 Dec 2026; field.png): framed Gilt panels,
## 12 px apart, 20 px from the window's top, right and bottom edges: the tabbed panel (F7, owner 7 Dec 2026:
## the Game log and Card details tabs, SideTabs) taking the height, and the turn panel at the bottom; the
## series summary between games. The panels fill whatever width the screen gives the column.

## The host screen this component works on.
var gs: GameScreen
## Root of the sidebar column.
var side_root: Control
## The turn number (J7) in Cinzel, under the eyebrow.
var turn_title: Label
## The eyebrow over it: whose turn ("YOUR TURN", "BEN'S TURN").
var turn_eyebrow: Label
## Secondary turn text.
var turn_note: Label
## Game and turn clock beside the turn title (C2).
var clock_view: DuelClockView
## Phase indicator.
var pips: PhasePips
## Turn-bar row: the phase button, or the state chip while a choice is pending.
var brow: HBoxContainer
## Advance-phase button (the primary Gilt banner button, field.png "GO TO BATTLE").
var phase_btn: Button
## #41 / B17 (owner, 7 Dec 2026): its "do this next" cue while nothing else is left to do is no box any more:
## the button's two lines breathe in glow (FieldButton.set_pulse). True while it shows.
var cta_on: bool = false
## The status line's arrow towards the prompt pane (shown while the choice is this player's).
var state_arrow: Control
## Chip showing the game state.
var state_chip: PanelContainer
## Text of the state chip.
var state_label: Label
## Series score panel.
var series_panel: Container
## Content of the series panel.
var series_box: VBoxContainer
## The turn panel (turn title, phase track, the main action); hidden between games (#49: it only
## echoed the modal's title there).
var turn_panel: Control
## The series medallion while no game is being played (#49).
var medallion: SeriesMedallion
## F7: the tabbed panel (Game log / Card details) and its component.
var tabs: SideTabs
var side_panel: Container
## The tabbed panel again under its former names (callers that showed / hid the two panels).
var details_panel: Container
## F7: the tutorial's slot at the top of the column (the tutorial card covers it, as it covered the log
## panel; shown only while a tutorial is attached, sized by the tutorial overlay). Named log_panel for the
## tutorial overlay, which places its card over it.
var log_panel: Control
## Hash of the series summary last rendered (0 forces a re-render).
var series_sig: int = 0
## FB-11 (owner, 3 Dec 2026): the red rim drawn over the phase button while it skips the Battle Phase
## (Instant Gratification, 228). No text explains it.
var blocked_rim: BlockedRim
## FB-11: "game:turn:seat" of the turn whose Battle Phase was seen blocked, so the Battle capsule stays
## struck out in that turn's Recovery Phase.
var _blocked_key: String = ""
## The next_phase label of the Setup Phase when the Battle Phase is skipped (MatchView.actions_for).
const RECOVERY_LABEL := "Go to Recovery"
## B26: the turn panel's padding above and below (px; the panel's ornament diamonds sit on its edge), the gap
## between its rows and the turn number's size.
const TURN_PAD := 12.0
const TURN_SEP := 9
const TURN_TITLE_PX := 28
## Gap between the turn titles and the timer box in the turn panel's title row (px).
const TITLE_ROW_SEP := 10
## D11 (owner, 7 Dec 2026, third list): the eyebrow's looks from its full size down to the smallest, as
## [font px, tracking px]. fit_eyebrow takes the first one whose text fits beside the timer box, so "YOUR TURN"
## keeps the first and "OPPONENT'S TURN" shrinks only as far as it must. Past the last one the label's
## ellipsis takes over (a very long player name).
const EYEBROW_STEPS := [[12, 4.0], [12, 3.0], [11, 3.0], [11, 2.0], [10, 2.0], [10, 1.5], [9, 1.5], [9, 1.0]]


## FB-11: the phase button's warning while it skips the Battle Phase. Owner, 11 Dec 2026: "This button should not have
## the red border but instead the top and bottom glow should be red when it's a warning": nothing is drawn over the
## button any more; while this marker is visible its parent's hairlines and glow show red (FieldButton.set_warning).
class BlockedRim extends Control:
	func _init() -> void:
		name = "BlockedRim"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		visible = false
		visibility_changed.connect(func():
			var b := get_parent() as Button
			if b != null:
				FieldButton.set_warning(b, visible))


func _init(screen: GameScreen) -> void:
	gs = screen


## Builds the sidebar column (with the details and log panels of their components).
func build() -> void:
	side_root = Control.new()
	side_root.name = "Sidebar"
	side_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gs.add_child(side_root)
	var col := VBoxContainer.new()
	col.name = "Column"
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 0
	col.offset_right = -FieldGeo.SIDE_RIGHT
	col.offset_top = FieldGeo.LOG_Y
	col.offset_bottom = -FieldGeo.SIDE_RIGHT
	col.add_theme_constant_override("separation", int(FieldGeo.SIDE_GAP))
	side_root.add_child(col)
	# Turn panel (field.png "Turn Panel"): eyebrow and turn number with the timer box at the right, the
	# phase segments, then the primary action. B26 (owner, 7 Dec 2026, second list): less vertical padding
	# (TURN_PAD above and below, TURN_SEP between the rows, the height its content needs) and a bigger turn
	# number (TURN_TITLE_PX); the timer box is bigger inside (DuelClockView).
	var tp := GiltPanel.new(Vector4(20, TURN_PAD, 20, TURN_PAD), true)
	tp.name = "TurnPanel"
	turn_panel = tp
	col.add_child(tp)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", TURN_SEP)
	tp.add_child(tv)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", TITLE_ROW_SEP)
	tv.add_child(title_row)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 2)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(titles)
	turn_eyebrow = Gilt.eyebrow("", 12, Gilt.GOLD, 4.0)
	turn_eyebrow.clip_text = true
	turn_eyebrow.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	titles.add_child(turn_eyebrow)
	turn_title = Gilt.heading("", TURN_TITLE_PX, Gilt.IVORY, 3.0)
	turn_title.clip_text = true
	titles.add_child(turn_title)
	clock_view = DuelClockView.new()
	clock_view.visible = false
	title_row.add_child(clock_view)
	pips = PhasePips.new()
	tv.add_child(pips)
	brow = HBoxContainer.new()
	brow.add_theme_constant_override("separation", 6)
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_child(brow)
	phase_btn = FieldButton.primary("", 16)
	phase_btn.name = "PhaseButton"
	phase_btn.custom_minimum_size = Vector2(0, 52)
	phase_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phase_btn.pressed.connect(func(): gs.request_next_phase())
	brow.add_child(phase_btn)
	blocked_rim = BlockedRim.new()
	phase_btn.add_child(blocked_rim)
	# Status line (NOT a button, design review #40): shown instead of the phase button while a choice
	# is pending or it is not this player's move: an ink well with italic text; when the choice is the
	# player's, a gold arrow bobs towards the prompt panel on the left.
	state_chip = PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Gilt.INK
	cs.border_color = Gilt.LINE_SOFT
	cs.set_border_width_all(1)
	cs.set_corner_radius_all(3)
	cs.anti_aliasing = true
	cs.content_margin_left = 12
	cs.content_margin_right = 12
	state_chip.add_theme_stylebox_override("panel", cs)
	state_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	state_chip.custom_minimum_size = Vector2(0, 52)
	state_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state_chip.visible = false
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	srow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state_chip.add_child(srow)
	state_arrow = PromptArrow.new()
	state_arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(state_arrow)
	state_label = Gilt.eyebrow("", 16, Gilt.MUTED, 1.0)
	state_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	state_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	state_label.clip_text = true
	state_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	srow.add_child(state_label)
	brow.add_child(state_chip)
	turn_note = Gilt.body("", 13, Color("ff9ff3"), true)
	turn_note.visible = false
	tv.add_child(turn_note)
	# Series summary (deck selection, rewards, between games, series over)
	series_panel = GameUi.gilt_panel()
	series_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(series_panel)
	series_box = VBoxContainer.new()
	series_box.add_theme_constant_override("separation", 6)
	series_panel.add_child(series_box)
	# F7: one tabbed panel for the log and the card details, above the turn panel.
	tabs = SideTabs.new(gs)
	side_panel = tabs.build(col)
	details_panel = side_panel
	gs.game_log.build(tabs.page(SideTabs.LOG))
	gs.details.build(tabs.page(SideTabs.DETAILS))
	log_panel = Control.new()
	log_panel.name = "TutorialSlot"
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.visible = false
	col.add_child(log_panel)
	col.move_child(log_panel, 0)
	col.move_child(side_panel, 1)
	col.move_child(tp, col.get_child_count() - 1)


## Pins the column to the right edge (field.png: x 1268 on the 1600 frame).
func layout(w: float, h: float) -> void:
	side_root.scale = Vector2(gs.side_k, gs.side_k)
	side_root.position = Vector2(w - gs.sidebar_w, 0)
	side_root.size = Vector2(GameScreen.SIDEBAR_W, h / gs.side_k)


## F7: true while a tutorial overlay is attached to the screen (its card then takes the tutorial slot).
func tutorial_on() -> bool:
	for c in gs.get_children():
		if c is TutorialOverlay and not c.is_queued_for_deletion():
			return true
	return false


## Turn panel: whose turn, phase pips and the phase button (or the state chip while a choice is
## pending); between games only the stage title. Also drives the wait notice.
func render_turnbar() -> void:
	var view := gs.view
	var mv := gs.mv
	var stage: String = view.get("stage", "")
	var in_game := not mv.is_empty() and stage == "game"
	pips.visible = in_game
	brow.visible = in_game
	# F7: the details tab needs a game or a draft, the log tab a match; the panel shows while either does.
	var details_ok := in_game or gs.details.is_drafting() or gs.reviewing()   # group M: the final board is read too
	var log_ok := not mv.is_empty()
	tabs.set_available(SideTabs.LOG, log_ok)
	tabs.set_available(SideTabs.DETAILS, details_ok)
	side_panel.visible = details_ok or log_ok
	var tut := tutorial_on()
	if log_panel.visible != tut:
		log_panel.visible = tut
		if not tut:
			log_panel.custom_minimum_size = Vector2.ZERO
	series_panel.visible = not in_game
	gs.menu.update_conn()
	var clk := DuelClock.for_view(view) if in_game else null
	if clk != null:
		clk.observe(view)
	if clock_view.clock != clk:
		clock_view.set_clock(clk)
	turn_panel.visible = in_game
	if not in_game:
		# Between games / before the first game nothing of the finished game's turn state is shown.
		turn_title.text = gs.overlays.stage_title(stage) if stage != "" else "Series"
		turn_eyebrow.text = ""
		turn_note.visible = false
		return
	var owner_name: String = gs.pv(mv["active"])["name"]
	# J7 (owner, 22 Oct): the turn number only; the player plates already mark whose turn it is, and
	# the name ran into the clock.
	turn_title.text = "Turn %d" % mv["turn"]
	turn_eyebrow.text = turn_eyebrow_text(int(mv["active"]))
	# D11: the eyebrow is fitted to the room the timer box leaves it (tighter, then smaller, only as needed).
	var look := fit_eyebrow(turn_eyebrow.text, eyebrow_room())
	turn_eyebrow.add_theme_font_override("font", Gilt.label_font(float(look[1])))
	turn_eyebrow.add_theme_font_size_override("font_size", int(look[0]))
	pips.phase = mv["phase"]
	pips.queue_redraw()
	var pd := gs.pending()
	var label := ""
	var ok := false
	var tip := ""
	for a in mv.get("actions", []):
		if a["t"] == "next_phase":
			label = a["label"]
			ok = a["ok"]
			tip = a["reason"]
	var blocked := battle_blocked_now(mv, label)
	pips.battle_blocked = blocked
	blocked_rim.visible = skips_battle(mv, label, gs.me(), gs.is_spectator())
	FieldButton.set_warning(phase_btn, blocked_rim.visible)   # #22: set here too, not only on a visibility signal
	blocked_rim.queue_redraw()
	var chip := ""
	var chip_mine := false
	var spec := gs.is_spectator()
	var actor: String = gs.pv(int(pd.get("player", mv["active"])))["name"] if not pd.is_empty() else owner_name
	if spec:
		# A2: a spectator is told who is acting; there is never a button to press.
		if mv["winner"] != -1:
			chip = "Game over"
		elif not pd.is_empty():
			chip = ("%s is responding…" if pd["kind"] == "trap_response" else "%s is choosing…") % actor
		elif mv["resolving"]:
			chip = "Resolving…"
		else:
			chip = "Watching…"   # the eyebrow names whose turn it is
		state_chip.visible = true
		phase_btn.visible = false
		state_label.text = chip
		state_label.add_theme_color_override("font_color", UIStyle.MUTED)
		state_arrow.visible = false
		var waiting_s: bool = not pd.is_empty() and mv["winner"] == -1
		gs.prompt.show_wait(chip if waiting_s else "")
		turn_note.text = ""   # N batch 16 Nov: no Sneaky Snunday note by the phase button
		turn_note.visible = false
		return
	if mv["winner"] != -1:
		chip = "Game over"
	elif not pd.is_empty():
		var resp: bool = pd["kind"] == "trap_response"
		if pd["mine"]:
			chip_mine = true
			chip = "Your response" if resp else choice_chip(String(pd["kind"]), gs.selection.board_targeting())
		else:
			chip = "Opponent is responding…" if resp else "Opponent is choosing…"
	elif mv["active"] != gs.me():
		chip = "Waiting…"   # the eyebrow above already names whose turn it is
	elif mv["resolving"]:
		chip = "Resolving…"
	elif label == "":
		chip = "Please wait…"
	if mv["active"] == gs.me() and mv["first_turn"] and ok:
		tip = "No Battle Phase on the first turn."
	state_chip.visible = chip != ""
	phase_btn.visible = chip == ""
	var waiting: bool = not pd.is_empty() and not pd["mine"] and mv["winner"] == -1
	gs.prompt.show_wait((("Opponent is responding…" if pd["kind"] == "trap_response" else "Opponent is choosing…") if waiting else ""))
	state_label.text = chip
	state_label.add_theme_color_override("font_color", UIStyle.TEXT if chip_mine else UIStyle.MUTED)
	state_arrow.visible = chip_mine
	phase_btn.text = label.trim_suffix(" Phase")   # field.png: "GO TO BATTLE"
	phase_btn.disabled = not ok
	set_cta(chip == "" and ok and nothing_left(mv.get("actions", [])))
	phase_btn.tooltip_text = tip
	# N batch 16 Nov: the owner removed the Sneaky Snunday note ("all ATK/DEF gains and losses are
	# reversed this turn") by the phase button; the label stays for any future turn note.
	var note := ""
	turn_note.text = note
	turn_note.visible = note != ""


## D11: the width (px, sidebar-local) the turn eyebrow has: the turn panel's content width less the timer box
## and the row's gap when the clock shows. The sidebar is never scaled (GameScreen.side_k is 1), so this is
## the same at every window size.
func eyebrow_room() -> float:
	var pad := (turn_panel as GiltPanel).padding
	var w := GameScreen.SIDEBAR_W - FieldGeo.SIDE_RIGHT - pad.x - pad.z
	if clock_view.visible:
		w -= maxf(clock_view.custom_minimum_size.x, clock_view.size.x) + TITLE_ROW_SEP
	return w


## D11: the eyebrow's [font px, tracking px] for `text` in `room` px: the first of EYEBROW_STEPS whose text
## fits, measured with the eyebrow's face; the last step when none does.
static func fit_eyebrow(text: String, room: float) -> Array:
	for st in EYEBROW_STEPS:
		var f := Gilt.label_font(float(st[1]))
		if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(st[0])).x <= room:
			return st
	return EYEBROW_STEPS[EYEBROW_STEPS.size() - 1]


## #41 / B17: shows or stops the phase button's "do this next" cue (its lines breathe in glow).
func set_cta(on: bool) -> void:
	cta_on = on
	FieldButton.set_pulse(phase_btn, on)


## The turn panel's eyebrow for active seat `active`: "YOUR TURN", or "<NAME>'S TURN" (the opponent's, or
## either player's for a spectator).
func turn_eyebrow_text(active: int) -> String:
	if active == gs.me() and not gs.is_spectator():
		return "YOUR TURN"
	if not gs.is_spectator():
		return "OPPONENT'S TURN"
	return ("%s turn" % GameCore.possessive(String(gs.pv(active)["name"]))).to_upper()


## FB-11: true while the local player's own turn skips its Battle Phase (Instant Gratification). Read
## from the view's `battle_blocked` when the authority sends it, else from the Setup Phase's next_phase
## label (`next_label`: "Go to Recovery" after turn 1 only when the Battle Phase is blocked), and kept
## for the rest of that turn (its Recovery Phase). Never for a spectator or the opponent's turn, except the game's
## first turn (owner, 9 Dec 2026, batch 4): it never has a Battle Phase, so its Battle capsule is crossed out for
## everyone watching.
func battle_blocked_now(mv: Dictionary, next_label: String) -> bool:
	if not mv.is_empty() and bool(mv.get("first_turn", false)):
		return true
	if gs.is_spectator() or mv.is_empty() or int(mv.get("active", -1)) != gs.me():
		return false
	var key := "%s:%d:%d" % [str(gs.view.get("game_no", "")), int(mv.get("turn", 0)), int(mv["active"])]
	var phase := String(mv.get("phase", ""))
	var now := false
	if mv.has("battle_blocked"):
		now = bool(mv["battle_blocked"])
	elif phase == "main1":
		now = not bool(mv.get("first_turn", false)) and next_label == RECOVERY_LABEL
	elif phase == "main2":
		now = key == _blocked_key
	if now:
		_blocked_key = key
	return now


## Owner, 14 Dec 2026 (#22): "The next phase button ... should only have the red glow when you are going straight to
## recovery phase": true only while pressing the phase button (`label`, its next_phase action) takes me from my own
## Setup Phase straight to the Recovery Phase (the game's first turn, a turn whose Battle Phase is blocked). Never in
## the Battle or Recovery Phase, on the opponent's turn, or for a spectator.
static func skips_battle(mv: Dictionary, label: String, me: int, spectator: bool) -> bool:
	if mv.is_empty() or spectator or int(mv.get("active", -1)) != me:
		return false
	return String(mv.get("phase", "")) == "main1" and label == RECOVERY_LABEL


## The turn panel's chip for my own pending choice of `kind` (not a trap response): a zone choice
## (kind "slot": placing a summon, Hypnotise's L9 zone pick) reads "Choose a zone", a pick on the
## board or in a pile `picking` reads "Choose a target", anything else "Your choice".
static func choice_chip(kind: String, picking: bool) -> String:
	if kind == "slot":
		return "Choose a zone"
	return "Choose a target" if picking else "Your choice"


## #41: true when none of `actions` is a legal play other than moving on (stance changes and
## sacrifices are always open in Main 1 and do not count, as for the ready marks).
static func nothing_left(actions: Array) -> bool:
	for a in actions:
		if bool(a.get("ok", false)) and String(a.get("t", "")) in GameBoardView.READY_KINDS:
			return false
	return true


## Sidebar summary shown instead of the turn/log panels while no game is being played.
func render_series() -> void:
	var view := gs.view
	if view.is_empty() or view.get("stage", "") == "game":
		return
	var stage: String = view.get("stage", "")
	var sig := hash([stage, view.get("scores"), view.get("history"), view.get("deck_ready"), view.get("names"), view.get("best_of"), view.get("you"), view.get("game_no")])
	if sig == series_sig:
		return
	series_sig = sig
	GameUi.clear(series_box)
	if GameMenu.is_campaign(view):
		_render_campaign(view)
		return
	series_box.add_child(GameUi.gilt_header("Series"))
	var names: Array = view["names"]
	var history: Array = view.get("history", [])
	# #49: the Best-of medallion with one socket per game (won / lost gems, the next one breathing).
	var res := []
	for h in history:
		res.append(0 if int(h["winner"]) == gs.me() else 1)
	medallion = SeriesMedallion.new().setup(int(view.get("best_of", 3)), res, -1 if stage == "over" else history.size())
	medallion.name = "SeriesMedallion"
	# L26: the gems in each player's seat colour (the menu's scoreboard and lobby list use them too).
	medallion.colors = [SeriesResults.SEAT_COLORS[gs.me()], SeriesResults.SEAT_COLORS[1 - gs.me()]]
	series_box.add_child(_gap(UIStyle.sp("sm")))
	series_box.add_child(medallion)
	series_box.add_child(_gap(UIStyle.sp("lg")))
	for p in 2:
		series_box.add_child(_seat_plate(p, String(names[p]) + ("  (you)" if p == gs.me() and not gs.is_spectator() else ""), int(view["scores"][p]), stage, bool(view["deck_ready"][p])))
	if not history.is_empty():
		series_box.add_child(_gap(UIStyle.sp("md")))
		series_box.add_child(GameUi.gilt_header("Games"))
	# L26: one row per game, its gem in the winner's colour (it was a plain line of text).
	for h in history:
		var w := int(h["winner"])
		series_box.add_child(SeriesResults.game_row(int(h["game"]), w, String(names[w]), int(h.get("turns", 0)),
			bool(h.get("forfeit", false)), w == gs.me() and not gs.is_spectator()))


## A campaign room has no series (design review 1, 9 Dec 2026: never "Best of 1"): the panel shows the run's floor,
## the crown and "n / 12" of the map and the run's other screens.
func _render_campaign(view: Dictionary) -> void:
	series_box.add_child(GameUi.gilt_header("Campaign"))
	var c: Dictionary = view.get("campaign", {})
	if int(c.get("floors", 0)) <= 0:
		return
	var stat := MainMenu._run_stat("crown", "%d / %d" % [maxi(1, int(c.get("floor", 1))), int(c.get("floors", 0))])
	stat.name = "CampaignFloor"
	stat.alignment = BoxContainer.ALIGNMENT_CENTER
	series_box.add_child(_gap(UIStyle.sp("md")))
	series_box.add_child(stat)


# ---------------------------------------------------------------- L26 series scoreboard

## Model signature last given to the scoreboard (an unchanged view never touches it).
var _sb_sig: int = 0


## L26: keeps the series scoreboard current (M4: it lives in the in-game menu). Hidden outside a
## series (best of 1, the tutorial). A game just won is held back until the victory / defeat
## presentation has played; then, if the menu is open, the point pops in a beat after the series
## modal opens (with its cue); with the menu closed it is simply shown, so no cue plays for a plaque
## nobody can see.
func update_scoreboard() -> void:
	var sb: SeriesScoreboard = gs.menu.scoreboard if gs.menu != null else null
	if sb == null:
		return
	var view := gs.view
	if not SeriesResults.shows_for(view):
		sb.visible = false
		_sb_sig = 0
		return
	var key := String(view.get("save_id", ""))
	var same_series := sb.series_key == key and not sb.m.is_empty()
	if same_series and gs.fx != null and gs.fx.game_end_hold:
		return
	var md := SeriesResults.model(view, gs.me())
	var sig := hash([key, md])
	sb.visible = true
	if sig == _sb_sig:
		return
	_sb_sig = sig
	var before: int = (sb.m["results"] as Array).size() if same_series else -1
	var now: int = (md["results"] as Array).size()
	var hist: Array = view.get("history", [])
	if before >= 0 and now == before + 1 and int(sb.m.get("me", -1)) == int(md["me"]) and not bool(hist[-1].get("forfeit", false)) \
			and sb.is_visible_in_tree():
		var seat := int(md["results"][-1])
		sb.hold_point(md, seat)
		var tw := gs.create_tween()
		tw.tween_interval(UIStyle.dur(SCORE_POP_DELAY))
		tw.tween_callback(func():
			if is_instance_valid(sb) and sb.series_key == key and (sb.m["results"] as Array).size() == now:
				sb.pop_point(seat))
		return
	sb.show_model(md, key)


## L26: seconds from the series modal opening to the new point popping in.
const SCORE_POP_DELAY := 0.55


## A fixed vertical gap of `h` px.
static func _gap(h: float) -> Control:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


## One player of the series (#49): an F3 well with the name and score, and in the deck choice a
## status line: "Choosing a deck" with the waiting dots, or "Deck ready" with a tick.
func _seat_plate(p: int, title: String, score: int, stage: String, ready: bool) -> Control:
	var well := UIStyle.inset(UIStyle.PANEL_INK, 0.25)
	(well.get_theme_stylebox("panel") as StyleBox).content_margin_left = UIStyle.sp("md")
	(well.get_theme_stylebox("panel") as StyleBox).content_margin_right = UIStyle.sp("md")
	well.name = "SeatPlate%d" % p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", UIStyle.sp("xs"))
	well.add_child(v)
	var row := HBoxContainer.new()
	v.add_child(row)
	var nm := UIStyle.label(title, 17, UIStyle.TEXT, false, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(nm)
	row.add_child(UIStyle.label(str(score), 24, UIStyle.GOLD, false, true))
	if stage == "decks":
		if ready:
			# K2 (owner, 23 Oct): the house tick medallion before the line, not a text tick.
			var ready_row := HBoxContainer.new()
			ready_row.name = "DeckReady"
			ready_row.add_theme_constant_override("separation", UIStyle.sp("sm"))
			var tick := TickMedallion.new(UIStyle.GOOD, 20.0)
			tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ready_row.add_child(tick)
			var lbl := UIStyle.label("Deck ready", 14, UIStyle.GOOD)
			lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ready_row.add_child(lbl)
			v.add_child(ready_row)
		else:
			var dots := WaitingDots.new("Choosing a deck", 14, UIStyle.MUTED)
			dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			v.add_child(dots)
	return well


## Gold chevron pointing left (towards the prompt pane), bobbing 4 px on a 1.2 s loop; still under
## reduce motion. Design review #40.
class PromptArrow extends Control:
	const BOB_PX := 4.0
	const PERIOD := 1.2

	func _init() -> void:
		custom_minimum_size = Vector2(18, 18)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED:
			set_process(is_visible_in_tree() and not UIStyle.reduce_motion)

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var off := 0.0
		if not UIStyle.reduce_motion:
			off = -BOB_PX * (0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 1000.0 / PERIOD * TAU))
		var c := size / 2.0 + Vector2(off + 2.0, 0)
		var pts := PackedVector2Array([c + Vector2(4, -7), c + Vector2(-5, 0), c + Vector2(4, 7)])
		draw_polyline(pts, Color(UIStyle.GOLD, 0.3), 6.0, true)
		draw_polyline(pts, UIStyle.GOLD_HI, 2.4, true)
