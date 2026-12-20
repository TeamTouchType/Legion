class_name RunStat
extends RefCounted
## One figure of a campaign run: a gold icon and its value.


## `icon` is a Gilt icon name ("crown" the floor, "heart" HP, "coins" gold).
static func make(icon: String, value: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(Gilt.icon_rect(icon, 18.0, Gilt.GOLD))
	var l := Gilt.heading(value, 18, Gilt.IVORY, 2.0, false)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return h
