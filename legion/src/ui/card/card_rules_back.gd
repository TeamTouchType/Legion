class_name CardRulesBack
extends RefCounted
## The card's rules back: the side a card turns to when it flips (hover off the field, the deck builder's and
## pile lists' floating previews, the draft panes). Drawn by GiltCardFace.draw_rules_back (which forwards here).
##
## Owner, 10 Dec 2026 ("slightly redesign the card backs, please follow these designs": "A · Ribbon Headers, each
## title sits on a ribbon that fades out from a solid colour edge"): the art faint under a dark wash, the
## category's gilt frame with its diamonds, the name in Cinzel, "Race · Type · Category" in small spaced italics,
## a short gold divider with a diamond, then each rules section under a ribbon header: a solid colour edge on the
## left, a ribbon of the same colour fading out to the right, the section's icon (the game's timing icons,
## Gilt.SECTION_STYLE) and its name in spaced italic capitals (ON SUMMON, START OF TURN...), then the text with
## its keywords in bold and colour (CardKeywords). Each kind of section has its own ribbon colour (RIBBONS).
##
## Kept from before (owner, 6-7 Dec 2026): no ATK / DEF on the back (C3); the text set at the largest scale that
## fits (GiltCardFace.BACK_K_MIN .. BACK_K_MAX), the header damped (BACK_HEAD_SHARE); the name and race line one
## line each at the top (CA1); the content boxes GiltCardFace.BACK_BOXES (CA3), the wider one for a text that
## does not fit the first even at BACK_K_MIN. The layout is cached per card and box size.
##
## Sizes below are master units (the 764-wide Gilt face, GiltCardFace.W) at scale 1, measured off the design
## (its 340 px card is 2.247 master units a px).

## Ribbon colours by section title: [edge bar, ribbon]. The ribbon starts at RIBBON_A of its colour by the bar and
## fades to nothing at the right. From the design (sampled off its Ribbon Headers sheet, 11 Dec 2026: the edge bar as
## drawn, the ribbon chosen so RIBBON_A of it over the dark back shows the design's pixel): On Summon silver-grey,
## Start of Turn gold, Once Per Turn amber, Ongoing brown-bronze, On Leave dark brown (was a red-brown, owner 11 Dec
## 2026); the rest picked to sit in the same muted metals (P6, 11 Dec 2026):
## On Activation (Spells, Traps; and the details' "Activate" ability blocks) cool steel, Condition slate blue,
## Tribute / Fusion Materials dusk violet, Transform plum, Cost pale gold; a copy's upgrades (stamps) bright gilt.
## The details pane and the Card Details modal use the same (GiltRibbonHeader).
const RIBBONS := {
	"On Summon": [Color("efe3c8"), Color("817a6c")], "On Play": [Color("efe3c8"), Color("817a6c")],
	"Start of Turn": [Color("e6c766"), Color("7e6c3d")],
	"Once Per Turn": [Color("c99a4e"), Color("6a522c")],
	"Ongoing": [Color("b5794a"), Color("60422a")], "On Field": [Color("b5794a"), Color("60422a")],
	"On Leave": [Color("8e5e3e"), Color("4e3424")], "On Destruction": [Color("8e5e3e"), Color("4e3424")],
	"On Activation": [Color("b8c4cf"), Color("5c6873")], "Effect": [Color("b8c4cf"), Color("5c6873")],
	"Activate": [Color("b8c4cf"), Color("5c6873")],
	"Condition": [Color("8fa2cc"), Color("3e4b72")], "Trigger": [Color("8fa2cc"), Color("3e4b72")],
	"Tribute Materials": [Color("ad94d8"), Color("54407c")], "Fusion Material": [Color("ad94d8"), Color("54407c")],
	"Transform": [Color("c987b6"), Color("6c3a5e")], "Transformation": [Color("c987b6"), Color("6c3a5e")],
	"Cost": [Color("e6c886"), Color("7a6436")],
}
## A section with a title RIBBONS does not know, and a copy's upgrade.
const RIBBON_OTHER := [Color("efe3c8"), Color("817a6c")]
const RIBBON_UPGRADE := [Color("f3dda4"), Color("8a6e3e")]
## The ribbon's alpha by the edge, and its fade ([share of the width, share of RIBBON_A]): solid for the first
## stretch, half by the middle, gone at the right end (the design's ribbons fade out just short of the frame).
const RIBBON_A := 0.82
const RIBBON_FADE := [[0.0, 1.0], [0.25, 0.9], [0.65, 0.4], [1.0, 0.0]]
## Ribbon geometry: height, edge bar width, the icon's left pad (after the bar), size and gap to the title.
const RIB_H := 54.0
const BAR_W := 7.0
const ICON_PAD := 16.0
const ICON_SZ := 28.0
const ICON_GAP := 12.0
## The icon's smallest size in px (it stays a readable glyph on small backs).
const ICON_MIN_PX := 7.0
## The title: Cormorant italic semibold capitals, size and letter tracking; it may shrink to TITLE_MIN of its
## size, then condenses, to stay on one line on the ribbon.
const TITLE_PX := 33.0
const TITLE_TRACK := 7.5
const TITLE_MIN := 0.82
const TITLE_INK := Color("ece3d1")
## Body-scale gaps: ribbon to its text, and after a section's text.
const RIB_GAP := 12.0
const SEC_GAP := 30.0
## The divider under the race line: its width as a share of the content box (the design's is short), and the
## gap under it.
const RULE_W := 0.32
const RULE_GAP := 26.0

