class_name TooltipGuard
extends Node
## O9 follow-up (owner feedback 7 Dec 2026, "the effect buttons sometimes do not activate; it takes several
## presses"): keeps every tooltip off the mouse pointer, on every screen.
##
## Root cause: Godot shows a tooltip in an embedded PopupPanel window placed at the pointer plus
## `display/mouse_cursor/tooltip_position_offset`. Our TooltipPanel styleboxes (GiltTheme, UIStyle) carry a
## soft shadow, and the window grows by that shadow, so with the default 10 px offset its rect started
## exactly under the pointer. The window then took the next click (mouse passthrough does not help an
## embedded window there) and the button under it never got it; the second click, with the tooltip gone,
## worked. Two parts fix it: the project's tooltip offset is (16, 20), clear of the shadow, and this guard
## moves any tooltip window whose rect still covers the pointer (one that Godot flipped or pushed against a
## screen edge) to a spot beside it.
##
## Installed once per scene tree by Sfx.install_button_sounds (which every screen's buttons call).

## Gap (px) kept between the pointer and a moved tooltip window.
const GAP := Vector2(16, 20)

static var _guard: TooltipGuard
## The pointer's last position in the root viewport (from the input this node sees first).
var pointer := Vector2(-1, -1)


## Starts watching the scene tree for tooltip windows (idempotent): a node in the root that follows the
## pointer and checks each tooltip window as Godot adds it.
static func install() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null or (_guard != null and is_instance_valid(_guard)):
		return
	_guard = TooltipGuard.new()
	_guard.name = "TooltipGuard"
	tree.node_added.connect(_guard._on_node_added)
	tree.root.add_child.call_deferred(_guard)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer = (event as InputEventMouse).position


func _on_node_added(n: Node) -> void:
	if n is PopupPanel and (n as Window).theme_type_variation == &"TooltipPanel":
		# Godot sizes and places the window right after adding it: check once that is done.
		_keep_off_pointer.call_deferred(n)


func _keep_off_pointer(w: Window) -> void:
	if not is_instance_valid(w) or not w.is_inside_tree():
		return
	var tip_owner := w.get_parent()        # the Control whose tooltip it is; its viewport embeds the window
	if tip_owner == null:
		return
	var vp: Viewport = tip_owner.get_viewport()
	if vp == null:
		return
	var p := pointer if pointer.x >= 0.0 else vp.get_mouse_position()
	var at := clear_position(Rect2(w.position, w.size), p, vp.get_visible_rect())
	if at != w.position:
		w.position = at


## Top-left for a tooltip window `r` so it never covers pointer `p` inside `view`: unchanged when it is
## already clear of the pointer, else below-right of it, else above-left, else beside it, clamped to
## `view` (a corner of the screen keeps it beside the pointer, not over it).
static func clear_position(r: Rect2, p: Vector2, view: Rect2) -> Vector2i:
	if not r.grow(1.0).has_point(p):
		return Vector2i(r.position)
	var sz := r.size
	var x := p.x + GAP.x
	if x + sz.x > view.end.x:
		x = p.x - GAP.x - sz.x
	var y := p.y + GAP.y
	if y + sz.y > view.end.y:
		y = p.y - GAP.y - sz.y
	x = clampf(x, view.position.x, maxf(view.position.x, view.end.x - sz.x))
	y = clampf(y, view.position.y, maxf(view.position.y, view.end.y - sz.y))
	if Rect2(Vector2(x, y), sz).grow(1.0).has_point(p):
		# Too big to sit beside the pointer in both directions: put it fully above (or below) it.
		y = p.y - GAP.y - sz.y if p.y - GAP.y - sz.y >= view.position.y else p.y + GAP.y
	return Vector2i(roundi(x), roundi(y))
