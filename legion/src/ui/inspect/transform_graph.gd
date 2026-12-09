class_name TransformGraph
extends RefCounted
## The transformation graph of a card (owner, 9 Dec 2026, screens/transform): every form of the card's
## transformation chain and the ways between them, laid out for TransformGraphView. Pure data and geometry:
## no nodes, no game state, so the layout and the arrows can be unit-tested on real or synthetic edges.
##
## Edges come only from the game's data (owner: "stick with the transform rules in the game"): a card with
## `transforms_into` (cards.json, CardDB.transforms_into) has one edge to that form, labelled with a short
## form of its own Transform condition (trigger_label of its Transform text). The model takes any edge list,
## so a form with several ways out, a reverse transform (a back-edge) or a cycle lays out and draws as the
## design shows (Battle -> Angered -> Bloodlust -> back to Battle) once the data has them.
##
## Owner, 9 Dec 2026: a straight evolution (`linear`: every form has at most one way in and one way out, and no
## arrow goes back) is laid out as one row, left to right, with straight arrows; the zigzag and the curved
## arrows are only for a graph with a back-edge, a cycle or a branch.
##
##   var g := TransformGraph.for_card(35)          # Battle Komodo
##   var at := g.layout()                          # id -> top-left of its card (graph space)
##   for e in g.edges: TransformGraph.curve(e, at)  # [tail, control, tip] of the arrow

## A card in the graph (2:3, the design's 206.3 px wide card made 2:3 as every card is since E2).
const CARD := Vector2(206.3, 309.45)
## Smallest free gap between two columns (the design's 394 px column step less a card).
const COL_GAP := 187.7
## How far the odd columns sit above the even ones when every column holds one form (the design's zigzag).
const STAGGER := 280.0
## Step between two forms stacked in one column (a branch).
const ROW_STEP := CARD.y + 110.0
## Where an arrow meets a card's side: this share of the card's height from its centre, toward the other card.
const ANCHOR_K := 0.28
## A pair of opposite arrows between two cards (A -> B and B -> A) moves apart this far along the sides.
const PAIR_SHIFT := 41.0
## Gaps between a card's edge and an arrow's tail / an arrowhead's tip.
const TAIL_GAP := 7.0
const HEAD_GAP := 10.0
## Bow of an arrow between neighbouring columns (control-point offset, share of the chord). Forward arrows
## bow up, back arrows bow down, so a pair reads as two lanes.
const BOW := 0.14
## A back arrow over two or more columns runs low: its anchors sit this share of the card's height below the
## centres and it sags at least LONG_BOW of its chord, and clears any card in between by LONG_CLEAR.
const LONG_ANCHOR_K := 0.08
const LONG_BOW := 0.1
const LONG_CLEAR := 40.0
## The pill on each arrow: font size, height of one line, side padding, icon size and gap, widest text line.
const PILL_PX := 13.5
const PILL_H := 26.0
const PILL_PAD := 11.0
const PILL_ICON := 11.0
const PILL_ICON_GAP := 6.0
const PILL_MAX_TEXT := 230.0
## Free room kept either side of the widest pill in a column gap.
const PILL_MARGIN := 24.0
## A straight evolution's row: the smallest gap between two cards and the room either side of its pill (so
## a good length of the arrow shows either side of it).
const LINE_GAP := 230.0
const LINE_MARGIN := 52.0

