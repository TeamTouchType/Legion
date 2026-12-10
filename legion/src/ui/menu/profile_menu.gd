class_name ProfileMenu
extends GiltModal
## The profile chooser (owner, 9 Dec 2026, batch 4: "when a player clicks their profile they should have an
## intermediary modal that has three options profile, customisation, and statistics"). Clicking the main menu's
## profile block (avatar and name) opens this small Gilt modal over the dimmed menu: the player's round avatar
## and name centred at the top, the Gilt rule, then three rows (their icons and labels centred as a block) in the
## cog dropdown's style (Lucide icon and
## Cinzel label; the gold wash and bar while hovered or focused): Profile, Customisation, Statistics. Choosing
## a row closes the chooser and emits `chosen`; the menu then opens the profile dialog, the Customisation panel
## or the Statistics panel (each closes back to the menu). Esc and a click on the scrim close it; Up / Down
## move the keyboard focus through the rows, Enter picks.
##
##   var m := ProfileMenu.new()
##   m.chosen.connect(func(id): ...)   # "profile", "customisation", "history" or "stats"
##   m.open(menu)

## Emitted with the row's id when a row is picked (the chooser closes itself).
signal chosen(id: String)

## The rows: [label, id, icon] (the cog dropdown's icons for the sections it used to hold).
## Owner, 10 Dec 2026 (b), #13: History (the game history page, HistoryScreen) above Statistics.
const ITEMS := [["Profile", "profile", "user"], ["Customisation", "customisation", "image"],
	["History", "history", "history"], ["Statistics", "stats", "trophy"]]
const PANEL_W := 360.0
const AVATAR_PX := 64.0
const NAME_PX := 24

## The rows, in ITEMS order.
var rows: Array[GiltDropdown.Row] = []
var avatar: GiltAvatar


func _init() -> void:
	super("", PlayerProfile.display_name(), Vector2(PANEL_W, 320), false)
	name = "ProfileMenu"
	scrim_closes = true
	center_head()
	title_label.add_theme_font_size_override("font_size", NAME_PX)
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.clip_text = true
	var hl := title_label.get_parent() as VBoxContainer
	hl.add_theme_constant_override("separation", 12)
	avatar = GiltAvatar.new(PlayerProfile.avatar(), AVATAR_PX)
	avatar.name = "Avatar"
	avatar.ring = Gilt.GOLD_L
	avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hl.add_child(avatar)
	hl.move_child(avatar, 0)
	body.add_theme_constant_override("separation", 2)
	var w := PANEL_W - panel.padding.x - panel.padding.z
	for it in ITEMS:
		var r := GiltDropdown.Row.new(String(it[0]), String(it[1]), String(it[2]))
		r.custom_minimum_size.x = w
		r.set_meta(Sfx.FAMILY_META, "primary")
		r.pressed.connect(pick.bind(r.id))
		body.add_child(r)
		rows.append(r)
	# The column of icons and labels sits centred as a block (design review M6): every row starts where the widest
	# row's content would start if it were centred; the labels stay left-aligned within the block.
	var block := 0.0
	for r in rows:
		block = maxf(block, r.content_width() - 2.0 * GiltDropdown.Row.INSET)
	for r in rows:
		r.inset = maxf(GiltDropdown.Row.INSET, roundf((w - block) / 2.0))
	panel_size.y = ceilf(panel.get_combined_minimum_size().y)


## Picks row `id` as a click would: closes the chooser, then emits `chosen`.
func pick(id: String) -> void:
	if _closing:
		return
	close()
	chosen.emit(id)


## The row of `id`, or null.
func row_for(id: String) -> GiltDropdown.Row:
	for r in rows:
		if r.id == id:
			return r
	return null


## Esc closes it; Up / Down move the focus through the rows (the first press lands on the first or last row).
func _unhandled_input(e: InputEvent) -> void:
	if _closing or locked:
		return
	if e.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("ui_down") or e.is_action_pressed("ui_up"):
		var at := -1
		for i in rows.size():
			if rows[i].has_focus():
				at = i
		var step := 1 if e.is_action_pressed("ui_down") else -1
		var nxt := (0 if step == 1 else rows.size() - 1) if at == -1 else posmod(at + step, rows.size())
		rows[nxt].grab_focus()
		get_viewport().set_input_as_handled()
