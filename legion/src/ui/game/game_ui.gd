class_name GameUi
extends RefCounted
## Small stateless builders shared by the match screen's components.


## Frees every child of `node` (removed at once so layouts update this frame).
static func clear(node: Node) -> void:
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


## Wraps `inner` in a margin so hover glow / scale of buttons near the edge of a scrolling panel
## is not clipped by the scroll area (user feedback).
static func glow_room(inner: Control, px: int) -> MarginContainer:
	var mc := MarginContainer.new()
	mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(side, px)
	mc.add_child(inner)
	return mc


## A Gilt sidebar panel (field.png Game Log / Card Details / Turn Panel): the framed GiltPanel with
## 20 / 18 px padding and the top and bottom ornament diamonds.
static func gilt_panel() -> GiltPanel:
	var p := GiltPanel.new(Vector4(20, 18, 20, 18), true)
	return p


## The Gilt section header of a sidebar panel: Cormorant italic capitals, gold, 4 px tracking (13 px).
static func gilt_header(text: String) -> Label:
	return Gilt.eyebrow(text.to_upper(), 13, Gilt.GOLD, 4.0)


## Gives a card widget a fixed display size (pivot centred for hover scaling).
static func resize_card(w: CardWidget, sz: Vector2) -> void:
	w.custom_minimum_size = sz
	w.size = sz
	w.pivot_offset = sz / 2.0


## Makes a passive display subtree click-through (rows handle the click themselves).
static func ignore_mouse(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in n.get_children():
		ignore_mouse(ch)
