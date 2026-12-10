class_name CardInspector
extends Control
## The Card Details modal (F03-01; Gilt redesign, owner 5 Dec 2026, card-details.png): a GiltModal 1140 x
## 740 with the eyebrow "CARD DETAILS · UNIT", the card's name and the round close button; the big card on
## the left with its pips line under it, and on the right the tags, ATK / DEF with their base, the RULES
## sections, a live card's statuses and modifiers; from the deck builder, Add To Deck. A card in a
## transformation chain has a Transformations button at the bottom right that opens its Transformation Graph
## over the details (TransformGraphView; owner, 9 Dec 2026: it replaces the TRANSFORMATION LINE). Owner feedback 6 Dec 2026: the big card does not flip on hover (C4); clicking it opens the
## full illustration (ArtViewer; the View Art button is gone, C5): a pointing hand and
## the card's thin hover halo say it can be clicked.
## It only displays the redacted card view it is given; it never reads or changes game state, so opening
## it can never select, target, play or cancel anything.
##
## Reusable anywhere a card view exists (match, pile browser, collection, deck builder):
##   var ins := CardInspector.open(some_control, card_view, func(): print("closed"))
##   CardInspector.open(self, view, Callable(), from_rect, {"owned": true, "add": add_fn, "count": count_fn})
## `open` returns null for a view that must not be inspected (empty or hidden/face-down). Close with the
## button, Esc or a click outside the panel; `close()` does the same from code. A host that receives newer
## views can call `show_card(new_view)` or `refresh_open(finder)`.

## Emitted once when the inspector closes.
signal closed

## The modal and the big card (card-details.png).
const MODAL_SIZE := Vector2(1140, 768)   # E2: 740 before, room for the 2:3 card
const CARD_SIZE := Vector2(320.9, 481.35)   # E2 (owner, 7 Dec 2026): cards a bit taller, 2:3

## The transform pink (Gilt.SECTION_STYLE's Transform caption, the Transformation Graph's arrows): the Transformations
## button's border and icon.
const TRANSFORM_PINK := TransformGraphView.EDGE_COLOR

## Inspectors currently open, oldest first (the last one is on top).
static var _stack: Array = []

var _card: Dictionary = {}
var _on_closed: Callable = Callable()
var _closing: bool = false
## Context: "owned" (bool: show the owned pips line), "add" (Callable(id) -> bool: Add To Deck),
## "count" (Callable(id) -> int: copies in the deck being built), "deck_name" (String), "buy" (Callable(id) -> bool:
## Buy a copy, with its gem price, first in the footer; owner, 10 Dec 2026, evening: shown for a card that can be bought),
## "customise" (Callable(id): the Customise button, next to Buy, for a collectible card; the card list).
var _opts: Dictionary = {}
var _modal: GiltModal
var _card_box: Control
var _card_widget: CardWidget
var _pips: CardPips
var _details: CardInfo
var _graph_btn: GiltButton
## The Transformation Graph opened over the details (null when none is open).
var graph_view: TransformGraphView
var _scroll: SmoothScroll
var _add: GiltButton
## Buy a copy (the "buy" context) and its gem price beside it.
var _buy: GiltButton
## Customise (the "customise" context: Callable(id), the card list): opens the card's Customise Card screen.
var _customise: GiltButton
var _price: OwnershipUi.PriceTag
## Owner, 9 Dec 2026: the card's ID ("ID: 234"), small, at the very bottom left of the modal.
var _id_label: Label
## The pointer is over the big card (its hover halo shows: it opens the art).
var _card_hover := false
## The art viewer the card's click opened (null when none is open).
var art_viewer: ArtViewer
var _sig: int = 0
## Where the card came from (global rect; empty: no fly) and the flying copy while it moves.
var _from: Rect2 = Rect2()
var _ghost: CardWidget
## The fly takes most of card_move (design review #87: about 300 ms).
const FLY_K := 0.8


## True when `card` may be shown: a visible card view (not empty, not a hidden/face-down
## placeholder, and carrying an identity).
static func is_inspectable(card: Dictionary) -> bool:
	return not card.is_empty() and not card.get("hidden", false) and (card.has("uid") or card.has("id"))