## TextParagraph cache: key -> layout.
static var _cache := {}


## Draws the rules back of `pt.view` on the face (call after pt.set_face_transform()).
static func draw(pt: CardPainter) -> void:
	var v := pt.view
	var m := pt.ps.x / GiltCardFace.W
	var face := Rect2(Vector2.ZERO, pt.ps)
	var rad := GiltCardFace.corner_radius(pt)
	var pts := CardGeometry.round_rect_pts(face, rad, GiltCardFace.corner_seg(rad))
	pt.ci.draw_colored_polygon(pts, GiltCardFace.BACK_FILL)
	var t := CardArt.texture_for(v)
	if t != null:
		var ts := Vector2(t.get_size())
		var kk := maxf(face.size.x / ts.x, face.size.y / ts.y)
		var vis := face.size / (ts * kk)
		var off := (Vector2.ONE - vis) / 2.0
		var uvs := PackedVector2Array()
		for p in pts:
			uvs.append(off + (p / face.size) * vis)
		pt.ci.draw_colored_polygon(pts, Color(0.9, 0.84, 0.78, 0.46), uvs, t)
	GiltCardFace._vgrad_in(pt, face, rad, [[0.0, 0.651], [0.6, 0.922], [1.0, 0.922]], GiltCardFace.BACK_FILL)
	var cat := String(v.get("category", "unit"))
	var b := GiltCardFace.BORDER
	GiltDraw.tex(pt.ci, Gilt.part_for("border", cat), Rect2(b.position * m, b.size * m))
	var pl := plan(v, pt.ps)
	var content: Rect2 = pl["rect"]
	var lay: Dictionary = pl["lay"]
	var y := content.position.y + maxf(0.0, content.size.y - float(lay["h"])) * GiltCardFace.BACK_SLACK_TOP
	for item in lay["items"]:
		match String(item["kind"]):
			"name", "sub":
				# CA1: one line each, shrunk then condensed to the box's width.
				pt.text_squeezed(item["font"], String(item["text"]), Vector2(content.position.x, y), content.size.x,
					int(item["fs"]), item["col"], float(item["xk"]), float(item["h"]))
			"rule":
				var rw := float(item["w"])
				GiltDraw.rule(pt.ci, Rect2(content.position.x + (content.size.x - rw) / 2.0, y, rw, float(item["h"])),
					true, true, float(item["d"]), float(item["sep"]))
			"head":
				_ribbon(pt, item, Vector2(content.position.x, y))
			"text":
				# Status names, categories, AP costs and races in bold and their colours (CardKeywords).
				var tp: TextParagraph = item["tp"]
				var marks: Array = item.get("marks", [])
				if marks.is_empty() or pt.tracing:
					pt.para(tp, Vector2(content.position.x, y), Gilt.PARCH)
				else:
					CardKeywords.draw(pt.ci, tp, Vector2(content.position.x, y), Gilt.PARCH, marks, pt.text_os)
		y += float(item["h"]) + float(item["gap"])