## The card the graph was opened for.
var start: int = -1
## The form the layout starts from: the chain's base (a form nothing transforms into), or `start` in a pure
## cycle.
var root: int = -1
## Every form, in rank order then id.
var nodes: Array = []
## Every way between two forms: {"from": int, "to": int, "label": String, "back": bool, "pair": bool,
## "span": int}. `back`: it goes to a form at the same or an earlier column; `pair`: the opposite edge exists
## too; `span`: columns crossed.
var edges: Array = []
## Form id -> column (shortest number of transformations from the root).
var rank: Dictionary = {}
## A straight evolution (A -> B -> C): one row, straight arrows (owner, 9 Dec 2026).
var linear: bool = true
## The cards' size in graph space: CARD, or HUB_CARD_K of it in a hub graph (owner, 9 Dec 2026: "you can make the
## cards smaller to fit on the screen better"), so its ring fits at a zoom where the labels read.
var card: Vector2 = CARD
const HUB_CARD_K := 0.62
## A hub (2026-12-09: Domain Tesseract - Type / Race): the form with HUB_MIN or more ways out, drawn in the middle
## with every other form in a ring round it; -1 for any other graph.
var hub: int = -1
## Forms out of one form that make it a hub, and the ring's radii (centre to centre).
const HUB_MIN := 3
const HUB_RX := 560.0
const HUB_RY := 390.0
## A hub whose forms all return to it on the same trigger: that trigger, shown once under the hub; each spoke is
## then one arrow both ways (its edge's "both"), labelled with the way out. "" otherwise.
var return_label: String = ""


## True when card `id` is in a transformation chain (it transforms, or another card transforms into it).
static func in_chain(id: int) -> bool:
	return id >= 0 and CardDB.has(id) and (not CardDB.transform_targets(id).is_empty() or CardDB.transformation_base(id) != id)


## The ways out of card `id` from the game's data: [{"to": id, "label": trigger}] (empty for a final form). A card
## with several versions (CardDB.transform_targets, 2026-12-09: Domain Tesseract - Type / Race) has one edge to each,
## labelled with that version's own condition (its Transform names none of them).
static func out_edges(id: int) -> Array:
	var targets := CardDB.transform_targets(id)
	if targets.size() == 1:
		return [{"to": targets[0], "label": trigger_label(String(CardDB.get_def(id).get("transform", "")))}]
	var out: Array = []
	for t in targets:
		out.append({"to": t, "label": trigger_label(String(CardDB.get_def(t).get("condition", "")))})
	return out


## The graph of card `id` from CardDB (every card's out_edges; the connected forms around `id`).
static func for_card(id: int) -> TransformGraph:
	var all: Array = []
	for d in CardDB.all():
		var cid := int((d as Dictionary)["id"])
		for e in out_edges(cid):
			all.append({"from": cid, "to": int(e["to"]), "label": String(e["label"])})
	return from_edges(all, id)