## Opens an inspector as a full-rect child of `parent` showing `card`. Returns it, or null when
## the card is not inspectable. `on_closed` is called once after it closes. `from` (a global rect,
## optional) is where the card was on screen: the big card flies out of it and back into it on close.
## `opts`: see `_opts` (collection and deck builder context).
static func open(parent: Node, card: Dictionary, on_closed: Callable = Callable(), from: Rect2 = Rect2(),
		opts: Dictionary = {}) -> CardInspector:
	if parent == null or not is_inspectable(card):
		return null
	var ins := CardInspector.new()
	ins._on_closed = on_closed
	ins._from = from
	ins._opts = opts
	ins._build()
	parent.add_child(ins)
	ins.show_card(card)
	ins._relayout()
	ins._appear()
	_stack.append(ins)
	return ins


## M7: the on-screen global rect of `w` to fly the inspector's card out of, or an empty rect (no
## fly) when `w` is missing, hidden, or scrolled entirely out of a clipping ancestor.
static func source_rect(w: Control) -> Rect2:
	if w == null or not is_instance_valid(w) or not w.is_visible_in_tree():
		return Rect2()
	var r := w.get_global_rect()
	var vis := w.get_viewport_rect() if w.get_viewport() != null else r
	var n := w.get_parent()
	while n != null:
		var c := n as Control
		if c != null and c.clip_contents:
			vis = vis.intersection(c.get_global_rect())
		n = n.get_parent()
	return r if r.intersects(vis) else Rect2()


## Number of inspectors open.
static func open_count() -> int:
	return _stack.size()


## The topmost open inspector, or null.
static func topmost() -> CardInspector:
	return null if _stack.is_empty() else _stack[_stack.size() - 1]


## Closes the topmost inspector; true when one was open.
static func close_topmost() -> bool:
	var t := topmost()
	if t == null:
		return false
	t.close()
	return true


## Re-reads every open inspector's card: `finder` takes the card uid and returns the current
## visible card view ({} when it is gone or no longer visible, which closes the inspector).
## Definition views (negative uid) have no live instance and are kept.
static func refresh_open(finder: Callable) -> void:
	for ins in _stack.duplicate():
		var uid: int = ins.card_uid()
		if uid < 0:
			continue
		var v: Dictionary = finder.call(uid)
		if v.is_empty() or v.get("hidden", false):
			ins.close()
		else:
			ins.show_card(v)


## Closes every open inspector (screen teardown).
static func close_all() -> void:
	for ins in _stack.duplicate():
		ins.close()


## The card view currently shown.
func card() -> Dictionary:
	return _card


## Uid of the shown card (-1 when none).
func card_uid() -> int:
	return int(_card.get("uid", -1))


## The information column (tests read its text).
func details() -> CardInfo:
	return _details


## The Transformations button (footer, bottom right; visible only for a card in a transformation chain).
func transformations_button() -> GiltButton:
	return _graph_btn


## Opens the shown card's Transformation Graph over the details; null when the card is in no chain.
func open_transformations() -> TransformGraphView:
	if _closing or _card.is_empty():
		return null
	if graph_view != null and is_instance_valid(graph_view) and not graph_view.is_queued_for_deletion():
		return graph_view
	var id := int(_card.get("id", -1)) if _card.get("id") != null else -1
	graph_view = TransformGraphView.open(self, id)
	if graph_view != null:
		graph_view.card_chosen.connect(show_form)
	return graph_view


## Shows card `id`'s details in place of the current card (owner, 10 Dec 2026 (b): a click on a card of the
## Transformation Graph opens that card's details). The view is of the same kind as the one shown: a catalogue
## summary in the card list and deck builder, otherwise the card's definition (a form is not a live card).
func show_form(id: int) -> void:
	if _closing or not CardDB.has(id):
		return
	if int(_card.get("id", -1)) == id and _card.get("id") != null:
		return
	var uid := card_uid()
	var v := MatchView.summary_view(Series.card_summary(id)) if uid <= -1000 and uid > -2000 else MatchView.def_view(id)
	show_card(v)


## The modal (eyebrow, title, close button, footer).
func modal() -> GiltModal:
	return _modal


## The Add To Deck button (null outside the deck builder).
func add_button() -> GiltButton:
	return _add


## Opens the full illustration over the modal (the big card's click); null when the card has no art.
func open_art() -> ArtViewer:
	if _closing or not has_art():
		return null
	if art_viewer != null and is_instance_valid(art_viewer):
		return art_viewer
	art_viewer = ArtViewer.open(self, _card)
	return art_viewer


## True when the shown card has an illustration to open (the big card is then clickable).
func has_art() -> bool:
	return not _card.is_empty() and CardArt.texture_for(_card) != null


