class_name ProfileDialog
extends GiltModal
## The player's profile (owner, 9 Dec 2026): clicking the main menu's profile block (avatar and name) opens
## this Gilt modal over the dimmed menu. The chosen icon large at the left beside the name field, then the
## icons to pick from (PlayerProfile.icon_choices()), the chosen one ringed in pale gold. The name field holds the name in use (owner, 9 Dec 2026:
## the Steam persona pre-filled as its text until the player picks a name of their own; a saved name shows
## that name); the default stays its placeholder, so a field cleared is the default again. It opens without
## focusing the name field (the chosen icon holds the keyboard focus). Save writes both (PlayerProfile.save)
## and emits `saved`; the close button, Esc and the scrim keep the old choice. Its full-rect scrim stops
## the pointer (GiltModal), so the menu behind gets no hover. Owner, 9 Dec 2026, batch 4: it opens from the
## profile chooser (ProfileMenu: Profile, Customisation, Statistics), and Save, its one button, sits centred.
## Owner, 10 Dec 2026 (evening; card collection): the card icons mastery unlocked (tier 2: the card's art cropped round)
## are picked like the others. Owner, 14 Dec 2026, #12: one list, no header and no default portraits: the Steam avatar
## first (while Steam is up), then the card icons; past ROWS rows it scrolls; with nothing to pick there is no grid.
##
##   var d := ProfileDialog.new()
##   d.saved.connect(refresh_profile)
##   d.open(menu)

## Emitted after Save has written the choices (the dialog then closes).
signal saved

const PANEL_W := 600.0
## Icons per row of the picker.
const COLUMNS := 7
const CHOICE_PX := 56.0
const CHOICE_GAP := 14
const PREVIEW_PX := 72.0
## Rows of icons shown before they scroll.
const ROWS := 3

var name_field: GiltField
## The chosen icon large, beside the name.
var preview: GiltAvatar
## The picker's icons, in icon_choices() order.
var choices: Array[IconChoice] = []
## The icon id picked in the dialog (saved by Save).
var chosen_icon := ""
var save_button: GiltButton
## The icon grid (null when there is nothing to pick).
var icon_grid: GridContainer


func _init() -> void:
	super("", "Profile", Vector2(PANEL_W, 420), true)
	name = "ProfileDialog"
	scrim_closes = true
	chosen_icon = PlayerProfile.icon_id()
	body.add_theme_constant_override("separation", 22)
	var row := HBoxContainer.new()
	row.name = "Identity"
	row.add_theme_constant_override("separation", 20)
	body.add_child(row)
	preview = GiltAvatar.new(PlayerProfile.icon_texture(chosen_icon), PREVIEW_PX)
	preview.name = "Preview"
	preview.ring = Gilt.GOLD_L
	row.add_child(preview)
	name_field = GiltField.new(PlayerProfile.default_name(), "pencil", 300.0)
	name_field.name = "Name"
	name_field.max_length = PlayerProfile.NAME_MAX
	name_field.set_value(ProfileDialog.initial_name(PlayerProfile.custom_name(), PlayerProfile.default_name()))
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_field.text_submitted.connect(func(_t): save())
	row.add_child(name_field)
	var ids := PlayerProfile.icon_choices()
	if not ids.is_empty():
		icon_grid = GridContainer.new()
		icon_grid.name = "Icons"
		icon_grid.columns = COLUMNS
		icon_grid.add_theme_constant_override("h_separation", CHOICE_GAP)
		icon_grid.add_theme_constant_override("v_separation", CHOICE_GAP)
		icon_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		# A full row's width, so a short list starts at the left like a full one.
		icon_grid.custom_minimum_size.x = COLUMNS * CHOICE_PX + (COLUMNS - 1) * CHOICE_GAP
		for id in ids:
			var c := IconChoice.new(id, CHOICE_PX)
			c.pressed.connect(pick.bind(id))
			icon_grid.add_child(c)
			choices.append(c)
		if ceili(float(ids.size()) / COLUMNS) > ROWS:
			var sc := SmoothScroll.new()
			sc.name = "IconScroll"
			sc.theme = CollectionUi.scroll_theme()
			sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			# A peek of the next row says there is more.
			sc.custom_minimum_size.y = ROWS * CHOICE_PX + (ROWS - 1) * CHOICE_GAP + CHOICE_PX * 0.45
			var cc := CenterContainer.new()
			cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cc.add_child(icon_grid)
			sc.add_child(cc)
			body.add_child(sc)
		else:
			body.add_child(icon_grid)
	_mark()
	# Save is the footer's one button: centred (owner, 9 Dec 2026, batch 4; GiltModal centres a lone button).
	save_button = GiltButton.new("Save", "primary")
	save_button.name = "Save"
	EnterKey.flag(save_button)   # owner, 14 Dec 2026 (#21): Enter saves the profile
	save_button.custom_minimum_size = Vector2(200, 52)
	save_button.set_meta(Sfx.FAMILY_META, "primary")
	save_button.pressed.connect(save)
	footer.add_child(save_button)
	# The panel fits its content (the icon rows differ with and without Steam).
	panel_size.y = panel.get_combined_minimum_size().y


