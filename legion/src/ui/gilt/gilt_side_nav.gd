class_name GiltSideNav
extends Control
## The menu sub-screen chrome (giltlib `sideNav`): the logo block at (120, 110), a crumb ("< OPTIONS")
## and the sub-level items at (120, 318), and the identity foot at (120, 948) ("Logged in as Fergus · v0.9.4").
## The active item has a gold wash fading right and a 2 px gold bar on its left.

signal item_pressed(index: int)
signal back_pressed

var items: Array[GiltNavItem] = []
var crumb: GiltButton
var foot: Label
var _list: VBoxContainer


func _init(crumb_text: String, names: Array, active: int = -1) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "SideNav"
	var logo := GiltLogo.block(72, 14, 360.0, 6.0, 10.0, 10)
	logo.position = Vector2(120, 110)
	logo.size = Vector2(440, 0)
	add_child(logo)
	_list = VBoxContainer.new()
	_list.name = "Items"
	_list.add_theme_constant_override("separation", 4)
	_list.position = Vector2(120, 318)
	_list.custom_minimum_size = Vector2(360, 0)
	add_child(_list)
	crumb = GiltButton.new(crumb_text, "ghost", "chevron-left", 14)
	crumb.caps = true
	crumb.track = 4.0
	crumb.text_color = Gilt.MUTED
	crumb.name = "Crumb"
	crumb.pressed.connect(func(): back_pressed.emit())
	var cw := MarginContainer.new()
	cw.add_theme_constant_override("margin_bottom", 14)
	cw.add_child(crumb)
	crumb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_list.add_child(cw)
	for i in names.size():
		var it := GiltNavItem.new(String(names[i]), "", i == active)
		var idx := i
		it.pressed.connect(func(): item_pressed.emit(idx))
		_list.add_child(it)
		items.append(it)
	foot = Gilt.eyebrow(identity_line(), 13, Gilt.DIM, 2.0)
	foot.name = "Foot"
	foot.position = Vector2(120, 948)
	add_child(foot)


## "Logged in as <name> · v<version>" (or just the version without Steam).
static func identity_line() -> String:
	var v := "v" + SteamBridge.build_version()
	if SteamBridge.available():
		return "Logged in as %s  ·  %s" % [PlayerProfile.display_name(), v]
	return v


func set_active(i: int) -> void:
	for k in items.size():
		items[k].active = k == i