## The big card.
func card_widget() -> CardWidget:
	return _card_widget


## The pips line under the card (hidden in a match).
func pips() -> CardPips:
	return _pips


## True when `c` is a live card of a match (an instance uid), not a catalogue or definition view.
static func is_live(c: Dictionary) -> bool:
	return int(c.get("uid", -1)) >= 0


## Shows `c` (rebuilds only when it changed). A non-inspectable view closes the inspector.
func show_card(c: Dictionary) -> void:
	if not is_inspectable(c):
		close()
		return
	var sig := hash(c)
	if sig == _sig:
		return
	_sig = sig
	var same_card: bool = card_uid() == int(c.get("uid", -1))
	_card = c
	var face := c.duplicate()
	face["face_up"] = true     # your own face-down Trap/Spell is read here, not drawn as a back
	_card_widget.setup(face, "big")
	_card_widget.flip_on_hover = false   # owner C4: the details show the front; the rules sit beside it
	_card_widget.flip_t = 0.0
	_card_widget.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if has_art() else Control.CURSOR_ARROW
	_layout_card()
	_modal.set_eyebrow("Card details · %s" % CollectionUi.category_word(c))
	_modal.set_title(String(c.get("name", "")))
	var keep := _scroll.scroll_vertical
	_details.show_card(c)
	_show_id(c)
	_refresh_context()
	_scroll.set_deferred("scroll_vertical", keep if same_card else 0)


## The ID label (null before the modal is built).
func id_label() -> Label:
	return _id_label


## "ID: 234" for card view `c` ("" and hidden when it has no card id).
static func id_text(c: Dictionary) -> String:
	var id := int(c.get("id", -1)) if c.get("id") != null else -1
	return "ID: %d" % id if id >= 0 else ""


func _show_id(c: Dictionary) -> void:
	_id_label.text = id_text(c)
	_id_label.visible = _id_label.text != ""
	_place_id()


## Pins the ID label to the panel's bottom left: left-aligned with the card (the content's left grid; ID_INSET.x
## before the card is laid out) and ID_INSET.y above the panel's bottom edge, clear of the inner frame rule.
## Owner, 9 Dec 2026, batch 4 ("a bit bigger") and the design review (M12): 18 px Cormorant italic in the
## secondary cream, on the layout grid, no longer a footnote.
const ID_INSET := Vector2(36, 22)
## The ID's text size (px; it was 11, then 14).
const ID_PX := 18
## The ID's colour: the secondary cream of body text.
const ID_COLOR := Gilt.PARCH
func _place_id() -> void:
	if _id_label == null or _modal == null:
		return
	var sz := _id_label.get_combined_minimum_size()
	_id_label.size = sz
	var x := ID_INSET.x
	if _card_box != null and _card_box.is_inside_tree() and _card_box.size.x > 0.0:
		x = (_modal.panel.get_global_transform().affine_inverse() * _card_box.global_position).x
	_id_label.position = Vector2(roundf(x), _modal.panel.size.y - ID_INSET.y - sz.y)


## The pips line and Add To Deck for the current context (after an add, too).
func _refresh_context() -> void:
	var id := int(_card.get("id", -1)) if _card.get("id") != null else -1
	var owned := bool(_opts.get("owned", false)) and not is_live(_card) and id >= 0
	_pips.visible = owned
	if owned:
		if CardBrowser.is_transform_only(id):
			_pips.set_form()
			_pips.suffix = ""
		elif _opts.has("count"):
			var n: int = int((_opts["count"] as Callable).call(id))
			if CardCollection.is_free(id):
				_pips.set_free()
			else:
				_pips.set_owned(CardCollection.owned_count(id))
			var dn := String(_opts.get("deck_name", ""))
			_pips.suffix = ("  ·  %d in %s" % [n, dn]) if n > 0 and dn != "" else (("  ·  %d in deck" % n) if n > 0 else "")
		else:
			# Owner, 8 Dec 2026: the card list's details do not name the decks holding the card (was usage_suffix).
			if CardCollection.is_free(id):
				_pips.set_free()
			else:
				_pips.set_owned(CardCollection.owned_count(id))
			_pips.suffix = ""
		_pips.queue_redraw()
	var chain := id >= 0 and TransformGraph.in_chain(id)
	_graph_btn.visible = chain
	# The button sits at the bottom right (owner, 9 Dec 2026), so a lone footer button is not centred here.
	_modal.center_single = not chain
	var buyable := _buy != null and id >= 0 and not is_live(_card) and not CardBrowser.is_transform_only(id) \
		and CardDB.is_collectible(id) and not CardCollection.is_free(id)
	if _buy != null:
		_buy.visible = buyable
		_price.visible = buyable
		_price.queue_redraw()
	var customisable := _customise != null and id >= 0 and not is_live(_card) and CardDB.is_collectible(id) \
		and not CardBrowser.is_transform_only(id)
	if _customise != null:
		_customise.visible = customisable
	_modal.footer.visible = chain or _add != null or buyable or customisable
	if _add != null:
		var can: bool = id >= 0 and not CardBrowser.is_transform_only(id)
		if _opts.has("can_add"):
			can = can and bool((_opts["can_add"] as Callable).call(id))
		_add.disabled = not can


