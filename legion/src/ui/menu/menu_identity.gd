class_name MenuIdentity
extends RefCounted
## Who is playing and what, as the main menu, its pages and the splash show it: the player's profile block, the foot that
## says who is logged in (or why Steam is off), the build version, and the LEGION wordmark's seat.

## The text size of the identity foot and the version.
const PX := 15
## The version's right edge: the top bar's right inset (the menu button's edge).
const VERSION_RIGHT := 48.0


## The player's profile of the main menu's top bar: the round avatar, then the name over the placeholder rank.
static func profile_block() -> HBoxContainer:
	var prof := HBoxContainer.new()
	prof.name = "Profile"
	prof.add_theme_constant_override("separation", 14)
	prof.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var av := GiltAvatar.new(PlayerProfile.avatar(), 44.0)
	av.name = "Avatar"
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prof.add_child(av)
	var txt := VBoxContainer.new()
	txt.add_theme_constant_override("separation", 2)
	txt.alignment = BoxContainer.ALIGNMENT_CENTER
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm := Gilt.heading(PlayerProfile.display_name(), 16, Gilt.IVORY, 1.0, false)
	nm.name = "PlayerName"
	txt.add_child(nm)
	var rk := Gilt.eyebrow(PlayerProfile.RANK_TEXT, 13, Gilt.GOLD, 1.5)
	rk.name = "Rank"
	txt.add_child(rk)
	txt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prof.add_child(txt)
	prof.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return prof


## The identity foot: with Steam up, who is logged in ("Logged in as Fergus"); without it, why it is off. The persona is
## read live, never stored.
static func foot() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "IdentityBlock"
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if SteamBridge.available():
		var who := Gilt.eyebrow("Logged in as %s" % SteamBridge.persona(), PX, Gilt.DIM, 2.0)
		who.name = "LoggedIn"
		box.add_child(who)
		return box
	var msg := Gilt.eyebrow(SteamBridge.describe(), PX, Gilt.DIM, 1.0)
	msg.name = "SteamState"
	box.add_child(msg)
	return box


## The build version ("v0.8.18") at the bottom right of the screen, on the identity foot's last line (`foot_y`: that
## line's top, from the top of the screen).
static func version_label(foot_y: float) -> Label:
	var v := Gilt.eyebrow("v%s" % SteamBridge.build_version(), PX, Gilt.DIM, 2.0)
	v.name = "BuildVersion"
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.anchor_left = 1.0
	v.anchor_right = 1.0
	v.anchor_top = 0.0
	v.anchor_bottom = 0.0
	v.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	v.offset_right = -VERSION_RIGHT
	v.offset_left = -VERSION_RIGHT - 240.0
	v.offset_top = foot_y
	v.offset_bottom = foot_y + v.get_combined_minimum_size().y
	return v


## The design sets the wordmark with a line height equal to its size (CSS 112px/112px): the glyphs sit higher in their box
## than a Label puts them. Raises the wordmark of logo block `block` (GiltLogo draws at the font's own line height) so its
## caps land where the design's do; the rule stays.
static func seat_logo(block: Control, px: int) -> void:
	var logo := block.get_node_or_null("Logo")
	if logo == null:
		return
	var f := Gilt.heading_font(10.0, 700)
	var lift := roundf((f.get_height(px) - px) / 2.0)
	for c in logo.get_children():
		(c as Control).position.y -= lift