## The graph around `start_id` from an edge list [{"from", "to", "label"}] (only the forms joined to it, in
## either direction, are kept). A card in no edge gives a graph of one form and no edges.
static func from_edges(all: Array, start_id: int) -> TransformGraph:
	var g := TransformGraph.new()
	g.start = start_id
	var adj: Dictionary = {}
	for e in all:
		var a := int(e["from"])
		var b := int(e["to"])
		if a == b:
			continue
		(adj.get_or_add(a, []) as Array).append(b)
		(adj.get_or_add(b, []) as Array).append(a)
	var seen := {start_id: true}
	var todo := [start_id]
	while not todo.is_empty():
		var n: int = todo.pop_front()
		for m in adj.get(n, []):
			if not seen.has(m):
				seen[m] = true
				todo.append(m)
	var kept: Array = []
	var indeg: Dictionary = {}
	for e in all:
		var a := int(e["from"])
		var b := int(e["to"])
		if a != b and seen.has(a) and seen.has(b):
			kept.append({"from": a, "to": b, "label": String(e.get("label", ""))})
			indeg[b] = int(indeg.get(b, 0)) + 1
	var ids: Array = seen.keys()
	ids.sort()
	var roots: Array = ids.filter(func(i): return int(indeg.get(i, 0)) == 0)
	# Every form transformed into (reverse transforms, 2026-12-09): the collectible base the chain starts from, when
	# it is in the graph, else the opened form.
	var base := CardDB.transformation_base(start_id) if CardDB.has(start_id) else start_id
	g.root = int(roots[0]) if not roots.is_empty() else (base if seen.has(base) else start_id)
	if roots.is_empty():
		roots = [g.root]
	# Columns: shortest distance from the roots along the arrows.
	var q: Array = roots.duplicate()
	for r in roots:
		g.rank[int(r)] = 0
	while not q.is_empty():
		var n: int = q.pop_front()
		for e in kept:
			if int(e["from"]) == n and not g.rank.has(int(e["to"])):
				g.rank[int(e["to"])] = int(g.rank[n]) + 1
				q.append(int(e["to"]))
	for i in ids:
		if not g.rank.has(i):
			g.rank[i] = 0
	ids.sort_custom(func(a, b): return [g.rank[a], a] < [g.rank[b], b])
	g.nodes = ids
	for e in kept:
		var a := int(e["from"])
		var b := int(e["to"])
		e["back"] = int(g.rank[b]) <= int(g.rank[a])
		e["span"] = absi(int(g.rank[b]) - int(g.rank[a]))
		e["pair"] = kept.any(func(o): return int(o["from"]) == b and int(o["to"]) == a)
	g.edges = kept
	var outs: Dictionary = {}
	for e in kept:
		outs[int(e["from"])] = int(outs.get(int(e["from"]), 0)) + 1
	g.linear = not kept.any(func(e): return bool(e["back"])) \
		and not outs.values().any(func(n): return int(n) > 1) \
		and not indeg.values().any(func(n): return int(n) > 1)
	for n in outs:
		if int(outs[n]) >= HUB_MIN and (g.hub == -1 or int(outs[n]) > int(outs[g.hub])):
			g.hub = int(n)
	if g.hub != -1:
		var backs: Array = kept.filter(func(e): return int(e["to"]) == g.hub)
		var labels := {}
		for e in backs:
			labels[String(e["label"])] = true
		var spokes := kept.filter(func(e): return int(e["from"]) == g.hub)
		var all_return := backs.size() == spokes.size() and spokes.all(func(f): return backs.any(func(b): return int(b["from"]) == int(f["to"])))
		if labels.size() == 1 and all_return:
			g.return_label = String(labels.keys()[0])
			for f in spokes:
				f["both"] = true
				f["pair"] = false
			g.edges = kept.filter(func(e): return int(e["to"]) != g.hub)
	if g.hub != -1:
		g.card = CARD * HUB_CARD_K
	return g


## The pill label of a Transform text: its condition clause in the card's own words, without the "If" and
## the card naming itself. "If this Unit Destroys a Unit: you can Transform this Unit." -> "Destroys a Unit";
## "At the start of your turn: ..." -> "At the start of your turn"; "You can lose -3 AP to Transform this
## Unit." -> "Lose -3 AP". "" for an empty text.
static func trigger_label(text: String) -> String:
	var t := text.strip_edges()
	if t == "":
		return ""
	var colon := t.find(": ")
	if colon == -1 and t.ends_with(":"):
		colon = t.length() - 1
	if colon != -1:
		t = t.substr(0, colon)
	else:
		var to := t.findn(" to Transform")
		if to != -1:
			t = t.substr(0, to)
	t = t.trim_suffix(".").strip_edges()
	for lead in ["If ", "When ", "Whenever ", "You can ", "you can "]:
		if t.begins_with(lead):
			t = t.substr(lead.length())
			break
	for subject in ["this Unit ", "this Spell ", "this Trap ", "this card ", "This Unit ", "This Spell ",
			"This Trap ", "This card "]:
		if t.begins_with(subject):
			t = t.substr(subject.length())
			break
	return t.left(1).to_upper() + t.substr(1) if t != "" else ""


## The pill's size for `label` (one line up to PILL_MAX_TEXT, then word-wrapped).
static func pill_size(label: String) -> Vector2:
	var lines := pill_lines(label)
	var f := Gilt.body_font()
	var w := 0.0
	for l in lines:
		w = maxf(w, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, int(PILL_PX)).x)
	var line_h := f.get_height(int(PILL_PX))
	var h := PILL_H if lines.size() <= 1 else PILL_H + (lines.size() - 1) * line_h
	return Vector2(ceilf(w + PILL_PAD * 2.0 + PILL_ICON + PILL_ICON_GAP), ceilf(h))


