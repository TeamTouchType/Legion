class_name EnterKey
extends Node
## Owner, 14 Dec 2026 (#21): "Pressing enter on any modal or screen should select the main button option if there is
## one, like rest site should select finish, gem rewards it should claim etc etc". One mechanism for every screen:
##
## - A SCOPE is a modal or screen page that answers Enter: every GiltModal joins by itself; any other overlay or page
##   (SeriesPage, the spin screen, the prompt's big card list) calls `EnterKey.scope(self)`.
## - A screen names its MAIN BUTTON with `EnterKey.flag(button)` (optionally a rank: the highest-ranked flagged button
##   that is shown wins, so an open picker's action outranks the page's Finish).
## - An Accept key (KeyBinds: Space or Enter unless rebound; owner, 18 Dec 2026, #9) presses the main button of the
##   TOPMOST open scope when it is shown and enabled. The topmost scope takes the key even when it has no main button
##   or its button is disabled: Enter never falls through to a screen under a modal (a danger dialog, Forfeit or
##   Delete, flags nothing, so Enter there never confirms it).
##
## The handler is a node in the root, the last to see an unhandled key: a button the keyboard is on (button_has_key:
## it fires as the key comes up, so the main button must not fire as well), a typed text field and every screen's own
## Enter handling (the post-game Claim, the boss intro's lines, the match's prompt) come first. Installed once per
## scene tree by Sfx.install_button_sounds, as TooltipGuard is.
##
##     EnterKey.flag(finish_button)          # the rest site's Finish
##     EnterKey.flag(confirm_button, 1)      # an open picker's action, over the page's own main button

## Group of the scopes (GiltModal adds itself in _init).
const SCOPE_GROUP := &"enter_scope"
## Meta on a main button: its rank (int; higher wins).
const PRIMARY_META := &"enter_primary"
## A button whose modulate (or an ancestor's below the scope) is fainter than this is not shown yet (a fade-in).
const MIN_ALPHA := 0.05

static var _node: EnterKey


## Adds the handler to the scene tree's root (idempotent).
static func install() -> void:
	KeyBinds.install()
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null or (_node != null and is_instance_valid(_node)):
		return
	_node = EnterKey.new()
	_node.name = "EnterKey"
	tree.root.add_child.call_deferred(_node)
	_node.ready.connect(_node._go_first, CONNECT_ONE_SHOT)


## Makes `n` a scope: while it is shown, Enter belongs to it (its flagged button, or nothing).
static func scope(n: Node) -> void:
	if n != null and not n.is_in_group(SCOPE_GROUP):
		n.add_to_group(SCOPE_GROUP)


## Names `b` its scope's main button (rank: higher wins among the shown ones). Returns `b`.
static func flag(b: BaseButton, rank: int = 0) -> BaseButton:
	if b != null:
		b.set_meta(PRIMARY_META, rank)
	return b


## True for a fresh press of an Accept key (KeyBinds) without Ctrl, Alt or Cmd.
static func is_enter(e: InputEvent) -> bool:
	return e is InputEventKey and KeyBinds.is_accept(e)


## True while the keyboard is on an enabled button that may take Accept: in the topmost scope, or drawn over it (a menu
## over a page). Focus left by a mouse click does not count, nor a button under a modal.
static func button_has_key(tree: SceneTree = null) -> bool:
	if tree == null:
		tree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	var b := tree.root.gui_get_focus_owner() as BaseButton
	if b == null or b.disabled or not b.has_focus(true) or not b.is_visible_in_tree():
		return false
	var s := top(tree)
	return s == null or s.is_ancestor_of(b) or above(b, s)


## The shown scopes of `tree` (the main loop's when null), in no order.
static func scopes(tree: SceneTree = null) -> Array:
	if tree == null:
		tree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return []
	var out := []
	for n in tree.get_nodes_in_group(SCOPE_GROUP):
		if _live(n):
			out.append(n)
	return out