## One ribbon header at `at` (its top left, face space): the edge bar, the fading ribbon, the icon in the edge's
## colour and the title in spaced italic capitals.
static func _ribbon(pt: CardPainter, it: Dictionary, at: Vector2) -> void:
	var h := float(it["h"])
	var bw := float(it["bar_w"])
	var edge: Color = it["edge"]
	var rib: Color = it["ribbon"]
	var w := float(it["w"])
	draw_band(pt.ci, Rect2(at, Vector2(w, h)), bw, edge, rib)
	var x0 := at.x + bw
	var isz := float(it["isz"])
	var ix := x0 + float(it["ipad"])
	var sk := String(it.get("stamp_key", ""))
	if sk != "":
		# A copy's upgrade: its own wax seal (as on the face) instead of a timing icon.
		CardStamps.draw_seal(pt.ci, Vector2(ix + isz / 2.0, at.y + h / 2.0), isz * 0.6, sk, bool(it.get("used", false)))
	else:
		var ic := Gilt.icon(String(it["icon"]))
		if ic != null:
			pt.ci.draw_texture_rect(ic, Rect2(Vector2(ix, at.y + (h - isz) / 2.0), Vector2(isz, isz)), false, edge)
	var font: Font = it["font"]
	var fs := int(it["fs"])
	var xk := float(it["xk"])
	var txt := String(it["text"])
	var tx := ix + isz + float(it["igap"])
	var base_y := at.y + h / 2.0 + (font.get_ascent(fs) - font.get_descent(fs)) / 2.0
	if pt.tracing:
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		pt.trace.append(["line", txt, fs, Vector2(tx, base_y), tw * xk, HORIZONTAL_ALIGNMENT_LEFT, xk, "ribbon"])
	var back := pt._xf
	if xk < 0.999:
		pt.ci.draw_set_transform_matrix(back * Transform2D(0.0, Vector2(xk, 1.0), 0.0, Vector2(tx, 0.0)))
		tx = 0.0
	pt.ci.draw_string(font, Vector2(tx, base_y + maxf(0.5, fs * 0.06)), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		Color(0, 0, 0, 0.55), TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	pt.ci.draw_string(font, Vector2(tx, base_y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TITLE_INK,
		TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_AUTO, TextServer.ORIENTATION_HORIZONTAL, pt.text_os)
	if xk < 0.999:
		pt.ci.draw_set_transform_matrix(back)


## The ribbon itself in `r` on any canvas item (shared with GiltRibbonHeader, the details pane's and the Card Details
## modal's section headers): the solid `edge` bar `bar_w` wide at the left, then the `ribbon` colour from RIBBON_A
## fading out to the right (RIBBON_FADE), a strip of quads between the fade stops.
static func draw_band(ci: CanvasItem, r: Rect2, bar_w: float, edge: Color, ribbon: Color) -> void:
	var x0 := r.position.x + bar_w
	var rw := r.size.x - bar_w
	var y0 := r.position.y
	var y1 := r.end.y
	for i in range(RIBBON_FADE.size() - 1):
		var s0: Array = RIBBON_FADE[i]
		var s1: Array = RIBBON_FADE[i + 1]
		var xa := x0 + rw * float(s0[0])
		var xb := x0 + rw * float(s1[0])
		var ca := Color(ribbon, RIBBON_A * float(s0[1]))
		var cb := Color(ribbon, RIBBON_A * float(s1[1]))
		ci.draw_polygon(PackedVector2Array([Vector2(xa, y0), Vector2(xb, y0), Vector2(xb, y1), Vector2(xa, y1)]),
			PackedColorArray([ca, cb, cb, ca]))
	ci.draw_rect(Rect2(r.position.x, y0, bar_w, r.size.y), edge)


## A section's ribbon style: {"edge", "ribbon" (colours), "icon" (Gilt icon name)}. `stamp`: a copy's upgrade.
static func style_of(title: String, stamp: bool = false) -> Dictionary:
	if stamp:
		return {"edge": RIBBON_UPGRADE[0], "ribbon": RIBBON_UPGRADE[1], "icon": "circle-arrow-up"}
	var cols := ribbon_colors(title)
	return {"edge": cols[0], "ribbon": cols[1], "icon": String(GiltRulesBlock.style_for(title)[1])}


## [edge bar colour, ribbon colour] of a section titled `title` (RIBBONS: the exact title, else the longest
## title it starts with; RIBBON_OTHER otherwise).
static func ribbon_colors(title: String) -> Array:
	var t := title.strip_edges().to_lower()
	var best := ""
	for k in RIBBONS:
		var kl := String(k).to_lower()
		if t == kl:
			return RIBBONS[k]
		if t.begins_with(kl) and kl.length() > best.length():
			best = String(k)
	return RIBBONS[best] if best != "" else RIBBON_OTHER


## How the rules back of a face `ps` px is laid out: {"rect": content box (face space), "lay": the layout}.
## The box runs from under the top of the border to above its foot (no ATK / DEF badges: owner, 6 Dec 2026);
## a text that does not fit even at BACK_K_MIN gets a wider box reaching towards the border.
static func plan(v: Dictionary, ps: Vector2) -> Dictionary:
	var m := ps.x / GiltCardFace.W
	var out := {}
	for b in GiltCardFace.BACK_BOXES:
		var r := Rect2(float(b[0]) * m, float(b[1]) * m, float(b[2]) * m, float(b[3]) * m)
		var lay := layout_fit(v, r.size.x, r.size.y, m)
		out = {"rect": r, "lay": lay}
		if float(lay["h"]) <= r.size.y + 0.5:
			break
	return out


## "Warrior · Light · Unit" (units) or the category name.
static func sub_line(v: Dictionary) -> String:
	var cat := String(v.get("category", ""))
	var cname := String(UIStyle.CATEGORY_NAMES.get(cat, cat.capitalize())).replace(" Unit", "")
	if cat == "basic_unit":
		cname = "Unit"
	var parts: Array = []
	if String(v.get("race", "")) != "":
		parts.append(String(v["race"]))
	if GiltCardFace.is_unit(v) and String(v.get("type", "")) != "":
		parts.append(String(v["type"]))
	parts.append(cname)
	return " · ".join(parts)


## The sections the back shows, in order: the card's text_parts, then a copy's upgrades (stamps).
static func sections_of(v: Dictionary) -> Array:
	var sections := GiltRulesBlock.sections_of(v)
	for u in CardStamps.entries(v):
		sections.append({"title": CardStamps.name_of(String(u["key"])), "text": CardStamps.text_of(String(u["key"])),
			"stamp": true, "stamp_key": String(u["key"]), "used": bool(u["used"])})
	return sections


## Lays out the rules back for a content box `w` x `h` (px) at the largest type scale k (BACK_K_MIN ..
## BACK_K_MAX) whose layout fits the box: a short text grows to fill the back, a long one shrinks (to
## BACK_K_MIN at the least). The layout's "k" is the scale chosen. Cached by card and box size.
static func layout_fit(v: Dictionary, w: float, h: float, m: float) -> Dictionary:
	var key := hash([v.get("id"), v.get("name"), v.get("text_parts"), v.get("upgrades"), roundi(w), roundi(h)])
	if _cache.has(key):
		return _cache[key]
	var sections := sections_of(v)
	var out := layout_k(v, sections, w, m, GiltCardFace.BACK_K_MAX)
	if float(out["h"]) > h:
		# Bisect on the scale between a size that fits and one that does not (font sizes are whole px, so
		# ~1% steps are as fine as the type gets).
		var lo := GiltCardFace.BACK_K_MIN
		var hi := GiltCardFace.BACK_K_MAX
		var at1 := layout_k(v, sections, w, m, 1.0)
		if float(at1["h"]) <= h:
			lo = 1.0
			out = at1
		else:
			hi = 1.0
			out = layout_k(v, sections, w, m, GiltCardFace.BACK_K_MIN)
		for _i in 7:
			var mid := (lo + hi) / 2.0
			var lay := layout_k(v, sections, w, m, mid)
			if float(lay["h"]) <= h:
				lo = mid
				out = lay
			else:
				hi = mid
	if _cache.size() > 240:
		_cache.clear()
	_cache[key] = out
	return out


## The back laid out at type scale `k`: the rules at k, the name / race line and ribbons at the damped head scale.
static func layout_k(v: Dictionary, sections: Array, w: float, m: float, k: float) -> Dictionary:
	var hk := k if k <= 1.0 else 1.0 + (k - 1.0) * GiltCardFace.BACK_HEAD_SHARE
	var lay := layout_at(v, sections, w, m * k, m, m * hk)
	lay["k"] = k
	return lay


## The back's items at body scale `s` (px per master unit) and head scale `hs` (the name, the race line, the
## divider and the ribbons; < 0: the same as `s`). Each item: kind ("name", "sub", "rule", "head" = a ribbon,
## "text"), h, gap (below it), and per kind its font, size "fs", text and colours.
static func layout_at(v: Dictionary, sections: Array, w: float, s: float, m: float, hs: float = -1.0) -> Dictionary:
	if hs < 0.0:
		hs = s
	var items: Array = []
	# CA1: the name on one line (shrunk to BACK_NAME_MIN of its size, then condensed), as on the front.
	var nm_text := String(v.get("name", ""))
	var nfont := Gilt.heading_font(0.0, 600)
	var head_w := w * GiltCardFace.BACK_HEAD_W
	var nfit := GiltCardFace.name_fit(nm_text, nfont, head_w, 48.0 * hs, 48.0 * hs * GiltCardFace.BACK_NAME_MIN)
	var name_fs := maxi(6, int(nfit[0]))
	items.append({"kind": "name", "text": nm_text, "font": nfont, "xk": float(nfit[1]), "h": nfont.get_height(name_fs),
		"gap": 1.0 * hs, "col": GiltCardFace.NAME_COL, "fs": name_fs})
	# The race / type / category line: small spaced italics, one line as well.
	var sub_text := sub_line(v)
	var sfont := Gilt.font("l", 600, maxf(0.5, 4.4 * hs))
	var sfit := GiltCardFace.name_fit(sub_text, sfont, head_w, 34.0 * hs, 34.0 * hs * 0.8)
	var sub_fs := maxi(5, int(sfit[0]))
	items.append({"kind": "sub", "text": sub_text, "font": sfont, "xk": float(sfit[1]), "h": sfont.get_height(sub_fs),
		"gap": 9.0 * hs, "col": Gilt.MUTED, "fs": sub_fs})
	# The short divider with its diamond.
	items.append({"kind": "rule", "h": 20.0 * hs, "d": maxf(4.0, 17.0 * hs), "sep": maxf(2.0, 10.0 * hs),
		"w": w * RULE_W, "gap": RULE_GAP * s})
	var tfont := Gilt.font("l", 600, maxf(0.4, TITLE_TRACK * hs))
	var text_fs := maxi(4, roundi(39.0 * s))
	var bf := Gilt.body_font()
	var bold := Gilt.body_font(CardKeywords.BOLD)
	var line_sp := maxf(0.0, (GiltCardFace.BACK_LEADING - 39.0 * 1.25) * s)
	for sec in sections:
		var title := String(sec.get("title", ""))
		var txt := String(sec.get("text", ""))
		if title != "":
			var stamp := bool(sec.get("stamp", false))
			var st := style_of(title, stamp)
			var cols: Array = [st["edge"], st["ribbon"]]
			var icon := String(st["icon"])
			var bar_w := maxf(1.0, roundf(BAR_W * hs * 2.0) / 2.0)
			# The icon never drops under ICON_MIN_PX (a hand-size back) while the ribbon has room for it.
			var isz := maxf(ICON_SZ * hs, minf(ICON_MIN_PX, RIB_H * hs * 0.6))
			var ipad := ICON_PAD * hs
			var igap := ICON_GAP * hs
			var cap := title.to_upper()
			var room := w - bar_w - ipad - isz - igap - ICON_PAD * hs
			var tfit := GiltCardFace.name_fit(cap, tfont, room, TITLE_PX * hs, TITLE_PX * hs * TITLE_MIN)
			var tfs := maxi(4, int(tfit[0]))
			# On a tiny back the title's smallest font (whole px) can outgrow the scaled ribbon: the ribbon grows to hold it.
			var rib_h := maxf(RIB_H * hs, tfont.get_height(tfs) * 1.1)
			items.append({"kind": "head", "text": cap, "title": title, "font": tfont, "fs": tfs,
				"xk": float(tfit[1]), "h": rib_h, "gap": (RIB_GAP * s) if txt != "" else (SEC_GAP * s), "w": w,
				"bar_w": bar_w, "edge": cols[0], "ribbon": cols[1], "icon": icon, "isz": isz, "ipad": ipad, "igap": igap,
				"stamp_key": String(sec.get("stamp_key", "")), "used": bool(sec.get("used", false))})
		if txt != "":
			# The font's own leading (CA3); the keywords in bold (shaped bold, so the lines wrap at their real width).
			var marks := CardKeywords.spans(txt)
			var ttp := CardKeywords.paragraph(txt, marks, bf, bold, text_fs, w, line_sp)
			items.append({"kind": "text", "tp": ttp, "h": ttp.get_size().y, "gap": SEC_GAP * s, "fs": text_fs, "marks": marks})
	# The last item's gap is not part of the height (nothing follows it).
	var total := 0.0
	for i in items.size():
		total += float(items[i]["h"]) + (float(items[i]["gap"]) if i < items.size() - 1 else 0.0)
	return {"items": items, "h": total}