## `label` broken into the pill's lines (greedy word wrap at PILL_MAX_TEXT).
static func pill_lines(label: String) -> PackedStringArray:
	var out := PackedStringArray()
	if label == "":
		return out
	var f := Gilt.body_font()
	var cur := ""
	for word in label.split(" ", false):
		var tryit := word if cur == "" else cur + " " + word
		if cur != "" and f.get_string_size(tryit, HORIZONTAL_ALIGNMENT_LEFT, -1, int(PILL_PX)).x > PILL_MAX_TEXT:
			out.append(cur)
			cur = word
		else:
			cur = tryit
	if cur != "":
		out.append(cur)
	return out


## Top-left of every form's card in graph space (the root's column at x 0, the low row at y STAGGER).
## Each column gap is COL_GAP, or wider when a pill in it needs the room.
func layout() -> Dictionary:
	if hub != -1:
		# The hub in the middle; the other forms evenly round it, clockwise in id order from the top (an odd number
		# leaves the space straight below the hub free: the shared way back sits there).
		var ring: Array = nodes.filter(func(n): return int(n) != hub)
		var at: Dictionary = {hub: Vector2.ZERO}
		for i in ring.size():
			# An even number is turned half a step, so the space straight below the hub stays free too.
			var off := 0.5 if ring.size() % 2 == 0 else 0.0
			var a := -PI / 2.0 + TAU * (float(i) + off) / float(ring.size())
			at[int(ring[i])] = Vector2(cos(a) * HUB_RX, sin(a) * HUB_RY)
		return at
	var cols: Dictionary = {}
	var last := 0
	for n in nodes:
		var r := int(rank[n])
		(cols.get_or_add(r, []) as Array).append(n)
		last = maxi(last, r)
	var single := cols.values().all(func(c): return (c as Array).size() == 1)
	var gaps: Array = []
	gaps.resize(maxi(last, 0))
	gaps.fill(LINE_GAP if linear else COL_GAP)
	for e in edges:
		var a := mini(int(rank[e["from"]]), int(rank[e["to"]]))
		if int(e["span"]) != 1:
			continue
		var need := pill_size(String(e["label"])).x + (LINE_MARGIN if linear else PILL_MARGIN) * 2.0
		gaps[a] = maxf(float(gaps[a]), need)
	var out: Dictionary = {}
	var x := 0.0
	for r in last + 1:
		if r > 0:
			x += card.x + float(gaps[r - 1])
		var col: Array = cols.get(r, [])
		var base := (STAGGER if r % 2 == 0 else 0.0) if single and not linear else 0.0
		for i in col.size():
			var y := base + (float(i) - (col.size() - 1) / 2.0) * ROW_STEP
			out[int(col[i])] = Vector2(x, y)
	return out


