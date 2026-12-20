extends RefCounted
## Shows stored prompt views (collect_prompts.gd) on the real match screen and writes down what the player gets: the
## headline, the layout, the pane's and every part's place, its buttons, what Enter answers and what Escape does.
## Used by record_prompts.gd and tests/integration/ui/prompt_pane_golden_test.gd.

const SETTLE_FRAMES := 40
const EMPTY_SERIES := {"stage": "game", "scores": [0, 0], "game_no": 2, "best_of": 3, "names": ["Rowan", "Juniper"],
	"series_log": [], "history": [], "last_loser": -1, "deck_mode": "starter", "deck_modes": ["starter", "starter"],
	"deck_ready": [true, true], "deck_name": "", "forfeit_by": -1, "save_id": "golden", "at_checkpoint": false,
	"tel_ids": [], "mode": "", "bot_deck_pick": false, "cosmetics": [{}, {}]}


## A seat that only notes what the screen sends.
class NoteSeat extends SeatClient:
	var sent: Array = []

	func send(cmd: Dictionary) -> void:
		sent.append(cmd)


var host: Node
var gs: GameScreen
var seat: NoteSeat
var holder: Control


func _init(parent: Node) -> void:
	host = parent


## The stored views of `path`.
static func load_views(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	var raw := f.get_64()
	return bytes_to_var(f.get_buffer(f.get_length() - 8).decompress(raw, FileAccess.COMPRESSION_ZSTD))


## A match screen `size` large with an empty seat.
func open_screen(size: Vector2) -> void:
	holder = Control.new()
	holder.size = size
	host.add_child(holder)
	gs = GameScreen.new()
	gs.size = size
	holder.add_child(gs)
	seat = NoteSeat.new()
	holder.add_child(seat)
	await gs.attach(seat)


func close_screen() -> void:
	holder.queue_free()
	await frames(2)


func frames(n: int) -> void:
	for i in n:
		await host.get_tree().process_frame


func show_view(entry: Dictionary) -> void:
	var v: Dictionary = EMPTY_SERIES.duplicate(true)
	v["you"] = int(entry["you"])
	v["match"] = (entry["match"] as Dictionary).duplicate(true)
	seat.deliver(v)


## Everything the pane shows and answers for `entry` on an open screen. `resize_to`: also after the window changed.
func record(entry: Dictionary, resize_to: Vector2 = Vector2.ZERO) -> Dictionary:
	var out := {"shape": entry["shape"], "prompt": String(entry["match"]["pending"]["prompt"])}
	seat.sent.clear()
	Sfx.debug_played.clear()
	show_view(entry)
	var path := []
	for i in SETTLE_FRAMES:
		await frames(1)
		var r := _rect(plate())
		if path.is_empty() or path[-1][1] != r:
			path.append([i, r])
	out["settling"] = path
	var pd := gs.pending()
	out["pane"] = pane()
	var wait := host.get_tree().root.find_children("*", "WaitNotice", true, false)
	for w in wait:
		if gs.is_ancestor_of(w) and (w as Control).visible:
			out["wait"] = [_rect(w), (w.get("label") as Label).text]
	if not bool(pd.get("mine", false)):
		return out
	out["enter"] = _enter()
	out["escape_option"] = GameSelection.skip_option(pd)
	out["hover"] = await _hovers()
	if plate().expand_button.visible:
		out["modal"] = await _modal()
	if int(pd["max"]) > 1:
		out["picked"] = await _pick_enough(pd)
	if resize_to != Vector2.ZERO:
		var was := gs.size
		gs.size = resize_to
		await frames(SETTLE_FRAMES)
		out["resized"] = pane()
		gs.size = was
		await frames(SETTLE_FRAMES)
		out["resized_back"] = pane()
	seat.sent.clear()
	gs.multi = []
	out["escape_closes"] = gs.selection.cancel(true)
	out["escape_sends"] = _sent()
	out["sounds"] = Array(Sfx.debug_played)
	return out


func plate() -> PromptPlate:
	for n in gs.get_children():
		if n is PromptPlate:
			return n
	return null


## The pane as the player sees it now: its layout and every visible part.
func pane() -> Dictionary:
	var p := plate()
	if not p.visible:
		return {"shown": false}
	return {"shown": true, "layout": layout(), "rect": _rect(p), "z": p.z_index, "headline": gs.prompt.banner_title.text,
		"headline_px": gs.prompt.banner_title.get_theme_font_size("font_size"), "parts": parts(p)}


func layout() -> String:
	if "layout" in gs.prompt:
		return ["side", "compact", "tight", "top strip"][int(gs.prompt.get("layout"))]
	if gs.prompt.get("_in_top_strip"):
		return "top strip"
	if gs.prompt.get("_tight"):
		return "tight"
	return "compact" if gs.prompt.get("_compact_key") == gs.prompt.get("_tile_key") else "side"


## Every visible control under `root`, one line each.
func parts(root: Control) -> Array:
	var out := []
	_walk(root, 0, out)
	return out


func _walk(n: Node, depth: int, out: Array) -> void:
	for c in n.get_children():
		if not c is Control or not (c as Control).visible or c.is_queued_for_deletion():
			continue
		var line := "%s%s %s" % [".".repeat(depth), _kind(c), _rect(c)]
		if "text" in c and String(c.get("text")) != "":
			line += " '%s'" % String(c.get("text")).replace("\n", "/")
		if c is Label or c is Button:
			line += " %dpx" % (c as Control).get_theme_font_size("font_size")
		if c is Label and (c as Label).max_lines_visible > 0:
			line += " %d lines" % (c as Label).max_lines_visible
		if (c as Control).tooltip_text != "":
			line += " tip '%s'" % (c as Control).tooltip_text.replace("\n", "/")
		if c is BaseButton and (c as BaseButton).disabled:
			line += " off"
		for m in ["option", "main_answer", "decline", "skip", "skip_turn", "activate", "type_choice", "status_choice", "role",
				"source_head", "overpay", "transform_row"]:
			if c.has_meta(m):
				line += " %s=%s" % [m, c.get_meta(m)]
		if c is CardWidget:
			line += " card=%s order=%d" % [(c as CardWidget).view.get("name", "hidden"), (c as CardWidget).order_no]
			out.append(line)
			continue
		out.append(line)
		_walk(c, depth + 1, out)


func _kind(c: Node) -> String:
	if c is CardWidget:
		return "CardWidget"
	return c.get_class()


func _rect(c: Control) -> String:
	var r := Rect2(c.get_global_rect())
	return "[%.1f %.1f %.1f %.1f]" % [r.position.x, r.position.y, r.size.x, r.size.y]


func _enter() -> Dictionary:
	var b := gs.prompt.enter_button()
	return {"option": gs.prompt.enter_option(), "button": "none" if b == null else "option %s" % b.get_meta("option", "?")}


## What pointing at each card of the pane shows in Card details.
func _hovers() -> Array:
	var out := []
	for n in plate().find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is CardWidget or c.has_meta("trap_tile")):
			continue
		c.mouse_entered.emit()
		await frames(1)
		var row := [gs.details.log_card.get("name", ""), gs.targeting.hover_opt, gs.prompt.enter_option()]
		c.mouse_exited.emit()
		await frames(1)
		row.append(gs.details.log_card.get("name", ""))
		out.append(row)
		if out.size() >= 6:
			break
	return out