## The topmost shown scope (null when none): the highest canvas layer, then the highest z, then the latest in tree
## order (drawn last).
static func top(tree: SceneTree = null) -> Node:
	var best: Node = null
	for n in scopes(tree):
		if best == null or above(n, best):
			best = n
	return best


## True when scope `a` is drawn over scope `b`.
static func above(a: Node, b: Node) -> bool:
	var la := _layer(a)
	var lb := _layer(b)
	if la != lb:
		return la > lb
	var za := _z(a)
	var zb := _z(b)
	if za != zb:
		return za > zb
	return a.is_greater_than(b)


## The main button of scope `s`: its highest-ranked flagged button that is shown (enabled or not), or null. Buttons of
## a scope nested in `s` belong to that scope.
static func primary_of(s: Node) -> BaseButton:
	if s == null:
		return null
	var best: BaseButton = null
	var best_rank := -(1 << 30)
	for c in s.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if not b.has_meta(PRIMARY_META) or not shown(b, s) or _scope_of(b) != s:
			continue
		var rank := int(b.get_meta(PRIMARY_META))
		if rank > best_rank:
			best = b
			best_rank = rank
	return best


## True when `b` is visible, in the tree and not faded out below scope `s`.
static func shown(b: Control, s: Node = null) -> bool:
	if b == null or not is_instance_valid(b) or not b.is_visible_in_tree() or b.is_queued_for_deletion():
		return false
	var n: Node = b
	while n != null and n != s and n is CanvasItem:
		if (n as CanvasItem).modulate.a < MIN_ALPHA:
			return false
		n = n.get_parent()
	return b.self_modulate.a >= MIN_ALPHA


## The button Enter would press now (null when none: no scope, no main button, or it is disabled).
static func target(tree: SceneTree = null) -> BaseButton:
	var b := primary_of(top(tree))
	return b if b != null and not b.disabled else null


## Handles Enter for `tree`: presses the topmost scope's main button. Returns true when a scope is open (it took the
## key, pressed or not), false when no scope is shown or a text field is being typed in.
static func press_top(tree: SceneTree = null) -> bool:
	if tree == null:
		tree = Engine.get_main_loop() as SceneTree
	if tree == null or typing(tree):
		return false
	var s := top(tree)
	if s == null:
		return false
	var b := primary_of(s)
	if b != null and not b.disabled:
		b.pressed.emit()
	return true


## True while a text field (LineEdit, TextEdit) holds the keyboard focus.
static func typing(tree: SceneTree = null) -> bool:
	if tree == null:
		tree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	var f := tree.root.gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func _unhandled_input(e: InputEvent) -> void:
	if not is_enter(e) or button_has_key(get_tree()) or typing(get_tree()) or top(get_tree()) == null:
		return
	# A button still focused from a click, or under the modal, would fire as well when the key comes up.
	var f := get_viewport().gui_get_focus_owner()
	if f is BaseButton:
		f.release_focus()
	press_top(get_tree())
	get_viewport().set_input_as_handled()


## The first child of the root: the last node to see an unhandled key, after every screen's own handling.
func _go_first() -> void:
	if get_parent() != null:
		get_parent().move_child(self, 0)


static func _live(n: Node) -> bool:
	if n == null or not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree():
		return false
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return false
	if n.has_method("is_closing") and bool(n.call("is_closing")):
		return false
	return true


static func _scope_of(n: Node) -> Node:
	var p := n.get_parent()
	while p != null:
		if p.is_in_group(SCOPE_GROUP):
			return p
		p = p.get_parent()
	return null


static func _layer(n: Node) -> int:
	if not (n is CanvasItem):
		return 0
	var cl := (n as CanvasItem).get_canvas_layer_node()
	return cl.layer if cl != null else 0


static func _z(n: Node) -> int:
	var z := 0
	var p := n
	while p is CanvasItem:
		z += (p as CanvasItem).z_index
		if not (p as CanvasItem).z_as_relative:
			break
		p = p.get_parent()
	return z