## The name field's text as the dialog opens: the player's own name `custom`, else the default name
## `default_name` (the Steam persona, or "Player" without Steam), pre-filled.
static func initial_name(custom: String, default_name: String) -> String:
	return custom if custom != "" else default_name


## Picks icon `id` (shown in the preview; saved by Save).
func pick(id: String) -> void:
	chosen_icon = id
	preview.texture = PlayerProfile.icon_texture(id)
	preview.queue_redraw()
	_mark()


## Writes the name and the picked icon, tells the menu (`saved`) and closes.
func save() -> void:
	PlayerProfile.save(name_field.text, chosen_icon)
	saved.emit()
	close()


## The picker's icon `id`, or null.
func choice_for(id: String) -> IconChoice:
	for c in choices:
		if c.icon_id == id:
			return c
	return null


func _mark() -> void:
	for c in choices:
		c.chosen = c.icon_id == chosen_icon


func open(parent: Node) -> GiltModal:
	super(parent)
	# No focus on the name field (owner, 9 Dec 2026): the chosen icon takes it, for the keys and the pad.
	var c := choice_for(chosen_icon)
	if c != null:
		c.grab_focus.call_deferred()
	return self


## One icon of the picker: the round portrait (or the user icon while Steam is still loading the avatar);
## hovered, focused or chosen it wears a pale-gold ring outside its own (chosen: solid and a soft glow).
class IconChoice:
	extends BaseButton

	var icon_id := ""
	var avatar: GiltAvatar
	var chosen := false:
		set(v):
			chosen = v
			queue_redraw()
	var _hot := false

	func _init(id: String, px: float) -> void:
		icon_id = id
		name = "Icon_" + id.replace(":", "_")
		custom_minimum_size = Vector2(px, px)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = ""
		avatar = GiltAvatar.new(PlayerProfile.icon_texture(id), px - 8.0)
		avatar.position = Vector2(4, 4)
		avatar.visible = avatar.texture != null
		add_child(avatar)
		set_meta(Sfx.FAMILY_META, "primary")
		mouse_entered.connect(func(): _hot = true; queue_redraw())
		mouse_exited.connect(func(): _hot = has_focus(); queue_redraw())
		focus_entered.connect(func(): _hot = true; queue_redraw())
		focus_exited.connect(func(): _hot = is_hovered(); queue_redraw())

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0
		if chosen:
			draw_circle(c, r, Color(Gilt.GOLD_HI, 0.3))
		if not avatar.visible:
			draw_circle(c, r - 4.0, Color("0f0c0b"))
			draw_arc(c, r - 4.75, 0.0, TAU, 64, Gilt.GOLD, 1.5, true)
			var ic := Gilt.icon("user")
			if ic != null:
				draw_texture_rect(ic, Rect2(c - Vector2(11, 11), Vector2(22, 22)), false, Gilt.GOLD)
		if chosen:
			draw_arc(c, r - 1.25, 0.0, TAU, 64, Gilt.GOLD_HI, 2.5, true)
		elif _hot:
			draw_arc(c, r - 1.0, 0.0, TAU, 64, Color(Gilt.GOLD_HI, 0.5), 1.0, true)