## " · 2 in Embers of Drakmoor" (one saved deck holds it), " · in 3 decks", or "" (none). Not shown since the owner's
## 8 Dec 2026 feedback; kept for callers outside the card list.
static func usage_suffix(id: int) -> String:
	var hits: Array = []
	for dk in DeckStore.list():
		var n: int = (dk["cards"] as Array).count(id)
		if n > 0:
			hits.append([String(dk["name"]), n])
	if hits.is_empty():
		return ""
	if hits.size() == 1:
		return "  ·  %d in %s" % [hits[0][1], hits[0][0]]
	return "  ·  in %d decks" % hits.size()


## Closes the inspector (idempotent), then runs the on_closed callback. It counts as closed at once
## (open_count, closed); on screen it fades out while the card flies back to where it came from, then
## frees itself. Hidden at once when not in the tree.
func close() -> void:
	if _closing:
		return
	_closing = true
	_stack.erase(self)
	closed.emit()
	if _on_closed.is_valid():
		_on_closed.call()
	if not is_inside_tree():
		visible = false
		queue_free()
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in find_children("*", "Control", true, false):
		(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	Sfx.play("panel_close")
	var tw := create_tween()
	tw.set_parallel(true)
	if UIStyle.reduce_motion:
		tw.tween_property(self, "modulate:a", 0.0, UIStyle.motion("reduced"))
	else:
		UIStyle.tween_token(tw, _modal, "modulate:a", 0.0, "panel_out")
		if _fly(_card_widget.get_global_rect(), _from, false) != null:
			tw.tween_interval(UIStyle.motion("card_move") * FLY_K)
	tw.chain().tween_callback(queue_free)


func _exit_tree() -> void:
	_stack.erase(self)


func _build() -> void:
	name = "CardInspector"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = UiLayers.CARD_INSPECTOR
	z_as_relative = false
	_modal = GiltModal.new("Card details", "", MODAL_SIZE)
	_modal.locked = true        # this inspector handles Esc, the close button and the scrim itself
	_modal.close_button.pressed.disconnect(_modal.close)
	_modal.close_button.pressed.connect(close)
	_modal.gui_input.connect(_on_scrim_input)
	add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The ID sits on the panel outside its layout (an internal child, placed by _place_id).
	_id_label = Gilt.eyebrow("", ID_PX, ID_COLOR, 1.0)
	_id_label.name = "CardId"
	_id_label.visible = false
	_modal.panel.add_child(_id_label, false, Node.INTERNAL_MODE_FRONT)
	_modal.panel.resized.connect(_place_id)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override("separation", 44)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal.body.add_child(row)
	var col := VBoxContainer.new()
	col.name = "CardColumn"
	col.add_theme_constant_override("separation", 14)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	_card_box = Control.new()
	_card_box.name = "CardBox"
	_card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_box.custom_minimum_size = CARD_SIZE
	col.add_child(_card_box)
	_card_box.item_rect_changed.connect(_place_id)   # the ID follows the card's left edge (M12)
	# card-details.png: a deep drop shadow under the big card (owner C2: no wide glow; the card's own thin
	# halo shows while the pointer is on it, a click opens its art).
	_card_box.draw.connect(func():
		var r := Rect2(Vector2.ZERO, CARD_SIZE)
		GiltDraw.shadow(_card_box, r, Color(0, 0, 0, 0.8), 32.0, 16.0, GiltCardFace.radius_for(CARD_SIZE.x)))
	_card_widget = CardWidget.new()
	_card_widget.auto_hover = false
	_card_widget.show_tooltip = false
	# The card takes hover (status icons name themselves) and a left click opens its art (C5).
	_card_widget.mouse_filter = Control.MOUSE_FILTER_PASS
	_card_widget.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_card_widget.pressed.connect(func(_w): open_art())
	_card_widget.mouse_entered.connect(func(): _set_card_hover(has_art()))
	_card_widget.mouse_exited.connect(func(): _set_card_hover(false))
	_card_box.add_child(_card_widget)
	_pips = CardPips.new()
	_pips.name = "Pips"
	_pips.font_px = 14
	_pips.custom_minimum_size = Vector2(CARD_SIZE.x, 20)
	_pips.dots = false   # card collection (10 Dec 2026): copies are not capped at three; the count says it
	_pips.visible = false
	col.add_child(_pips)
	_scroll = SmoothScroll.new()
	_scroll.name = "InfoScroll"
	_scroll.theme = CollectionUi.scroll_theme()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(_scroll)
	var info := VBoxContainer.new()
	info.name = "Info"
	info.add_theme_constant_override("separation", 20)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(info)
	_details = CardInfo.new(17.0)
	info.add_child(_details)
	if _opts.has("buy"):
		# Owner, 10 Dec 2026 (evening): copies are bought from the card lists; the price, then Buy a copy, first.
		_price = OwnershipUi.PriceTag.new()
		_price.name = "BuyPrice"
		_price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_modal.footer.add_child(_price)
		_buy = GiltButton.new("Buy a copy", "secondary")
		_buy.name = "BuyCopy"
		_buy.height = 54.0
		_buy.set_meta(Sfx.BUTTON_META, "none")   # the purchase plays its own sound
		_buy.pressed.connect(_on_buy)
		_modal.footer.add_child(_buy)
	if _opts.has("customise"):
		# Owner, 10 Dec 2026 (evening): a card's Customise Card screen (CustomiseCardScreen) opens from its details.
		_customise = GiltButton.new("Customise", "secondary", "wand-sparkles")
		_customise.name = "Customise"
		_customise.height = 54.0
		_customise.pressed.connect(_on_customise)
		_modal.footer.add_child(_customise)
	if _opts.has("add"):
		_add = GiltButton.new("Add to deck", "primary")
		_add.name = "AddToDeck"
		_add.custom_minimum_size.x = 280.0
		_add.height = 54.0
		_add.pressed.connect(_on_add)
		_modal.footer.add_child(_add)
	# Owner, 9 Dec 2026: the Transformation Graph's button, last in the footer (bottom right).
	_graph_btn = GiltButton.new("Transformations", "secondary", "refresh-cw")
	_graph_btn.name = "Transformations"
	# Owner, 10 Dec 2026 (b): its border in the transform pink (the graph's arrows, the Transform rules caption).
	_graph_btn.accent = TRANSFORM_PINK
	_graph_btn.visible = false
	_graph_btn.pressed.connect(func(): open_transformations())
	_modal.footer.add_child(_graph_btn)
	resized.connect(_relayout)


## The pointer entered (`on`) or left the big card: its thin hover halo shows while its art can open.
func _set_card_hover(on: bool) -> void:
	if on == _card_hover:
		return
	_card_hover = on
	_card_widget.hovered = on


## True while the pointer rests on the big card and it shows its hover halo.
func card_hovered() -> bool:
	return _card_hover


## Buy a copy (the "buy" context): the screen buys it (gems, sound, its grid card); the big card flashes and the
## owned line pops. Refused (not enough gems): the button shakes.
func _on_buy() -> void:
	var id := int(_card.get("id", -1))
	if id < 0 or not _opts.has("buy"):
		return
	var ok := bool((_opts["buy"] as Callable).call(id))
	_refresh_context()
	if not ok:
		OwnershipUi.shake(_buy)
		return
	if not UIStyle.reduce_motion and is_inside_tree():
		_card_widget.fx_flash = 0.8
		_card_widget.create_tween().tween_property(_card_widget, "fx_flash", 0.0, UIStyle.dur(0.5))
		_pips.pivot_offset = _pips.size / 2.0
		_pips.scale = Vector2(1.12, 1.12)
		_pips.create_tween().tween_property(_pips, "scale", Vector2.ONE, UIStyle.dur(0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Buy a copy (null without the "buy" context).
func buy_button() -> GiltButton:
	return _buy


## Customise (null without the "customise" context).
func customise_button() -> GiltButton:
	return _customise


func _on_customise() -> void:
	var id := int(_card.get("id", -1)) if _card.get("id") != null else -1
	if id < 0 or not _opts.has("customise"):
		return
	(_opts["customise"] as Callable).call(id)


func _on_add() -> void:
	var id := int(_card.get("id", -1))
	if id < 0 or not _opts.has("add"):
		return
	(_opts["add"] as Callable).call(id)
	_refresh_context()


func _on_scrim_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or not (mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
		return
	if not _modal.panel.get_global_rect().has_point(mb.global_position):
		close()
		_modal.accept_event()


## Sizes and places the big card for the current screen size.
func _relayout() -> void:
	if _card_box == null:
		return
	_layout_card()


func _layout_card() -> void:
	_card_box.custom_minimum_size = CARD_SIZE
	GameUi.resize_card(_card_widget, CARD_SIZE)
	_card_widget.position = Vector2.ZERO


func _appear() -> void:
	if not is_inside_tree():
		return
	Sfx.play("panel_open")
	if UIStyle.reduce_motion:
		return
	_modal.modulate.a = 0.0
	_modal.panel.scale = Vector2(0.97, 0.97)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_modal, "modulate:a", 1.0, UIStyle.dur(0.16))
	tw.tween_property(_modal.panel, "scale", Vector2.ONE, UIStyle.dur(0.2)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _from.size.x < 4.0:
		return
	# The card flies from its place once the panel is laid out (next frame; a one-shot signal rather
	# than an await, so nothing stays suspended if the inspector is freed first).
	_card_widget.modulate.a = 0.0
	get_tree().process_frame.connect(_fly_in, CONNECT_ONE_SHOT)


## The opening flight, one frame after the panel appeared.
func _fly_in() -> void:
	if _closing or not is_inside_tree():
		return
	if _fly(_from, rest_rect(), true) == null:
		_card_widget.modulate.a = 1.0


## M7: the big card's resting global rect: where it sits once the panel's appear pop is over.
func rest_rect() -> Rect2:
	var ps := _modal.panel.scale
	_modal.panel.scale = Vector2.ONE
	var r := _card_widget.get_global_rect()
	_modal.panel.scale = ps
	return r


## M7: the rect the last opening flight ended on (tests and shot drivers compare it with rest_rect).
var fly_landed: Rect2 = Rect2()


## A copy of the big card moving from global rect `a` to `b` along a short arc (`card_move`): on
## arrival (`landing`) the real card shows and the copy goes. Null when there is nothing to fly.
func _fly(a: Rect2, b: Rect2, landing: bool) -> CardWidget:
	if a.size.x < 4.0 or b.size.x < 4.0 or UIStyle.reduce_motion or not is_inside_tree():
		return null
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.queue_free()
	var g := CardWidget.new()
	_ghost = g
	g.auto_hover = false
	g.show_tooltip = false
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := _card_widget.view.duplicate()
	g.setup(face, "big")
	add_child(g)
	var big := b if landing else a
	GameUi.resize_card(g, big.size)
	var inv := get_global_transform().affine_inverse()
	var k_a := a.size.x / big.size.x
	var k_b := b.size.x / big.size.x
	g.pivot_offset = Vector2.ZERO
	var p0 := inv * a.position
	var p1 := inv * b.position
	g.position = p0
	g.scale = Vector2(k_a, k_a)
	if not landing:
		_card_widget.modulate.a = 0.0
	var d := UIStyle.motion("card_move") * FLY_K
	var tw := g.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(g):
			return
		var e := p1
		var k_e := k_b
		if landing and is_instance_valid(_card_widget) and _card_widget.is_inside_tree():
			var rr := rest_rect()
			if rr.size.x >= 4.0:
				e = inv * rr.position
				k_e = rr.size.x / big.size.x
		var apex := (p0 + e) / 2.0 + Vector2(0, -40.0)
		g.position = p0.lerp(apex, t).lerp(apex.lerp(e, t), t)
		var k := lerpf(k_a, k_e, t)
		g.scale = Vector2(k, k)
		if landing and t >= 1.0:
			fly_landed = Rect2(get_global_transform() * g.position, big.size * k), 0.0, 1.0, d).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if landing and is_instance_valid(_card_widget):
			_card_widget.modulate.a = 1.0
		if is_instance_valid(g):
			g.queue_free())
	return g


func _unhandled_key_input(event: InputEvent) -> void:
	var ke := event as InputEventKey
	if ke != null and ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE and topmost() == self:
		get_viewport().set_input_as_handled()
		close()