## The arrow of edge `e` for card positions `at` (layout()): [tail, control, tip], a quadratic Bezier
## from just off the source card's side to just off the target's. In a straight evolution it is a straight
## line between the cards' centres (the control point on the chord).
func curve(e: Dictionary, at: Dictionary) -> PackedVector2Array:
	var ra := Rect2(at[int(e["from"])], card)
	var rb := Rect2(at[int(e["to"])], card)
	if hub != -1 and not bool(e.get("pair", false)):
		# A hub's spoke: straight, from card edge to card edge along the line between their centres.
		var a := _edge_point(ra, rb.get_center(), TAIL_GAP)
		var b := _edge_point(rb, ra.get_center(), HEAD_GAP)
		return PackedVector2Array([a, (a + b) / 2.0, b])
	if linear:
		var dir := signf(rb.get_center().x - ra.get_center().x)
		var y := ra.get_center().y
		var a := Vector2(ra.get_center().x + dir * (card.x / 2.0 + TAIL_GAP), y)
		var b := Vector2(rb.get_center().x - dir * (card.x / 2.0 + HEAD_GAP), y)
		return PackedVector2Array([a, (a + b) / 2.0, b])
	var back: bool = e.get("back", false)
	var long := back and int(e.get("span", 1)) >= 2
	var p0: Vector2
	var p1: Vector2
	var ca := ra.get_center()
	var cb := rb.get_center()
	var shift := 0.0
	if bool(e.get("pair", false)):
		shift = PAIR_SHIFT if back else -PAIR_SHIFT
	if absf(cb.x - ca.x) >= card.x:
		var dir := signf(cb.x - ca.x)
		var ya := _anchor_y(ra, cb.y, long) + shift
		var yb := _anchor_y(rb, ca.y, long) + shift
		p0 = Vector2(ca.x + dir * (card.x / 2.0 + TAIL_GAP), ya)
		p1 = Vector2(cb.x - dir * (card.x / 2.0 + HEAD_GAP), yb)
	else:
		var dy := signf(cb.y - ca.y) if cb.y != ca.y else 1.0
		p0 = Vector2(ca.x - shift, ca.y + dy * (card.y / 2.0 + TAIL_GAP))
		p1 = Vector2(cb.x - shift, cb.y - dy * (card.y / 2.0 + HEAD_GAP))
	var chord := p1 - p0
	var mid := (p0 + p1) / 2.0
	var n := Vector2(chord.y, -chord.x).normalized()
	if n == Vector2.ZERO:
		n = Vector2.UP
	# Forward arrows bow up (n.y < 0), back arrows down.
	if (n.y > 0.0) != back or (is_zero_approx(n.y) and (n.x > 0.0) != back):
		n = -n
	var ctrl := mid + n * chord.length() * (LONG_BOW if long else BOW)
	if long:
		# Sag below every card between the two columns (the apex of a quadratic is at t = 0.5).
		var lo := -INF
		var ra_k := mini(int(rank[e["from"]]), int(rank[e["to"]]))
		var rb_k := maxi(int(rank[e["from"]]), int(rank[e["to"]]))
		for m in nodes:
			var rk := int(rank[m])
			if rk > ra_k and rk < rb_k:
				lo = maxf(lo, (at[m] as Vector2).y + card.y + LONG_CLEAR)
		var apex := 0.25 * p0.y + 0.5 * ctrl.y + 0.25 * p1.y
		if lo > apex:
			ctrl.y = (lo - 0.25 * (p0.y + p1.y)) / 0.5
	return PackedVector2Array([p0, ctrl, p1])


## Where an arrow meets a card side: ANCHOR_K of the height toward `other_y` (LONG_ANCHOR_K below the centre
## for a long back arrow), kept clear of the corners.
func _anchor_y(r: Rect2, other_y: float, long: bool) -> float:
	var c := r.get_center().y
	var y := c + LONG_ANCHOR_K * r.size.y if long else c + signf(other_y - c) * ANCHOR_K * r.size.y
	return clampf(y, r.position.y + 18.0, r.end.y - 18.0)


## Point `t` (0..1) of quadratic curve `q` ([p0, control, p1]).
static func point(q: PackedVector2Array, t: float) -> Vector2:
	return q[0].lerp(q[1], t).lerp(q[1].lerp(q[2], t), t)


## Direction of quadratic curve `q` at `t` (unit vector).
static func tangent(q: PackedVector2Array, t: float) -> Vector2:
	var d := 2.0 * (1.0 - t) * (q[1] - q[0]) + 2.0 * t * (q[2] - q[1])
	return d.normalized() if d != Vector2.ZERO else (q[2] - q[0]).normalized()


## The edge from `a` to `b` ({} when there is none).
func edge(a: int, b: int) -> Dictionary:
	for e in edges:
		if int(e["from"]) == a and int(e["to"]) == b:
			return e
	return {}


## Where the line from rect `r`'s centre towards `to` leaves `r`, `gap` px further on.
static func _edge_point(r: Rect2, to: Vector2, gap: float) -> Vector2:
	var c := r.get_center()
	var d := to - c
	if d == Vector2.ZERO:
		return c
	var k := minf(r.size.x / 2.0 / maxf(absf(d.x), 0.001), r.size.y / 2.0 / maxf(absf(d.y), 0.001))
	return c + d * k + d.normalized() * gap