func _modal() -> Dictionary:
	plate().expand_button.pressed.emit()
	await frames(4)
	var m := gs.find_child("PromptOptionsModal", true, false) as Control
	if m == null:
		return {}
	var out := {"parts": parts(m), "layout": m.call("current_layout"), "heads": m.call("group_heads")}
	gs.selection.cancel(true)
	await frames(2)
	out["closed_by_escape"] = gs.find_child("PromptOptionsModal", true, false) == null
	out["sent"] = _sent()
	return out


## Picks options of a multi-choice until it may be confirmed, then takes the last pick back.
func _pick_enough(pd: Dictionary) -> Dictionary:
	var out := {"steps": []}
	for o in pd["options"]:
		gs.selection.pick_option(int(o["i"]))
		await frames(12)
		out["steps"].append({"picks": gs.multi.duplicate(), "pane": pane(), "error": MatchView.multi_pick_error(pd, gs.multi)})
		if out["steps"].size() >= 4 or MatchView.multi_pick_error(pd, gs.multi) == "":
			break
	if not gs.multi.is_empty():
		gs.selection.pick_option(int(gs.multi[-1]))
		await frames(12)
		out["taken_back"] = pane()
	return out


func _sent() -> Array:
	return seat.sent.map(func(c): return str(c))


# ---------------------------------------------------------------- the kept record

## Frames a pane needs to settle, every step of the column's layouts included.
const GOLDEN_FRAMES := 26


## shape -> summary of every stored view of `views` in a `window` ("1600x1000"), recorded under `parent`.
static func golden(parent: Node, views: String, window: String) -> Dictionary:
	var rec := new(parent)
	var out := {}
	await rec.open_screen(Vector2(float(window.get_slice("x", 0)), float(window.get_slice("x", 1))))
	UIStyle.reduce_motion = true
	for e in load_views(views):
		out[String(e["shape"])] = await rec.summary(e)
	await rec.close_screen()
	# Numbers as JSON gives them back, so a fresh record compares with a stored one.
	return JSON.parse_string(JSON.stringify(out))


## What the player gets for `entry`, in short.
func summary(entry: Dictionary) -> Dictionary:
	seat.sent.clear()
	show_view(entry)
	await frames(GOLDEN_FRAMES)
	var p := plate()
	if not p.visible:
		return {"shown": false}
	var out := {"headline": gs.prompt.banner_title.text, "layout": layout(), "pane": _rect(p), "enter": _enter()["button"]}
	var options := []
	for o in gs.pending()["options"]:
		options.append(String(o["label"]))
	out["options"] = options
	var buttons := []
	for b in p.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree():
			var what := (b as Button).text if (b as Button).text != "" else "tile of " + String(b.card.view.get("name", "hidden"))
			buttons.append("%s%s %s" % [what, " (off)" if (b as Button).disabled else "", _rect(b)])
	out["buttons"] = buttons
	var cards := []
	for c in p.find_children("*", "CardWidget", true, false):
		if (c as Control).is_visible_in_tree():
			cards.append("%s %s" % [(c as CardWidget).view.get("name", "hidden"), _rect(c)])
	out["cards"] = cards
	gs.selection.cancel(true)
	out["escape"] = _sent()
	return out
